/**
 * 配对 journal 崩溃恢复（M4-02B）。
 * 同一 installReqId 查询 getEndpoints：committed 才发布凭据/主机；invite 未被安装时用同一 reqId provision。
 * 超过 invite 到期 + 10 分钟仍无 committed 才放弃并清理。
 */
import { ConnectionLogStore } from '../../core/diagnostics/ConnectionLogStore';
import {
  DeviceCredentialInstalled,
  MobileRelayEndpoint,
  PairingGetEndpointsParams,
  PairingGetEndpointsResult,
  PairingRelay,
  RelayPairingCredential,
  buildPairingProvisionRelayParams,
  parseDeviceCredentialInstalled,
  parsePairingGetEndpointsResult
} from '../../core/relay/relay-contract';
import { RpcResponse } from '../../core/transport/rpc-envelope';
import { HostCatalogStore } from '../../core/store/HostCatalogStore';
import { StoredHostProfile } from '../../core/store/HostProfile';
import {
  RELAY_JOURNAL_ABANDON_GRACE_MS,
  RelayCredentialState,
  RelayCredentialStore,
  RelayJournalReadResult,
  RelayJournalState,
  RelayOverlayEntry,
  RelayPairingJournal
} from '../../core/store/RelayCredentialStore';
import { PairingOffer } from './PairingOffer';
import {
  PairingConnector,
  PairingErrorCode,
  PairingFailure,
  PairingSession,
  PairingTokenGenerator,
  RelayPairingConnectorFactory,
  RelayPublishArgs,
  publishCommittedRelayPairing
} from './PairingService';

const RECOVERY_CONNECT_TIMEOUT_MS: number = 10_000;
const RECOVERY_REQUEST_TIMEOUT_MS: number = 10_000;

export enum RelayRecoveryOutcome {
  NONE = 'none',
  RECOVERED = 'recovered',
  DEFERRED = 'deferred',
  ABANDONED = 'abandoned'
}

export class RelayRecoveryArgs {
  relayStore: RelayCredentialStore | null = null;
  hosts: HostCatalogStore | null = null;
  tokenGenerator: PairingTokenGenerator | null = null;
  connectorFactory: RelayPairingConnectorFactory | null = null;
  now: () => number = (): number => Date.now();
}

class RecoveryCredential {
  kind: string = 'resume';
  token: string = '';
}

function relayFromJournal(journal: RelayPairingJournal): PairingRelay {
  const relay = new PairingRelay();
  relay.directorUrl = journal.metadata.relay.directorUrl;
  relay.cellUrl = journal.metadata.relay.cellUrl;
  relay.assignmentEpoch = journal.metadata.relay.assignmentEpoch;
  relay.relayHostId = journal.metadata.relay.relayHostId;
  relay.inviteToken = journal.secrets.inviteToken;
  relay.inviteExpiresAt = journal.metadata.relay.inviteExpiresAt;
  return relay;
}

function offerFromJournal(journal: RelayPairingJournal, relay: PairingRelay): PairingOffer {
  const offer = new PairingOffer();
  offer.endpoint = journal.metadata.host.endpoint;
  offer.deviceToken = journal.secrets.deviceToken;
  offer.publicKeyB64 = journal.metadata.host.publicKeyB64;
  offer.relay = relay;
  offer.hasRelay = true;
  return offer;
}

function sameInstalled(left: Object, right: Object): boolean {
  return JSON.stringify(left) === JSON.stringify(right);
}

export async function recoverPendingRelayPairing(
  args: RelayRecoveryArgs
): Promise<RelayRecoveryOutcome> {
  const relayStore: RelayCredentialStore | null = args.relayStore;
  const hosts: HostCatalogStore | null = args.hosts;
  const tokenGenerator: PairingTokenGenerator | null = args.tokenGenerator;
  const connectorFactory: RelayPairingConnectorFactory | null = args.connectorFactory;
  if (relayStore === null || hosts === null || tokenGenerator === null ||
    connectorFactory === null) {
    return RelayRecoveryOutcome.NONE;
  }
  const journalRead: RelayJournalReadResult = await relayStore.readJournal();
  if (journalRead.state === RelayJournalState.UNREADABLE) {
    return RelayRecoveryOutcome.DEFERRED;
  }
  if (journalRead.state !== RelayJournalState.OK || journalRead.journal === null) {
    return RelayRecoveryOutcome.NONE;
  }
  const journal: RelayPairingJournal = journalRead.journal;
  const now: number = args.now();

  const storedHosts: StoredHostProfile[] | null = await hosts.loadHosts();
  if (storedHosts === null) {
    return RelayRecoveryOutcome.DEFERRED;
  }
  let existingHost: StoredHostProfile | null = null;
  for (let i = 0; i < storedHosts.length; i++) {
    if (storedHosts[i].id === journal.metadata.host.id) {
      existingHost = storedHosts[i];
      break;
    }
  }
  const credential = await relayStore.readCredential(journal.metadata.host.id);
  const overlay: RelayOverlayEntry | null =
    await relayStore.readOverlayEntry(journal.metadata.host.id);
  if (credential.state === RelayCredentialState.OK && existingHost !== null &&
    overlay !== null && overlay.relay !== undefined) {
    await relayStore.clearJournal(journal.metadata.journalId).catch((): void => {});
    return RelayRecoveryOutcome.RECOVERED;
  }

  const relay: PairingRelay = relayFromJournal(journal);
  const offer: PairingOffer = offerFromJournal(journal, relay);
  const credentials: RecoveryCredential[] = [];
  const resumeCredential = new RecoveryCredential();
  resumeCredential.kind = 'resume';
  resumeCredential.token = journal.secrets.pendingResumeToken;
  credentials.push(resumeCredential);
  if (journal.metadata.relay.inviteExpiresAt > now) {
    const inviteCredential = new RecoveryCredential();
    inviteCredential.kind = 'invite';
    inviteCredential.token = journal.secrets.inviteToken;
    credentials.push(inviteCredential);
  }

  let observedCommitted: boolean = false;
  let rejected: number = 0;
  for (let i = 0; i < credentials.length; i++) {
    const candidate: RecoveryCredential = credentials[i];
    const pairingCredential = new RelayPairingCredential();
    pairingCredential.kind = candidate.kind;
    pairingCredential.token = candidate.token;
    let session: PairingSession | null = null;
    try {
      const connector: PairingConnector = connectorFactory(
        offer, relay, pairingCredential,
        async (moved: PairingRelay): Promise<void> => {
          journal.metadata.relay.cellUrl = moved.cellUrl;
          journal.metadata.relay.assignmentEpoch = moved.assignmentEpoch;
          await relayStore.updateJournal(journal.metadata);
        });
      const connectResult: Promise<PairingSession> =
        connector.connect(offer, RECOVERY_CONNECT_TIMEOUT_MS);
      session = await connectResult;
      const endpoints = await readEndpoints(session, journal, candidate.kind);
      if (endpoints !== null && endpoints.installStatus !== undefined &&
        endpoints.installStatus.state === 'committed' &&
        endpoints.installStatus.result !== undefined && endpoints.relay !== null) {
        observedCommitted = true;
        await publishShared(
          journal, session, endpoints.installStatus.result, endpoints.relay,
          tokenGenerator, relayStore, hosts, now);
        ConnectionLogStore.record(
          journal.metadata.host.id, 'success', 'Relay pairing recovered',
          candidate.kind, 'relay-pairing-recovered');
        return RelayRecoveryOutcome.RECOVERED;
      }
      if (candidate.kind === 'invite' && endpoints !== null &&
        endpoints.installStatus !== undefined && endpoints.installStatus.state === 'not-found') {
        const params = buildPairingProvisionRelayParams(
          journal.metadata.installReqId, journal.metadata.pendingResumeTokenHash);
        if (params === null) {
          throw new Error('relay recovery journal hash is invalid');
        }
        const provision: RpcResponse = await session.request(
          'pairing.provisionRelay', params, RECOVERY_REQUEST_TIMEOUT_MS);
        if (!provision.ok) {
          throw new Error('relay recovery provision failed');
        }
        const installed = parseDeviceCredentialInstalled(provision.result as Object);
        if (installed === null || installed.reqId !== journal.metadata.installReqId) {
          throw new Error('relay recovery provision result mismatch');
        }
        const reconciled = await readEndpoints(session, journal, candidate.kind);
        if (reconciled === null || reconciled.installStatus === undefined ||
          reconciled.installStatus.state !== 'committed' ||
          reconciled.installStatus.result === undefined || reconciled.relay === null ||
          !sameInstalled(reconciled.installStatus.result, installed)) {
          throw new Error('relay recovery install was not committed');
        }
        observedCommitted = true;
        await publishShared(
          journal, session, reconciled.installStatus.result, reconciled.relay,
          tokenGenerator, relayStore, hosts, now);
        ConnectionLogStore.record(
          journal.metadata.host.id, 'success', 'Relay pairing recovered',
          'invite', 'relay-pairing-recovered');
        return RelayRecoveryOutcome.RECOVERED;
      }
    } catch (error) {
      if (isCredentialRefusal(error)) {
        rejected += 1;
      }
    } finally {
      if (session !== null) {
        session.close();
      }
    }
  }

  const expired: boolean =
    journal.metadata.relay.inviteExpiresAt + RELAY_JOURNAL_ABANDON_GRACE_MS <= now;
  if (!observedCommitted && (rejected === credentials.length || expired)) {
    await relayStore.clearJournal(journal.metadata.journalId).catch((): void => {});
    ConnectionLogStore.record(
      journal.metadata.host.id, 'warn', 'Relay pairing journal abandoned', '', 'relay-pairing-abandoned');
    return RelayRecoveryOutcome.ABANDONED;
  }
  return RelayRecoveryOutcome.DEFERRED;
}

async function readEndpoints(
  session: PairingSession,
  journal: RelayPairingJournal,
  kind: string
): Promise<PairingGetEndpointsResult | null> {
  const params = new PairingGetEndpointsParams();
  params.installReqId = journal.metadata.installReqId;
  if (kind === 'resume') {
    params.resumeConfirmReqId = journal.metadata.resumeConfirmReqId;
  }
  const response: RpcResponse = await session.request(
    'pairing.getEndpoints', params, RECOVERY_REQUEST_TIMEOUT_MS);
  if (!response.ok) {
    return null;
  }
  return parsePairingGetEndpointsResult(response.result as Object);
}

async function publishShared(
  journal: RelayPairingJournal,
  session: PairingSession,
  installed: DeviceCredentialInstalled,
  endpoint: MobileRelayEndpoint,
  tokenGenerator: PairingTokenGenerator,
  relayStore: RelayCredentialStore,
  hosts: HostCatalogStore,
  now: number
): Promise<void> {
  const args = new RelayPublishArgs();
  args.journal = journal;
  args.session = session;
  args.installed = installed;
  args.endpoint = endpoint;
  args.tokenGenerator = tokenGenerator;
  args.relayStore = relayStore;
  args.hosts = hosts;
  args.now = now;
  await publishCommittedRelayPairing(args);
}

function isCredentialRefusal(error: Object): boolean {
  if (error instanceof PairingFailure) {
    return (error as PairingFailure).code === PairingErrorCode.UNAUTHORIZED;
  }
  return false;
}

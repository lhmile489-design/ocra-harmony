import { describe, it, expect } from '@ohos/hypium';
import { HostCatalogStore } from '../main/ets/core/store/HostCatalogStore';
import { StoredHostProfile } from '../main/ets/core/store/HostProfile';
import {
  RELAY_JOURNAL_KEY,
  RelayCredentialState,
  RelayCredentialStore,
  RelayJournalState,
  RelayPairingJournal,
  RelayPairingJournalMetadata,
  RelayPairingJournalSecrets,
  relayOverlayFromEndpoint
} from '../main/ets/core/store/RelayCredentialStore';
import {
  MobileRelayEndpoint,
  PairingProvisionRelayParams,
  PairingRelay,
  RelayPairingCredential,
  hashRelayCredential
} from '../main/ets/core/relay/relay-contract';
import { PairingOffer } from '../main/ets/features/pairing/PairingOffer';
import { RpcErrorInfo, RpcResponse } from '../main/ets/core/transport/rpc-envelope';
import {
  PairingConnector,
  PairingErrorCode,
  PairingFailure,
  PairingSession,
  PairingStatusInfo,
  PairingTokenGenerator,
  RelayPairingConnectorFactory
} from '../main/ets/features/pairing/PairingService';
import {
  RelayRecoveryArgs,
  RelayRecoveryOutcome,
  recoverPendingRelayPairing
} from '../main/ets/features/pairing/RelayPairingRecovery';
import { MemoryKeyValueStore, MemoryRelaySecretStore, MemoryTokenStore } from './StoreTestFakes';

// M4-02B：journal 恢复（内存存储 + 假连接器）。

const HOST_ID: string = 'host-1';
const KEY_B64: string = 'AAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8=';
const RELAY_HOST_ID: string = 'Yw3NKWbEM2aRElRI';
const INVITE: string = 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA';
const PENDING: string = 'BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB';
const NOW: number = 1_800_000_000_000;

class FixedTokenGenerator implements PairingTokenGenerator {
  async generate(): Promise<string> {
    return 'abcdefghijklmnopqrstuvwxyz0123456789abcdef01234567';
  }
}

class RecoverySession implements PairingSession {
  installReqId: string = '';
  endpointsCalls: number = 0;
  provisionCalls: number = 0;
  notFoundFirst: boolean = false;

  constructor(installReqId: string, notFoundFirst: boolean) {
    this.installReqId = installReqId;
    this.notFoundFirst = notFoundFirst;
  }

  status(): PairingStatusInfo {
    return new PairingStatusInfo();
  }

  async request(method: string, params?: Object, timeoutMs?: number): Promise<RpcResponse> {
    if (method === 'pairing.getEndpoints') {
      this.endpointsCalls += 1;
      if (this.notFoundFirst && this.provisionCalls === 0) {
        return okResponse(notFoundResult(this.installReqId));
      }
      return okResponse(committedResult(this.installReqId));
    }
    if (method === 'pairing.provisionRelay') {
      this.provisionCalls += 1;
      const provision = params as PairingProvisionRelayParams;
      return okResponse(installedRecord(provision.reqId));
    }
    if (method === 'pairing.exchangeTicket') {
      const result: Record<string, Object> = {};
      result['deviceId'] = 'device-1';
      return okResponse(result);
    }
    return errorResponse('method_not_found');
  }

  exchangeTicket(deviceToken: string): Promise<boolean> {
    return Promise.resolve(true);
  }

  close(): void {
  }
}

class RecoveryConnector implements PairingConnector {
  session: RecoverySession;
  error: Error | null = null;

  constructor(session: RecoverySession) {
    this.session = session;
  }

  async connect(offer: PairingOffer, timeoutMs: number): Promise<PairingSession> {
    if (this.error !== null) {
      throw this.error;
    }
    return this.session;
  }
}

function installedRecord(reqId: string): Record<string, Object> {
  const installed: Record<string, Object> = {};
  installed['v'] = 1;
  installed['reqId'] = reqId;
  installed['authorizationMode'] = 'relay-basis';
  installed['currentVersion'] = 1;
  installed['resumeExpiresAt'] = NOW + 30 * 24 * 3600 * 1000;
  return installed;
}

function endpointRecord(): Record<string, Object> {
  const endpoint: Record<string, Object> = {};
  endpoint['v'] = 1;
  endpoint['directorUrl'] = 'https://relay.onorca.dev';
  endpoint['cellUrl'] = 'https://relay-c1.onorca.dev';
  endpoint['assignmentEpoch'] = 7;
  endpoint['relayHostId'] = RELAY_HOST_ID;
  endpoint['e2eeFraming'] = 2;
  return endpoint;
}

function notFoundResult(reqId: string): Record<string, Object> {
  const status: Record<string, Object> = {};
  status['v'] = 1;
  status['reqId'] = reqId;
  status['state'] = 'not-found';
  const result: Record<string, Object | null> = {};
  result['v'] = 1;
  result['relay'] = null;
  result['installStatus'] = status;
  return result as Record<string, Object>;
}

function committedResult(reqId: string): Record<string, Object> {
  const status: Record<string, Object> = {};
  status['v'] = 1;
  status['reqId'] = reqId;
  status['state'] = 'committed';
  status['result'] = installedRecord(reqId);
  const result: Record<string, Object> = {};
  result['v'] = 1;
  result['relay'] = endpointRecord();
  result['installStatus'] = status;
  return result;
}

function okResponse(result: Object): RpcResponse {
  const response = new RpcResponse();
  response.ok = true;
  response.result = result;
  return response;
}

function errorResponse(code: string): RpcResponse {
  const response = new RpcResponse();
  response.ok = false;
  const error = new RpcErrorInfo();
  error.code = code;
  error.message = code;
  response.error = error;
  return response;
}

function makeJournal(inviteExpiresAt: number): RelayPairingJournal {
  const metadata = new RelayPairingJournalMetadata();
  metadata.journalId = 'journal-1';
  metadata.offerFingerprint = INVITE;
  metadata.host.id = HOST_ID;
  metadata.host.name = 'Host One';
  metadata.host.endpoint = 'ws://192.168.1.10:6768';
  metadata.host.publicKeyB64 = KEY_B64;
  metadata.host.lastConnected = NOW;
  metadata.relay.directorUrl = 'https://relay.onorca.dev';
  metadata.relay.cellUrl = 'https://relay-c1.onorca.dev';
  metadata.relay.assignmentEpoch = 7;
  metadata.relay.relayHostId = RELAY_HOST_ID;
  metadata.relay.inviteExpiresAt = inviteExpiresAt;
  metadata.installReqId = 'install-1';
  metadata.resumeConfirmReqId = 'confirm-1';
  metadata.pendingResumeTokenHash = hashRelayCredential(PENDING);
  metadata.createdAt = NOW;
  const secrets = new RelayPairingJournalSecrets();
  secrets.journalId = 'journal-1';
  secrets.deviceToken = 'device-token-value';
  secrets.inviteToken = INVITE;
  secrets.pendingResumeToken = PENDING;
  const journal = new RelayPairingJournal();
  journal.metadata = metadata;
  journal.secrets = secrets;
  return journal;
}

class RecoveryContext {
  kv: MemoryKeyValueStore = new MemoryKeyValueStore();
  tokens: MemoryTokenStore = new MemoryTokenStore();
  secrets: MemoryRelaySecretStore = new MemoryRelaySecretStore();
  hosts: HostCatalogStore = new HostCatalogStore(this.kv, this.tokens);
  relay: RelayCredentialStore = new RelayCredentialStore(this.kv, this.secrets, (): number => NOW);
  factoryCalls: number = 0;
  connector: RecoveryConnector = new RecoveryConnector(new RecoverySession('install-1', false));

  factory(): RelayPairingConnectorFactory {
    return (offer: PairingOffer, relay: PairingRelay,
      credential: RelayPairingCredential): PairingConnector => {
      this.factoryCalls += 1;
      return this.connector;
    };
  }

  args(): RelayRecoveryArgs {
    const args = new RelayRecoveryArgs();
    args.relayStore = this.relay;
    args.hosts = this.hosts;
    args.tokenGenerator = new FixedTokenGenerator();
    args.connectorFactory = this.factory();
    args.now = (): number => NOW;
    return args;
  }
}

export default function relayRecoveryTest() {
  describe('relayRecovery', () => {
    it('committed-install-is-published', 0, async () => {
      const ctx = new RecoveryContext();
      const journal = makeJournal(NOW + 5 * 60 * 1000);
      await ctx.relay.writeJournal(journal);
      const outcome = await recoverPendingRelayPairing(ctx.args());
      expect(outcome).assertEqual(RelayRecoveryOutcome.RECOVERED);
      const credential = await ctx.relay.readCredential(HOST_ID);
      expect(credential.state).assertEqual(RelayCredentialState.OK);
      const overlay = await ctx.relay.readOverlayEntry(HOST_ID);
      expect(overlay === null ? false : overlay.endpoints.length === 1).assertTrue();
      const hosts = await ctx.hosts.loadHosts();
      expect(hosts === null ? -1 : hosts.length).assertEqual(1);
      expect(await ctx.hosts.readToken(HOST_ID)).assertEqual(journal.secrets.deviceToken);
      expect((await ctx.relay.readJournal()).state).assertEqual(RelayJournalState.NONE);
    });

    it('invite-not-found-provisions-with-same-reqid', 0, async () => {
      const ctx = new RecoveryContext();
      ctx.connector = new RecoveryConnector(new RecoverySession('install-1', true));
      await ctx.relay.writeJournal(makeJournal(NOW + 5 * 60 * 1000));
      const outcome = await recoverPendingRelayPairing(ctx.args());
      expect(outcome).assertEqual(RelayRecoveryOutcome.RECOVERED);
      expect(ctx.connector.session.provisionCalls).assertEqual(1);
      // resume 探测未提交后，invite 先查 not-found，再 provision 后复查 committed。
      expect(ctx.connector.session.endpointsCalls).assertEqual(3);
      expect((await ctx.relay.readJournal()).state).assertEqual(RelayJournalState.NONE);
    });

    it('already-published-clears-journal-without-network', 0, async () => {
      const ctx = new RecoveryContext();
      await ctx.relay.writeJournal(makeJournal(NOW + 5 * 60 * 1000));
      const host = new StoredHostProfile();
      host.id = HOST_ID;
      host.name = 'Host One';
      host.endpoint = 'ws://192.168.1.10:6768';
      host.publicKeyB64 = KEY_B64;
      host.lastConnected = NOW;
      await ctx.hosts.saveHost(host);
      const endpoint = new MobileRelayEndpoint();
      endpoint.directorUrl = 'https://relay.onorca.dev';
      endpoint.cellUrl = 'https://relay-c1.onorca.dev';
      endpoint.assignmentEpoch = 7;
      endpoint.relayHostId = RELAY_HOST_ID;
      await ctx.relay.writeInstalledCredential(
        HOST_ID, PENDING, hashRelayCredential(PENDING), 1,
        NOW + 3600_000, relayOverlayFromEndpoint(endpoint));
      const outcome = await recoverPendingRelayPairing(ctx.args());
      expect(outcome).assertEqual(RelayRecoveryOutcome.RECOVERED);
      expect(ctx.factoryCalls).assertEqual(0);
      expect((await ctx.relay.readJournal()).state).assertEqual(RelayJournalState.NONE);
    });

    it('expired-refused-journal-is-abandoned', 0, async () => {
      const ctx = new RecoveryContext();
      ctx.connector.error = new PairingFailure(
        PairingErrorCode.UNAUTHORIZED, 'credential rejected') as Error;
      await ctx.relay.writeJournal(makeJournal(NOW - 11 * 60 * 1000));
      const outcome = await recoverPendingRelayPairing(ctx.args());
      expect(outcome).assertEqual(RelayRecoveryOutcome.ABANDONED);
      expect((await ctx.relay.readJournal()).state).assertEqual(RelayJournalState.NONE);
    });

    it('unreadable-journal-is-deferred', 0, async () => {
      const ctx = new RecoveryContext();
      ctx.kv.strings.set(RELAY_JOURNAL_KEY, 'garbage');
      const outcome = await recoverPendingRelayPairing(ctx.args());
      expect(outcome).assertEqual(RelayRecoveryOutcome.DEFERRED);
      expect(ctx.kv.strings.get(RELAY_JOURNAL_KEY)).assertEqual('garbage');
    });
  });
}

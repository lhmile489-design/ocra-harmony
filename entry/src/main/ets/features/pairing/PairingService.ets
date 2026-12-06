/**
 * 配对状态机（M1-03 直连；M4-02B Relay 竞速与安装）。
 * 流程：解析/复用主机身份 →（Relay offer 时先写 journal）→ 直连/Relay 候选竞速 →
 * status.get → 可选 ticket exchange →（Relay）provision/getEndpoints committed →
 * 写凭据/overlay → 主机记录 + 设备令牌 → 清除 journal。
 * 契约：docs/API.md §2.7、§2.10；docs/数据库设计.md §3.2、§4。
 * 该文件保持纯逻辑，不直接依赖 WebSocket/Asset/Preferences；连接器与存储由运行时注入。
 */
import { HostCatalogStore } from '../../core/store/HostCatalogStore';
import { HostMachine, StoredHostProfile } from '../../core/store/HostProfile';
import {
  RelayCredentialStore,
  RelayPairingJournal,
  RelayPairingJournalMetadata,
  RelayPairingJournalSecrets,
  relayOverlayFromEndpoint
} from '../../core/store/RelayCredentialStore';
import { base64UrlEncode } from '../../core/crypto/pure-bytes';
import { sha256Utf8 } from '../../core/crypto/sha256';
import { RpcResponse } from '../../core/transport/rpc-envelope';
import {
  DeviceCredentialInstalled,
  MobileRelayEndpoint,
  PairingGetEndpointsParams,
  PairingRelay,
  RelayPairingCredential,
  buildPairingProvisionRelayParams,
  parseDeviceCredentialInstalled,
  parsePairingGetEndpointsResult
} from '../../core/relay/relay-contract';
import { PairingHostIdentity, resolvePairingHostIdentity } from './HostIdentity';
import { PairingOffer } from './PairingOffer';

export const PAIRING_TICKET_EXCHANGE_CAPABILITY: string = 'pairing.ticket-exchange.v1';
export const PAIRING_OVERALL_TIMEOUT_MS: number = 25_000;
const RELAY_INSTALL_TIMEOUT_MS: number = 10_000;

export enum PairingErrorCode {
  INVALID_OFFER = 'invalid-offer',
  UNAUTHORIZED = 'unauthorized',
  CONNECT_FAILED = 'connect-failed',
  TIMEOUT = 'timeout',
  CANCELLED = 'cancelled',
  STORE_FAILED = 'store-failed'
}

export class PairingFailure extends Error {
  code: PairingErrorCode;

  constructor(code: PairingErrorCode, message: string) {
    super(message);
    this.name = 'PairingFailure';
    this.code = code;
  }
}

export class PairingStatusInfo {
  capabilities: string[] = [];
  machineName?: string;
  hostPlatform?: string;
  machineKind?: string;
  machineModel?: string;
  installationId?: string;

  hasCapability(capability: string): boolean {
    return this.capabilities.indexOf(capability) >= 0;
  }
}

export class PairingResult {
  hostId: string = '';
  hostName: string = '';
  exchangedToken: boolean = false;
  path: string = 'direct';
  relayInstalled: boolean = false;
  status: PairingStatusInfo = new PairingStatusInfo();
}

/** 一次已鉴权的配对连接；status 为已读取的 status.get 结果。 */
export interface PairingSession {
  status(): PairingStatusInfo;
  request(method: string, params?: Object, timeoutMs?: number): Promise<RpcResponse>;
  exchangeTicket(deviceToken: string): Promise<boolean>;
  close(): void;
}

export interface PairingConnector {
  connect(offer: PairingOffer, timeoutMs: number): Promise<PairingSession>;
}

export interface PairingTokenGenerator {
  generate(): Promise<string>;
}

export interface PairingRandomSource {
  bytes(length: number): Promise<Uint8Array>;
}

/** 由运行时提供：根据 offer 与 Relay 对象创建 Relay 候选连接器。 */
export type RelayPairingConnectorFactory =
  (offer: PairingOffer, relay: PairingRelay, credential: RelayPairingCredential,
    onRelayMoved: (relay: PairingRelay) => Promise<void>) => PairingConnector;

class PairingAttemptState {
  cancelled: boolean = false;
  timedOut: boolean = false;
  sessions: PairingSession[] = [];

  addSession(session: PairingSession): void {
    this.sessions.push(session);
  }

  hasSession(session: PairingSession): boolean {
    return this.sessions.indexOf(session) >= 0;
  }

  close(): void {
    const current: PairingSession[] = this.sessions.slice();
    this.sessions = [];
    for (let i = 0; i < current.length; i++) {
      try {
        current[i].close();
      } catch (error) {
        // 关闭失败不影响配对结果。
      }
    }
  }

  ensureActive(): void {
    if (this.cancelled) {
      throw new PairingFailure(
        this.timedOut ? PairingErrorCode.TIMEOUT : PairingErrorCode.CANCELLED,
        this.timedOut ? 'Pairing timed out' : 'Pairing cancelled'
      ) as Error;
    }
  }
}

class RaceCandidateResult {
  path: string = 'direct';
  session: PairingSession | null = null;
  status: PairingStatusInfo = new PairingStatusInfo();
}

class ExchangeOutcome {
  token: string = '';
  exchanged: boolean = false;
}

export class PairingService {
  private connector: PairingConnector;
  private hosts: HostCatalogStore;
  private tokenGenerator: PairingTokenGenerator;
  private now: () => number;
  private timeoutMs: number;
  private relayStore: RelayCredentialStore | null;
  private relayConnectorFactory: RelayPairingConnectorFactory | null;
  private randomSource: PairingRandomSource | null;

  constructor(
    connector: PairingConnector,
    hosts: HostCatalogStore,
    tokenGenerator: PairingTokenGenerator,
    now: () => number = (): number => Date.now(),
    timeoutMs: number = PAIRING_OVERALL_TIMEOUT_MS,
    relayStore: RelayCredentialStore | null = null,
    relayConnectorFactory: RelayPairingConnectorFactory | null = null,
    randomSource: PairingRandomSource | null = null
  ) {
    this.connector = connector;
    this.hosts = hosts;
    this.tokenGenerator = tokenGenerator;
    this.now = now;
    this.timeoutMs = timeoutMs;
    this.relayStore = relayStore;
    this.relayConnectorFactory = relayConnectorFactory;
    this.randomSource = randomSource;
  }

  pair(offer: PairingOffer): Promise<PairingResult> {
    if (offer.endpoint.length === 0 || offer.deviceToken.length === 0 ||
      offer.publicKeyB64.length === 0) {
      return Promise.reject(new PairingFailure(
        PairingErrorCode.INVALID_OFFER, 'Pairing offer is incomplete') as Error);
    }
    const attempt = new PairingAttemptState();
    let timer: number = 0;
    const timeout = new Promise<PairingResult>((resolve: (value: PairingResult) => void,
      reject: (reason: Error) => void): void => {
      timer = setTimeout((): void => {
        attempt.timedOut = true;
        attempt.cancelled = true;
        attempt.close();
        reject(new PairingFailure(PairingErrorCode.TIMEOUT, 'Pairing timed out') as Error);
      }, this.timeoutMs);
    });
    const flow: Promise<PairingResult> = this.run(offer, attempt);
    return Promise.race([flow, timeout]).catch((error: Error): PairingResult => {
      if (attempt.timedOut) {
        throw new PairingFailure(PairingErrorCode.TIMEOUT, 'Pairing timed out') as Error;
      }
      throw error;
    }).finally((): void => {
      clearTimeout(timer);
      attempt.close();
    });
  }

  private async run(offer: PairingOffer, attempt: PairingAttemptState): Promise<PairingResult> {
    attempt.ensureActive();
    const stored: StoredHostProfile[] = await this.loadStoredHosts();
    const hostIdCandidate: string = `host-${this.now()}`;
    const identity: PairingHostIdentity =
      resolvePairingHostIdentity(stored, offer.publicKeyB64, hostIdCandidate);
    const relay: PairingRelay | undefined = offer.relay;
    const relayStore: RelayCredentialStore | null = this.relayStore;
    const relayFactory: RelayPairingConnectorFactory | null = this.relayConnectorFactory;
    const randomSource: PairingRandomSource | null = this.randomSource;
    if (relay !== undefined && relayStore !== null && relayFactory !== null && randomSource !== null) {
      return this.runRelay(offer, relay, attempt, identity, relayStore, relayFactory, randomSource);
    }
    return this.runDirect(offer, attempt, identity);
  }

  private async runDirect(
    offer: PairingOffer,
    attempt: PairingAttemptState,
    identity: PairingHostIdentity
  ): Promise<PairingResult> {
    const session: PairingSession = await this.connectWith(this.connector, offer);
    attempt.addSession(session);
    attempt.ensureActive();
    const status: PairingStatusInfo = this.readStatus(session);
    attempt.ensureActive();
    const exchange: ExchangeOutcome = await this.maybeExchange(offer, session, status, attempt);
    attempt.ensureActive();
    const host: StoredHostProfile = this.buildHost(identity, offer, status, this.now());
    await this.saveHostAndToken(host, exchange.token, identity.existing);
    return this.buildResult(host, status, exchange.exchanged, 'direct', false);
  }

  private async runRelay(
    offer: PairingOffer,
    relay: PairingRelay,
    attempt: PairingAttemptState,
    identity: PairingHostIdentity,
    relayStore: RelayCredentialStore,
    relayFactory: RelayPairingConnectorFactory,
    randomSource: PairingRandomSource
  ): Promise<PairingResult> {
    const journal: RelayPairingJournal =
      await this.createJournal(offer, relay, identity, randomSource);
    try {
      await relayStore.writeJournal(journal);
    } catch (error) {
      // journal 无法落盘时保留直连能力，不写半套 Relay 凭据。
      return this.runDirect(offer, attempt, identity);
    }
    try {
      const inviteCredential = new RelayPairingCredential();
      inviteCredential.kind = 'invite';
      inviteCredential.token = relay.inviteToken;
      const relayConnector: PairingConnector = relayFactory(
        offer, relay, inviteCredential,
        async (moved: PairingRelay): Promise<void> => {
          journal.metadata.relay.cellUrl = moved.cellUrl;
          journal.metadata.relay.assignmentEpoch = moved.assignmentEpoch;
          await relayStore.updateJournal(journal.metadata);
        });
      const winner: RaceCandidateResult =
        await this.raceCandidates(offer, attempt, this.connector, relayConnector);
      attempt.ensureActive();
      const session: PairingSession = winner.session as PairingSession;

      journal.metadata.winner = winner.path;
      journal.metadata.authorizationMode =
        winner.path === 'direct' ? 'authenticated-direct' : 'relay-basis';
      try {
        await relayStore.updateJournal(journal.metadata);
      } catch (error) {
        // 元数据更新失败不阻断安装；journal 仍以原 reqId 保持幂等。
      }

      const provisionParams = buildPairingProvisionRelayParams(
        journal.metadata.installReqId, journal.metadata.pendingResumeTokenHash);
      if (provisionParams === null) {
        throw new PairingFailure(
          PairingErrorCode.STORE_FAILED, 'Relay pairing journal is invalid') as Error;
      }
      const provision: RpcResponse = await session.request(
        'pairing.provisionRelay', provisionParams, RELAY_INSTALL_TIMEOUT_MS);
      if (!provision.ok) {
        const code: string = provision.error === undefined ? '' : provision.error.code;
        if (winner.path === 'direct' && isRelayRpcUnavailable(provision)) {
          return await this.finishDirectFallback(
            offer, attempt, identity, session, winner.status, journal, relayStore);
        }
        throw new PairingFailure(
          PairingErrorCode.CONNECT_FAILED, `provisionRelay failed: ${code}`) as Error;
      }
      const installed = parseDeviceCredentialInstalled(provision.result as Object);
      if (installed === null || installed.reqId !== journal.metadata.installReqId) {
        throw new PairingFailure(
          PairingErrorCode.CONNECT_FAILED, 'provisionRelay result mismatch') as Error;
      }

      const endpointsParams = new PairingGetEndpointsParams();
      endpointsParams.installReqId = journal.metadata.installReqId;
      const endpointsResponse: RpcResponse = await session.request(
        'pairing.getEndpoints', endpointsParams, RELAY_INSTALL_TIMEOUT_MS);
      if (!endpointsResponse.ok) {
        const code: string = endpointsResponse.error === undefined
          ? '' : endpointsResponse.error.code;
        throw new PairingFailure(
          PairingErrorCode.CONNECT_FAILED, `pairing.getEndpoints failed: ${code}`) as Error;
      }
      const endpoints = parsePairingGetEndpointsResult(endpointsResponse.result as Object);
      if (endpoints === null || endpoints.relay === null ||
        endpoints.installStatus === undefined || endpoints.installStatus.state !== 'committed' ||
        endpoints.installStatus.result === undefined ||
        !sameInstalled(endpoints.installStatus.result, installed)) {
        throw new PairingFailure(
          PairingErrorCode.CONNECT_FAILED, 'relay credential install was not committed') as Error;
      }

      const publishArgs = new RelayPublishArgs();
      publishArgs.journal = journal;
      publishArgs.session = session;
      publishArgs.installed = installed;
      publishArgs.endpoint = endpoints.relay;
      publishArgs.tokenGenerator = this.tokenGenerator;
      publishArgs.relayStore = relayStore;
      publishArgs.hosts = this.hosts;
      publishArgs.now = this.now();
      const publication = await publishCommittedRelayPairing(publishArgs);
      attempt.ensureActive();
      return this.buildResult(
        publication.host, winner.status, publication.exchanged, winner.path, true);
    } catch (error) {
      if (error instanceof PairingFailure &&
        (error.code === PairingErrorCode.INVALID_OFFER ||
          error.code === PairingErrorCode.UNAUTHORIZED)) {
        try {
          await relayStore.clearJournal(journal.metadata.journalId);
        } catch (cleanupError) {
          // 保留 journal 由恢复/过期清理兜底。
        }
      }
      throw error as Error;
    }
  }

  private async finishDirectFallback(
    offer: PairingOffer,
    attempt: PairingAttemptState,
    identity: PairingHostIdentity,
    session: PairingSession,
    status: PairingStatusInfo,
    journal: RelayPairingJournal,
    relayStore: RelayCredentialStore
  ): Promise<PairingResult> {
    const exchange: ExchangeOutcome = await this.maybeExchange(offer, session, status, attempt);
    attempt.ensureActive();
    const host: StoredHostProfile = this.buildHost(identity, offer, status, this.now());
    await this.saveHostAndToken(host, exchange.token, identity.existing);
    try {
      await relayStore.clearJournal(journal.metadata.journalId);
    } catch (error) {
      // 旧宿主不支持 Relay；journal 过期后清理。
    }
    return this.buildResult(host, status, exchange.exchanged, 'direct', false);
  }

  private raceCandidates(
    offer: PairingOffer,
    attempt: PairingAttemptState,
    directConnector: PairingConnector,
    relayConnector: PairingConnector
  ): Promise<RaceCandidateResult> {
    return new Promise<RaceCandidateResult>((resolve: (value: RaceCandidateResult) => void,
      reject: (reason?: Error) => void): void => {
      const successes: RaceCandidateResult[] = [];
      let failures: number = 0;
      let settled: boolean = false;
      let selectionQueued: boolean = false;
      let directError: Error | null = null;
      let relayError: Error | null = null;

      const launch = (path: string, connector: PairingConnector): void => {
        connector.connect(offer, this.timeoutMs).then((session: PairingSession): void => {
          attempt.addSession(session);
          if (settled || attempt.cancelled) {
            session.close();
            return;
          }
          const candidate = new RaceCandidateResult();
          candidate.path = path;
          candidate.session = session;
          candidate.status = session.status();
          successes.push(candidate);
          if (selectionQueued) {
            return;
          }
          selectionQueued = true;
          // 让同一轮内的第二个成功可见；直连在精确平局时优先。
          Promise.resolve().then((): void => {
            if (settled) {
              return;
            }
            settled = true;
            let winner: RaceCandidateResult = successes[0];
            for (let i = 0; i < successes.length; i++) {
              if (successes[i].path === 'direct') {
                winner = successes[i];
                break;
              }
            }
            for (let i = 0; i < successes.length; i++) {
              const session: PairingSession | null = successes[i].session;
              if (session !== null && session !== winner.session) {
                session.close();
              }
            }
            resolve(winner);
          });
        }, (error: Error): void => {
          failures += 1;
          if (path === 'direct') {
            directError = error;
          } else {
            relayError = error;
          }
          if (!settled && failures === 2 && successes.length === 0) {
            settled = true;
            // 任一候选明确拒绝扫描码/邀请时，以 UNAUTHORIZED 收尾，便于清理 journal。
            let finalError: Error | null = directError ?? relayError;
            if (relayError instanceof PairingFailure &&
              (relayError as PairingFailure).code === PairingErrorCode.UNAUTHORIZED) {
              finalError = relayError as Error;
            } else if (directError instanceof PairingFailure &&
              (directError as PairingFailure).code === PairingErrorCode.UNAUTHORIZED) {
              finalError = directError as Error;
            }
            reject(finalError ?? new PairingFailure(
              PairingErrorCode.CONNECT_FAILED, 'Pairing paths both failed') as Error);
          }
        });
      };

      launch('direct', directConnector);
      launch('relay', relayConnector);
    });
  }

  private async connectWith(
    connector: PairingConnector,
    offer: PairingOffer
  ): Promise<PairingSession> {
    try {
      return await connector.connect(offer, this.timeoutMs);
    } catch (error) {
      if (error instanceof PairingFailure) {
        throw error;
      }
      throw new PairingFailure(
        PairingErrorCode.CONNECT_FAILED, 'Could not connect to the computer') as Error;
    }
  }

  private readStatus(session: PairingSession): PairingStatusInfo {
    try {
      return session.status();
    } catch (error) {
      if (error instanceof PairingFailure) {
        throw error;
      }
      throw new PairingFailure(
        PairingErrorCode.CONNECT_FAILED, 'Could not read host status') as Error;
    }
  }

  private async maybeExchange(
    offer: PairingOffer,
    session: PairingSession,
    status: PairingStatusInfo,
    attempt: PairingAttemptState
  ): Promise<ExchangeOutcome> {
    const outcome = new ExchangeOutcome();
    outcome.token = offer.deviceToken;
    if (!status.hasCapability(PAIRING_TICKET_EXCHANGE_CAPABILITY)) {
      return outcome;
    }
    try {
      const candidate: string = await this.tokenGenerator.generate();
      attempt.ensureActive();
      const ok: boolean = await session.exchangeTicket(candidate);
      attempt.ensureActive();
      if (ok) {
        outcome.token = candidate;
        outcome.exchanged = true;
      }
    } catch (error) {
      // 换票失败保留扫码令牌（桌面在首次换票前仍接受该令牌）。
      if (attempt.cancelled) {
        throw new PairingFailure(PairingErrorCode.TIMEOUT, 'Pairing timed out') as Error;
      }
    }
    return outcome;
  }

  private async loadStoredHosts(): Promise<StoredHostProfile[]> {
    let stored: StoredHostProfile[] | null;
    try {
      stored = await this.hosts.loadHosts();
    } catch (error) {
      throw new PairingFailure(
        PairingErrorCode.STORE_FAILED, 'Could not read saved hosts') as Error;
    }
    if (stored === null) {
      throw new PairingFailure(
        PairingErrorCode.STORE_FAILED, 'Saved hosts are unreadable') as Error;
    }
    return stored;
  }

  private buildHost(
    identity: PairingHostIdentity,
    offer: PairingOffer,
    status: PairingStatusInfo,
    now: number
  ): StoredHostProfile {
    const host = new StoredHostProfile();
    host.id = identity.id;
    host.name = identity.name;
    host.endpoint = offer.endpoint;
    host.publicKeyB64 = offer.publicKeyB64;
    host.lastConnected = now;
    if (status.machineName !== undefined) {
      host.lastKnownMachineName = status.machineName;
    }
    if (status.hostPlatform !== undefined) {
      host.lastKnownHostPlatform = status.hostPlatform;
    }
    if (status.machineKind !== undefined) {
      const machine = new HostMachine();
      machine.kind = status.machineKind;
      machine.model = status.machineModel === undefined ? null : status.machineModel;
      host.lastKnownHostMachine = machine;
    }
    return host;
  }

  private async saveHostAndToken(
    host: StoredHostProfile,
    deviceToken: string,
    existed: boolean
  ): Promise<void> {
    try {
      await this.hosts.saveHost(host);
    } catch (error) {
      throw new PairingFailure(
        PairingErrorCode.STORE_FAILED, 'Could not save the paired computer') as Error;
    }
    try {
      await this.hosts.writeToken(host.id, deviceToken);
    } catch (error) {
      if (!existed) {
        try {
          await this.hosts.removeHost(host.id);
        } catch (removeError) {
          // 主机记录已写入；令牌缺失由重新配对修复。
        }
      }
      throw new PairingFailure(
        PairingErrorCode.STORE_FAILED, 'Could not save the pairing credential') as Error;
    }
  }

  private buildResult(
    host: StoredHostProfile,
    status: PairingStatusInfo,
    exchanged: boolean,
    path: string,
    relayInstalled: boolean
  ): PairingResult {
    const result = new PairingResult();
    result.hostId = host.id;
    result.hostName = host.name;
    result.exchangedToken = exchanged;
    result.path = path;
    result.relayInstalled = relayInstalled;
    result.status = status;
    return result;
  }

  private async createJournal(
    offer: PairingOffer,
    relay: PairingRelay,
    identity: PairingHostIdentity,
    randomSource: PairingRandomSource
  ): Promise<RelayPairingJournal> {
    const pendingResumeToken: string = await this.randomBase64Url(randomSource, 32);
    const journalId: string = `pair-${await this.randomBase64Url(randomSource, 16)}`;
    const installReqId: string = `install-${await this.randomBase64Url(randomSource, 16)}`;
    const resumeConfirmReqId: string = `confirm-${await this.randomBase64Url(randomSource, 16)}`;
    const metadata = new RelayPairingJournalMetadata();
    metadata.journalId = journalId;
    metadata.offerFingerprint = base64UrlEncode(sha256Utf8(JSON.stringify(offer)));
    metadata.host.id = identity.id;
    metadata.host.name = identity.name;
    metadata.host.endpoint = offer.endpoint;
    metadata.host.publicKeyB64 = offer.publicKeyB64;
    metadata.host.lastConnected = this.now();
    metadata.relay.directorUrl = relay.directorUrl;
    metadata.relay.cellUrl = relay.cellUrl;
    metadata.relay.assignmentEpoch = relay.assignmentEpoch;
    metadata.relay.relayHostId = relay.relayHostId;
    metadata.relay.inviteExpiresAt = relay.inviteExpiresAt;
    metadata.installReqId = installReqId;
    metadata.resumeConfirmReqId = resumeConfirmReqId;
    metadata.pendingResumeTokenHash = base64UrlEncode(sha256Utf8(pendingResumeToken));
    metadata.createdAt = this.now();
    const secrets = new RelayPairingJournalSecrets();
    secrets.journalId = journalId;
    secrets.deviceToken = offer.deviceToken;
    secrets.inviteToken = relay.inviteToken;
    secrets.pendingResumeToken = pendingResumeToken;
    const journal = new RelayPairingJournal();
    journal.metadata = metadata;
    journal.secrets = secrets;
    return journal;
  }

  private async randomBase64Url(
    randomSource: PairingRandomSource,
    length: number
  ): Promise<string> {
    const bytes: Uint8Array = await randomSource.bytes(length);
    return base64UrlEncode(bytes);
  }
}

export class RelayPublishResult {
  host: StoredHostProfile = new StoredHostProfile();
  exchanged: boolean = false;
}

export class RelayPublishArgs {
  journal: RelayPairingJournal | null = null;
  session: PairingSession | null = null;
  installed: DeviceCredentialInstalled | null = null;
  endpoint: MobileRelayEndpoint | null = null;
  tokenGenerator: PairingTokenGenerator | null = null;
  relayStore: RelayCredentialStore | null = null;
  hosts: HostCatalogStore | null = null;
  now: number = 0;
}

/**
 * Relay 安装确认后的统一发布：ticket exchange → 凭据/overlay → 主机/令牌 → 清 journal。
 * PairingService 与 RelayPairingRecovery 共用。
 */
export async function publishCommittedRelayPairing(
  args: RelayPublishArgs
): Promise<RelayPublishResult> {
  const journal: RelayPairingJournal | null = args.journal;
  const session: PairingSession | null = args.session;
  const installed: DeviceCredentialInstalled | null = args.installed;
  const endpoint: MobileRelayEndpoint | null = args.endpoint;
  const tokenGenerator: PairingTokenGenerator | null = args.tokenGenerator;
  const relayStore: RelayCredentialStore | null = args.relayStore;
  const hosts: HostCatalogStore | null = args.hosts;
  if (journal === null || session === null || installed === null || endpoint === null ||
    tokenGenerator === null || relayStore === null || hosts === null) {
    throw new Error('relay publish dependencies are incomplete');
  }

  let deviceToken: string = journal.secrets.deviceToken;
  let exchanged: boolean = false;
  const status: PairingStatusInfo = session.status();
  if (status.hasCapability(PAIRING_TICKET_EXCHANGE_CAPABILITY)) {
    try {
      const candidate: string = await tokenGenerator.generate();
      if (await session.exchangeTicket(candidate)) {
        deviceToken = candidate;
        exchanged = true;
        await relayStore.updateJournalDeviceToken(
          journal.metadata.journalId, candidate).catch((): void => {});
      }
    } catch (error) {
      // 换票失败保留 journal device token。
    }
  }

  const host = new StoredHostProfile();
  host.id = journal.metadata.host.id;
  host.name = journal.metadata.host.name;
  host.endpoint = journal.metadata.host.endpoint;
  host.publicKeyB64 = journal.metadata.host.publicKeyB64;
  host.lastConnected = args.now;
  if (status.machineName !== undefined) {
    host.lastKnownMachineName = status.machineName;
  }
  if (status.hostPlatform !== undefined) {
    host.lastKnownHostPlatform = status.hostPlatform;
  }
  if (status.machineKind !== undefined) {
    const machine = new HostMachine();
    machine.kind = status.machineKind;
    machine.model = status.machineModel === undefined ? null : status.machineModel;
    host.lastKnownHostMachine = machine;
  }

  await relayStore.writeInstalledCredential(
    host.id,
    journal.secrets.pendingResumeToken,
    journal.metadata.pendingResumeTokenHash,
    installed.currentVersion,
    installed.resumeExpiresAt,
    relayOverlayFromEndpoint(endpoint)
  );
  await hosts.saveHost(host);
  await hosts.writeToken(host.id, deviceToken);
  try {
    await relayStore.clearJournal(journal.metadata.journalId);
  } catch (error) {
    // 已发布凭据；journal 清理失败由启动恢复再次核对并清理。
  }

  const result = new RelayPublishResult();
  result.host = host;
  result.exchanged = exchanged;
  return result;
}

function isRelayRpcUnavailable(response: RpcResponse): boolean {
  if (response.ok || response.error === undefined) {
    return false;
  }
  const code: string = response.error.code;
  return code === 'method_not_found' || code === 'forbidden' ||
    code === 'method_not_supported';
}

function sameInstalled(left: Object, right: Object): boolean {
  return JSON.stringify(left) === JSON.stringify(right);
}

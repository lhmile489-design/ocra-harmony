import { describe, it, expect } from '@ohos/hypium';
import { HostCatalogStore } from '../main/ets/core/store/HostCatalogStore';
import {
  RelayCredentialState,
  RelayCredentialStore,
  RelayJournalState
} from '../main/ets/core/store/RelayCredentialStore';
import {
  PairingOffer,
  parsePairingOfferJson
} from '../main/ets/features/pairing/PairingOffer';
import {
  PairingConnector,
  PairingErrorCode,
  PairingFailure,
  PairingRandomSource,
  PairingResult,
  PairingService,
  PairingSession,
  PairingStatusInfo,
  PairingTokenGenerator,
  RelayPairingConnectorFactory
} from '../main/ets/features/pairing/PairingService';
import {
  PairingProvisionRelayParams,
  PairingRelay,
  RelayPairingCredential,
  hashRelayCredential
} from '../main/ets/core/relay/relay-contract';
import { RpcErrorInfo, RpcResponse } from '../main/ets/core/transport/rpc-envelope';
import { MemoryKeyValueStore, MemoryRelaySecretStore, MemoryTokenStore } from './StoreTestFakes';

// M4-02B：Relay 配对竞速、安装确认与直连回退（内存存储 + 假连接器）。

const KEY_B64: string = 'AAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8=';
const RELAY_HOST_ID: string = 'Yw3NKWbEM2aRElRI';
const INVITE_TOKEN: string = 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA';
const NOW: number = 1_800_000_000_000;

class FixedRandomSource implements PairingRandomSource {
  async bytes(length: number): Promise<Uint8Array> {
    const bytes = new Uint8Array(length);
    bytes.fill(0x42);
    return bytes;
  }
}

class FixedTokenGenerator implements PairingTokenGenerator {
  async generate(): Promise<string> {
    return 'abcdefghijklmnopqrstuvwxyz0123456789abcdef01234567';
  }
}

class FakeSession implements PairingSession {
  statusInfo: PairingStatusInfo = new PairingStatusInfo();
  provisionSupported: boolean = true;
  committedMismatch: boolean = false;
  exchangeOk: boolean = true;
  requests: string[] = [];
  installed: Record<string, Object> | null = null;
  closed: boolean = false;

  constructor(withTicketExchange: boolean = true) {
    if (withTicketExchange) {
      this.statusInfo.capabilities = ['pairing.ticket-exchange.v1'];
    }
  }

  status(): PairingStatusInfo {
    return this.statusInfo;
  }

  async request(method: string, params?: Object, timeoutMs?: number): Promise<RpcResponse> {
    this.requests.push(method);
    if (method === 'pairing.provisionRelay') {
      if (!this.provisionSupported) {
        return errorResponse('method_not_found');
      }
      if (params === undefined) {
        return errorResponse('invalid_argument');
      }
      const provisionParams = params as PairingProvisionRelayParams;
      const installed: Record<string, Object> = {};
      installed['v'] = 1;
      installed['reqId'] = provisionParams.reqId;
      installed['authorizationMode'] = 'relay-basis';
      installed['currentVersion'] = 1;
      installed['resumeExpiresAt'] = NOW + 30 * 24 * 3600 * 1000;
      this.installed = installed;
      return okResponse(installed);
    }
    if (method === 'pairing.getEndpoints') {
      const endpoint: Record<string, Object> = {};
      endpoint['v'] = 1;
      endpoint['directorUrl'] = 'https://relay.onorca.dev';
      endpoint['cellUrl'] = 'https://relay-c1.onorca.dev';
      endpoint['assignmentEpoch'] = 7;
      endpoint['relayHostId'] = RELAY_HOST_ID;
      endpoint['e2eeFraming'] = 2;
      const committed: Record<string, Object> = this.committedMismatch
        ? mismatchInstalled()
        : (this.installed as Record<string, Object>);
      const status: Record<string, Object> = {};
      status['v'] = 1;
      status['reqId'] = committed['reqId'];
      status['state'] = 'committed';
      status['result'] = committed;
      const result: Record<string, Object> = {};
      result['v'] = 1;
      result['relay'] = endpoint;
      result['installStatus'] = status;
      return okResponse(result);
    }
    if (method === 'pairing.exchangeTicket') {
      if (!this.exchangeOk) {
        return errorResponse('unauthorized');
      }
      const result: Record<string, Object> = {};
      result['deviceId'] = 'device-1';
      return okResponse(result);
    }
    return errorResponse('method_not_found');
  }

  async exchangeTicket(deviceToken: string): Promise<boolean> {
    const response = await this.request('pairing.exchangeTicket', undefined, 1_000);
    return response.ok;
  }

  close(): void {
    this.closed = true;
  }
}

function mismatchInstalled(): Record<string, Object> {
  const installed: Record<string, Object> = {};
  installed['v'] = 1;
  installed['reqId'] = 'install-different';
  installed['authorizationMode'] = 'relay-basis';
  installed['currentVersion'] = 2;
  installed['resumeExpiresAt'] = NOW + 1_000;
  return installed;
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

class FakeCandidateConnector implements PairingConnector {
  session: FakeSession = new FakeSession();
  error: Error | null = null;
  delayMs: number = 0;
  connectCount: number = 0;
  beforeConnect: (() => Promise<void>) | null = null;

  async connect(offer: PairingOffer, timeoutMs: number): Promise<PairingSession> {
    this.connectCount += 1;
    if (this.beforeConnect !== null) {
      await this.beforeConnect();
    }
    if (this.error !== null) {
      throw this.error;
    }
    if (this.delayMs > 0) {
      await new Promise<void>((resolve: () => void): void => {
        setTimeout(resolve, this.delayMs);
      });
    }
    return this.session;
  }
}

function relayOffer(): PairingOffer {
  const relay: Record<string, Object> = {};
  relay['v'] = 1;
  relay['directorUrl'] = 'https://relay.onorca.dev';
  relay['cellUrl'] = 'https://relay-c1.onorca.dev';
  relay['assignmentEpoch'] = 7;
  relay['relayHostId'] = RELAY_HOST_ID;
  relay['inviteToken'] = INVITE_TOKEN;
  relay['inviteExpiresAt'] = NOW + 5 * 60 * 1000;
  relay['e2eeFraming'] = 2;
  const offer: Record<string, Object> = {};
  offer['v'] = 2;
  offer['endpoint'] = 'ws://192.168.1.10:6768';
  offer['deviceToken'] = 'scanned-device-token';
  offer['publicKeyB64'] = KEY_B64;
  offer['relay'] = relay;
  const parsed = parsePairingOfferJson(JSON.stringify(offer), NOW);
  if (parsed.offer === null) {
    throw new Error('relay fixture did not parse');
  }
  return parsed.offer;
}

class TestContext {
  kv: MemoryKeyValueStore = new MemoryKeyValueStore();
  secrets: MemoryRelaySecretStore = new MemoryRelaySecretStore();
  tokens: MemoryTokenStore = new MemoryTokenStore();
  hosts: HostCatalogStore = new HostCatalogStore(this.kv, this.tokens);
  relay: RelayCredentialStore = new RelayCredentialStore(this.kv, this.secrets, (): number => NOW);
  direct: FakeCandidateConnector = new FakeCandidateConnector();
  relayCandidate: FakeCandidateConnector = new FakeCandidateConnector();
  service: PairingService;

  constructor() {
    const factory: RelayPairingConnectorFactory =
      (offer: PairingOffer, relay: PairingRelay, credential: RelayPairingCredential,
        onRelayMoved: (relay: PairingRelay) => Promise<void>): PairingConnector =>
        this.relayCandidate;
    this.service = new PairingService(
      this.direct, this.hosts, new FixedTokenGenerator(),
      (): number => NOW, 10_000, this.relay, factory, new FixedRandomSource());
  }
}

export default function relayPairingTest() {
  describe('relayPairing', () => {
    it('relay-only-pairing-installs-credential-and-host', 0, async () => {
      const ctx = new TestContext();
      ctx.direct.error = new PairingFailure(
        PairingErrorCode.CONNECT_FAILED, 'direct unreachable') as Error;
      const result: PairingResult = await ctx.service.pair(relayOffer());
      expect(result.path).assertEqual('relay');
      expect(result.relayInstalled).assertTrue();
      expect(result.exchangedToken).assertTrue();
      const savedHosts = await ctx.hosts.loadHosts();
      expect(savedHosts === null ? -1 : savedHosts.length).assertEqual(1);

      const credential = await ctx.relay.readCredential(result.hostId);
      expect(credential.state).assertEqual(RelayCredentialState.OK);
      const token: string = credential.credential === null ? '' : credential.credential.currentToken;
      expect(token.length).assertEqual(43);
      expect(credential.credential === null ? '' : credential.credential.current.hash)
        .assertEqual(hashRelayCredential(token));
      expect((await ctx.hosts.readToken(result.hostId)))
        .assertEqual('abcdefghijklmnopqrstuvwxyz0123456789abcdef01234567');

      const overlay = await ctx.relay.readOverlayEntry(result.hostId);
      expect(overlay === null ? false : overlay.endpoints[0].url.indexOf('/v1/connect/') > 0)
        .assertTrue();
      expect((await ctx.relay.readJournal()).state).assertEqual(RelayJournalState.NONE);
      expect(ctx.relayCandidate.session.requests.indexOf('pairing.provisionRelay') >= 0).assertTrue();
      expect(ctx.relayCandidate.session.requests.indexOf('pairing.getEndpoints') >= 0).assertTrue();
    });

    it('direct-wins-tie-but-relay-still-installs', 0, async () => {
      const ctx = new TestContext();
      const result: PairingResult = await ctx.service.pair(relayOffer());
      expect(result.path).assertEqual('direct');
      expect(result.relayInstalled).assertTrue();
      expect(ctx.direct.session.requests.indexOf('pairing.provisionRelay') >= 0).assertTrue();
      expect(ctx.relayCandidate.connectCount).assertEqual(1);
      expect((await ctx.relay.readJournal()).state).assertEqual(RelayJournalState.NONE);
    });

    it('journal-is-durable-before-network', 0, async () => {
      const ctx = new TestContext();
      let journalStateAtConnect: RelayJournalState = RelayJournalState.NONE;
      ctx.direct.error = new PairingFailure(
        PairingErrorCode.CONNECT_FAILED, 'direct unreachable') as Error;
      ctx.relayCandidate.beforeConnect = async (): Promise<void> => {
        journalStateAtConnect = (await ctx.relay.readJournal()).state;
      };
      await ctx.service.pair(relayOffer());
      expect(journalStateAtConnect).assertEqual(RelayJournalState.OK);
    });

    it('direct-fallback-when-provision-unsupported', 0, async () => {
      const ctx = new TestContext();
      ctx.direct.session.provisionSupported = false;
      const result: PairingResult = await ctx.service.pair(relayOffer());
      expect(result.path).assertEqual('direct');
      expect(result.relayInstalled).assertFalse();
      expect((await ctx.relay.readCredential(result.hostId)).state)
        .assertEqual(RelayCredentialState.NONE);
      expect((await ctx.relay.readJournal()).state).assertEqual(RelayJournalState.NONE);
      const savedHosts = await ctx.hosts.loadHosts();
      expect(savedHosts === null ? -1 : savedHosts.length).assertEqual(1);
    });

    it('committed-mismatch-fails-closed-and-keeps-journal', 0, async () => {
      const ctx = new TestContext();
      ctx.direct.error = new PairingFailure(
        PairingErrorCode.CONNECT_FAILED, 'direct unreachable') as Error;
      ctx.relayCandidate.session.committedMismatch = true;
      let failed: boolean = false;
      try {
        await ctx.service.pair(relayOffer());
      } catch (error) {
        failed = error instanceof PairingFailure;
      }
      expect(failed).assertTrue();
      expect((await ctx.relay.readJournal()).state).assertEqual(RelayJournalState.OK);
      expect((await ctx.relay.readOverlay()).length).assertEqual(0);
      const savedHosts = await ctx.hosts.loadHosts();
      expect(savedHosts === null ? -1 : savedHosts.length).assertEqual(0);
    });

    it('both-paths-refused-clears-journal', 0, async () => {
      const ctx = new TestContext();
      ctx.direct.error = new PairingFailure(
        PairingErrorCode.UNAUTHORIZED, 'code rejected') as Error;
      ctx.relayCandidate.error = new PairingFailure(
        PairingErrorCode.UNAUTHORIZED, 'invite rejected') as Error;
      let code: string = '';
      try {
        await ctx.service.pair(relayOffer());
      } catch (error) {
        code = error instanceof PairingFailure ? (error as PairingFailure).code : '';
      }
      expect(code).assertEqual(PairingErrorCode.UNAUTHORIZED);
      expect((await ctx.relay.readJournal()).state).assertEqual(RelayJournalState.NONE);
    });
  });
}

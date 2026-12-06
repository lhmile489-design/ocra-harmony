import { describe, it, expect } from '@ohos/hypium';
import { HostCatalogStore } from '../main/ets/core/store/HostCatalogStore';
import { StoredHostProfile } from '../main/ets/core/store/HostProfile';
import { getNextHostName, resolvePairingHostIdentity } from '../main/ets/features/pairing/HostIdentity';
import {
  PairingOffer,
  PairingOfferError,
  parsePairingCode,
  parsePairingOfferJson
} from '../main/ets/features/pairing/PairingOffer';
import {
  PairingConnector,
  PairingErrorCode,
  PairingFailure,
  PairingResult,
  PairingService,
  PairingSession,
  PairingStatusInfo,
  PairingTokenGenerator
} from '../main/ets/features/pairing/PairingService';
import { MemoryKeyValueStore, MemoryTokenStore } from './StoreTestFakes';
import { MobileSessionView, SessionViewPreference } from '../main/ets/features/onboarding/SessionViewPreference';
import { RpcResponse } from '../main/ets/core/transport/rpc-envelope';

// M1-03 本地单测：offer 解析、主机身份、配对状态机与存储落库。
// 真实 WebSocket/Asset/Preferences 行为由设备自检页验证。

const BASE64URL_ALPHABET: string = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_';

function base64UrlEncode(text: string): string {
  const bytes: number[] = [];
  for (let i = 0; i < text.length; i++) {
    bytes.push(text.charCodeAt(i) & 0xff);
  }
  let out: string = '';
  let buffer: number = 0;
  let bits: number = 0;
  for (let i = 0; i < bytes.length; i++) {
    buffer = (buffer << 8) | bytes[i];
    bits += 8;
    while (bits >= 6) {
      bits -= 6;
      out += BASE64URL_ALPHABET.charAt((buffer >> bits) & 0x3f);
    }
  }
  if (bits > 0) {
    out += BASE64URL_ALPHABET.charAt((buffer << (6 - bits)) & 0x3f);
  }
  return out;
}

function sampleOfferJson(scope?: string): string {
  const hostDescriptor: Record<string, Object> = {
    'installationId': '123e4567-e89b-42d3-a456-426614174000'
  };
  const record: Record<string, Object> = {
    'v': 2,
    'endpoint': 'ws://10.0.2.2:6769',
    'deviceToken': 'token-a',
    'publicKeyB64': 'pk-test',
    'hostDescriptor': hostDescriptor
  };
  if (scope !== undefined) {
    record['scope'] = scope;
  }
  return JSON.stringify(record);
}

function makeOffer(): PairingOffer {
  const parsed = parsePairingOfferJson(sampleOfferJson('mobile'));
  const offer: PairingOffer | null = parsed.offer;
  if (offer === null) {
    throw new Error('sample offer did not parse');
  }
  return offer;
}

class FakeSession implements PairingSession {
  statusInfo: PairingStatusInfo = new PairingStatusInfo();
  statusError: Error | null = null;
  exchangeOk: boolean = true;
  exchangeError: Error | null = null;
  exchangeToken: string = '';
  closed: boolean = false;

  status(): PairingStatusInfo {
    if (this.statusError !== null) {
      throw this.statusError;
    }
    return this.statusInfo;
  }

  request(method: string, params?: Object, timeoutMs?: number): Promise<RpcResponse> {
    return Promise.resolve(new RpcResponse());
  }

  exchangeTicket(deviceToken: string): Promise<boolean> {
    this.exchangeToken = deviceToken;
    if (this.exchangeError !== null) {
      return Promise.reject(this.exchangeError);
    }
    return Promise.resolve(this.exchangeOk);
  }

  close(): void {
    this.closed = true;
  }
}

class FakeConnector implements PairingConnector {
  session: FakeSession = new FakeSession();
  connectError: Error | null = null;
  delayMs: number = 0;
  connectCount: number = 0;

  connect(offer: PairingOffer, timeoutMs: number): Promise<PairingSession> {
    this.connectCount += 1;
    if (this.connectError !== null) {
      return Promise.reject(this.connectError);
    }
    if (this.delayMs > 0) {
      return new Promise<PairingSession>((resolve: (value: PairingSession) => void): void => {
        setTimeout((): void => resolve(this.session), this.delayMs);
      });
    }
    return Promise.resolve(this.session);
  }
}

class FakeTokenGenerator implements PairingTokenGenerator {
  value: string = 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';
  error: Error | null = null;

  generate(): Promise<string> {
    if (this.error !== null) {
      return Promise.reject(this.error);
    }
    return Promise.resolve(this.value);
  }
}

function makeHostStore(kv: MemoryKeyValueStore, tokens: MemoryTokenStore): HostCatalogStore {
  return new HostCatalogStore(kv, tokens);
}

function failureCode(error: Error): string {
  if (error instanceof PairingFailure) {
    return error.code;
  }
  return `unexpected:${error.name}`;
}

export default function pairingTest() {
  describe('pairing', () => {
    it('parses-raw-code-and-url', 0, () => {
      const code: string = base64UrlEncode(sampleOfferJson('mobile'));
      const raw = parsePairingCode(code);
      expect(raw.error).assertNull();
      expect(raw.offer?.endpoint).assertEqual('ws://10.0.2.2:6769');
      expect(raw.offer?.deviceToken).assertEqual('token-a');
      expect(raw.offer?.hostDescriptor?.installationId)
        .assertEqual('123e4567-e89b-42d3-a456-426614174000');
      const url = parsePairingCode(`orca://pair?code=${code}`);
      expect(url.error).assertNull();
      expect(url.offer?.publicKeyB64).assertEqual('pk-test');
    });

    it('rejects-bad-input-and-runtime-scope', 0, () => {
      expect(parsePairingCode('').error).assertEqual(PairingOfferError.EMPTY);
      expect(parsePairingCode('orca://pair').error).assertEqual(PairingOfferError.MISSING_CODE);
      expect(parsePairingCode('orca://other?code=x').error).assertEqual(PairingOfferError.MISSING_CODE);
      expect(parsePairingCode('!!!').error).assertEqual(PairingOfferError.INVALID_BASE64);
      const runtime = parsePairingCode(base64UrlEncode(sampleOfferJson('runtime')));
      expect(runtime.error).assertEqual(PairingOfferError.RUNTIME_SCOPE);
      const badVersion = parsePairingOfferJson('{"v":1,"endpoint":"e","deviceToken":"t",' +
        '"publicKeyB64":"k"}');
      expect(badVersion.error).assertEqual(PairingOfferError.UNSUPPORTED_VERSION);
    });

    it('drops-unreadable-descriptor-and-keeps-offer', 0, () => {
      const parsed = parsePairingOfferJson('{"v":2,"endpoint":"ws://x","deviceToken":"t",' +
        '"publicKeyB64":"k","hostDescriptor":{"installationId":"not-a-uuid"}}');
      expect(parsed.error).assertNull();
      expect(parsed.offer?.hostDescriptor === undefined).assertEqual(true);
    });

    it('resolves-host-identity-and-next-name', 0, () => {
      const hosts: StoredHostProfile[] = [];
      const first = new StoredHostProfile();
      first.id = 'h1';
      first.name = 'Host 3';
      first.endpoint = 'ws://a';
      first.publicKeyB64 = 'pk-a';
      hosts.push(first);
      const second = new StoredHostProfile();
      second.id = 'h2';
      second.name = 'Custom';
      second.endpoint = 'ws://b';
      second.publicKeyB64 = 'pk-b';
      hosts.push(second);
      expect(getNextHostName(hosts)).assertEqual('Host 4');
      const same = resolvePairingHostIdentity(hosts, 'pk-a', 'host-new');
      expect(same.id).assertEqual('h1');
      expect(same.name).assertEqual('Host 3');
      expect(same.existing).assertEqual(true);
      const fresh = resolvePairingHostIdentity(hosts, 'pk-c', 'host-new');
      expect(fresh.id).assertEqual('host-new');
      expect(fresh.name).assertEqual('Host 4');
      expect(fresh.existing).assertEqual(false);
    });

    it('pairs-and-saves-host-and-token', 0, async () => {
      const kv = new MemoryKeyValueStore();
      const tokens = new MemoryTokenStore();
      const hosts = makeHostStore(kv, tokens);
      const connector = new FakeConnector();
      connector.session.statusInfo.machineName = 'MacBook Pro';
      connector.session.statusInfo.hostPlatform = 'darwin';
      connector.session.statusInfo.machineKind = 'laptop';
      connector.session.statusInfo.machineModel = 'MacBookPro18,3';
      const service = new PairingService(connector, hosts, new FakeTokenGenerator(),
        (): number => 1000, 500);
      const result: PairingResult = await service.pair(makeOffer());
      expect(result.hostId).assertEqual('host-1000');
      expect(result.hostName).assertEqual('Host 1');
      expect(result.exchangedToken).assertEqual(false);
      expect(connector.session.closed).assertEqual(true);
      const saved: StoredHostProfile[] | null = await hosts.loadHosts();
      expect(saved?.length).assertEqual(1);
      expect(saved?.[0].lastKnownMachineName).assertEqual('MacBook Pro');
      expect(saved?.[0].lastKnownHostPlatform).assertEqual('darwin');
      expect(saved?.[0].lastKnownHostMachine?.kind).assertEqual('laptop');
      expect(await hosts.readToken('host-1000')).assertEqual('token-a');
    });

    it('exchanges-ticket-when-advertised', 0, async () => {
      const kv = new MemoryKeyValueStore();
      const tokens = new MemoryTokenStore();
      const hosts = makeHostStore(kv, tokens);
      const connector = new FakeConnector();
      connector.session.statusInfo.capabilities = ['pairing.ticket-exchange.v1'];
      const generator = new FakeTokenGenerator();
      const service = new PairingService(connector, hosts, generator, (): number => 2000, 500);
      const result: PairingResult = await service.pair(makeOffer());
      expect(result.exchangedToken).assertEqual(true);
      expect(connector.session.exchangeToken).assertEqual(generator.value);
      expect(await hosts.readToken('host-2000')).assertEqual(generator.value);
    });

    it('keeps-scanned-token-when-exchange-fails', 0, async () => {
      const kv = new MemoryKeyValueStore();
      const tokens = new MemoryTokenStore();
      const hosts = makeHostStore(kv, tokens);
      const connector = new FakeConnector();
      connector.session.statusInfo.capabilities = ['pairing.ticket-exchange.v1'];
      connector.session.exchangeError = new Error('exchange rejected');
      const service = new PairingService(connector, hosts, new FakeTokenGenerator(),
        (): number => 3000, 500);
      const result: PairingResult = await service.pair(makeOffer());
      expect(result.exchangedToken).assertEqual(false);
      expect(await hosts.readToken('host-3000')).assertEqual('token-a');
    });

    it('does-not-save-on-unauthorized-status', 0, async () => {
      const kv = new MemoryKeyValueStore();
      const tokens = new MemoryTokenStore();
      const hosts = makeHostStore(kv, tokens);
      const connector = new FakeConnector();
      connector.session.statusError = new PairingFailure(PairingErrorCode.UNAUTHORIZED, 'bad token') as Error;
      const service = new PairingService(connector, hosts, new FakeTokenGenerator(),
        (): number => 4000, 500);
      let code: string = '';
      try {
        await service.pair(makeOffer());
      } catch (error) {
        code = failureCode(error as Error);
      }
      expect(code).assertEqual(PairingErrorCode.UNAUTHORIZED);
      const saved: StoredHostProfile[] | null = await hosts.loadHosts();
      expect(saved?.length).assertEqual(0);
      expect(connector.session.closed).assertEqual(true);
    });

    it('reuses-host-id-for-same-public-key', 0, async () => {
      const kv = new MemoryKeyValueStore();
      const tokens = new MemoryTokenStore();
      const hosts = makeHostStore(kv, tokens);
      const existing = new StoredHostProfile();
      existing.id = 'host-old';
      existing.name = 'Host 7';
      existing.endpoint = 'ws://old';
      existing.publicKeyB64 = 'pk-test';
      existing.lastConnected = 1;
      await hosts.saveHost(existing);
      await hosts.writeToken('host-old', 'old-token');
      const connector = new FakeConnector();
      const service = new PairingService(connector, hosts, new FakeTokenGenerator(),
        (): number => 5000, 500);
      const result: PairingResult = await service.pair(makeOffer());
      expect(result.hostId).assertEqual('host-old');
      expect(result.hostName).assertEqual('Host 7');
      const saved: StoredHostProfile[] | null = await hosts.loadHosts();
      expect(saved?.length).assertEqual(1);
      expect(saved?.[0].endpoint).assertEqual('ws://10.0.2.2:6769');
      expect(await hosts.readToken('host-old')).assertEqual('token-a');
    });

    it('stores-default-session-view-preference', 0, async () => {
      const kv = new MemoryKeyValueStore();
      const preference = new SessionViewPreference(kv);
      expect(await preference.read()).assertEqual(MobileSessionView.TERMINAL);
      expect(await preference.hasStored()).assertEqual(false);
      await preference.save(MobileSessionView.CHAT);
      expect(await preference.read()).assertEqual(MobileSessionView.CHAT);
      expect(await preference.hasStored()).assertEqual(true);
      expect(kv.strings.get('orca:defaultSessionView')).assertEqual('chat');
    });

    it('times-out-without-saving', 0, async () => {
      const kv = new MemoryKeyValueStore();
      const tokens = new MemoryTokenStore();
      const hosts = makeHostStore(kv, tokens);
      const connector = new FakeConnector();
      connector.delayMs = 100;
      const service = new PairingService(connector, hosts, new FakeTokenGenerator(),
        (): number => 6000, 30);
      let code: string = '';
      try {
        await service.pair(makeOffer());
      } catch (error) {
        code = failureCode(error as Error);
      }
      expect(code).assertEqual(PairingErrorCode.TIMEOUT);
      const saved: StoredHostProfile[] | null = await hosts.loadHosts();
      expect(saved?.length).assertEqual(0);
    });
  });
}

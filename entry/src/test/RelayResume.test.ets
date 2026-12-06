import { describe, it, expect } from '@ohos/hypium';
import { HostCatalogStore } from '../main/ets/core/store/HostCatalogStore';
import { StoredHostProfile } from '../main/ets/core/store/HostProfile';
import {
  RelayCredentialRef,
  RelayCredentialStore,
  relayOverlayFromEndpoint
} from '../main/ets/core/store/RelayCredentialStore';
import {
  MobileRelayEndpoint,
  hashRelayCredential
} from '../main/ets/core/relay/relay-contract';
import {
  RelayHttpClient,
  RelayHttpResponse
} from '../main/ets/core/relay/relay-director';
import { RelaySocket, RelaySocketEvents } from '../main/ets/core/relay/relay-socket';
import { RelayHandshakeCryptoFactory } from '../main/ets/core/relay/relay-link';
import {
  AuthReply,
  AuthReplyKind,
  HandshakeCrypto,
  HandshakeFraming,
  ReadyVerdict
} from '../main/ets/core/transport/handshake-types';
import {
  RelayHostConnectionArgs,
  connectHostViaRelay
} from '../main/ets/features/hosts/RelayHostConnection';
import { MemoryKeyValueStore, MemoryRelaySecretStore, MemoryTokenStore } from './StoreTestFakes';

// M4-02B：Relay resume 连接（假 socket/HTTP/crypto，无系统 Kit）。

const HOST_ID: string = 'host-1';
const KEY_B64: string = 'AAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8=';
const RELAY_HOST_ID: string = 'Yw3NKWbEM2aRElRI';
const CURRENT_TOKEN: string = 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA';
const GRACE_TOKEN: string = 'BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB';
const NOW: number = 1_800_000_000_000;

class AutoSocketFactory {
  tokenVersions: Map<string, number> = new Map<string, number>();
  sockets: AutoSocket[] = [];

  create(): RelaySocket {
    const socket = new AutoSocket(this.tokenVersions);
    this.sockets.push(socket);
    return socket;
  }
}

class AutoSocket implements RelaySocket {
  events: RelaySocketEvents | null = null;
  sent: string[] = [];
  closed: boolean = false;
  tokenVersions: Map<string, number>;

  constructor(tokenVersions: Map<string, number>) {
    this.tokenVersions = tokenVersions;
  }

  connect(url: string, events: RelaySocketEvents): void {
    this.events = events;
    events.opened();
  }

  sendText(value: string): boolean {
    this.sent.push(value);
    if (value.indexOf('"type":"relay-auth"') > 0) {
      const record = JSON.parse(value) as Record<string, Object>;
      const credential: string = record['credential'] as string;
      const version: number = this.tokenVersions.get(credential) ?? 0;
      const hello: Record<string, Object> = {};
      hello['type'] = 'relay-hello';
      hello['ok'] = true;
      hello['credentialKind'] = 'resume';
      hello['leaseExpiresAt'] = NOW + 60_000;
      hello['acceptedCredentialVersion'] = version;
      hello['acceptedAs'] = 'current';
      hello['resumeExpiresAt'] = NOW + 30 * 24 * 3600 * 1000;
      setTimeout((): void => {
        if (this.events !== null) {
          this.events.text(JSON.stringify(hello));
        }
      }, 0);
    } else if (value === 'e2ee_hello') {
      setTimeout((): void => {
        if (this.events !== null) {
          this.events.text('ready');
        }
      }, 0);
    } else if (value === 'sealed-auth') {
      setTimeout((): void => {
        if (this.events !== null) {
          this.events.text('authenticated');
        }
      }, 0);
    }
    return true;
  }

  sendBinary(value: ArrayBuffer): boolean {
    return true;
  }

  close(): void {
    this.closed = true;
  }
}

class FakeCrypto implements HandshakeCrypto {
  framing(): HandshakeFraming {
    return HandshakeFraming.V2;
  }

  async start(): Promise<string> {
    return 'e2ee_hello';
  }

  async acceptReadyText(frame: string): Promise<ReadyVerdict> {
    return ReadyVerdict.ACCEPTED;
  }

  transcriptHashB64(): string | null {
    return 'hash';
  }

  async sealAuth(): Promise<string> {
    return 'sealed-auth';
  }

  async sealText(plaintext: string): Promise<string> {
    return 'sealed:' + plaintext;
  }

  classifyAuthReply(plaintext: string): AuthReply {
    const reply = new AuthReply();
    reply.kind = plaintext === 'authenticated' ? AuthReplyKind.AUTHENTICATED : AuthReplyKind.REJECTED;
    return reply;
  }

  openText(frame: string): string | null {
    return frame;
  }

  openBinary(frame: Uint8Array): Uint8Array | null {
    return frame;
  }
}

class TokenAwareHttp implements RelayHttpClient {
  calls: string[] = [];
  failCurrent: boolean = false;

  async postJson(url: string, bodyText: string, timeoutMs: number): Promise<RelayHttpResponse> {
    this.calls.push(bodyText);
    if (this.failCurrent && bodyText.indexOf(CURRENT_TOKEN) > 0) {
      const response = new RelayHttpResponse();
      response.status = 401;
      return response;
    }
    const response = new RelayHttpResponse();
    response.status = 200;
    response.bodyText = JSON.stringify({
      v: 1,
      cellUrl: 'https://relay-c1.onorca.dev',
      assignmentEpoch: 7,
      leaseExpiresAt: NOW + 60_000
    });
    return response;
  }
}

class ResumeContext {
  kv: MemoryKeyValueStore = new MemoryKeyValueStore();
  tokens: MemoryTokenStore = new MemoryTokenStore();
  secrets: MemoryRelaySecretStore = new MemoryRelaySecretStore();
  hosts: HostCatalogStore = new HostCatalogStore(this.kv, this.tokens);
  relay: RelayCredentialStore = new RelayCredentialStore(this.kv, this.secrets, (): number => NOW);
  sockets: AutoSocketFactory = new AutoSocketFactory();
  http: TokenAwareHttp = new TokenAwareHttp();

  async seed(): Promise<void> {
    const host = new StoredHostProfile();
    host.id = HOST_ID;
    host.name = 'Host One';
    host.endpoint = 'ws://192.168.1.10:6768';
    host.publicKeyB64 = KEY_B64;
    host.lastConnected = NOW;
    await this.hosts.saveHost(host);
    await this.hosts.writeToken(HOST_ID, 'device-token-value');
    const endpoint = new MobileRelayEndpoint();
    endpoint.directorUrl = 'https://relay.onorca.dev';
    endpoint.cellUrl = 'https://relay-c1.onorca.dev';
    endpoint.assignmentEpoch = 7;
    endpoint.relayHostId = RELAY_HOST_ID;
    await this.relay.writeInstalledCredential(
      HOST_ID, CURRENT_TOKEN, hashRelayCredential(CURRENT_TOKEN),
      1, NOW + 30 * 24 * 3600 * 1000, relayOverlayFromEndpoint(endpoint));
    this.sockets.tokenVersions.set(CURRENT_TOKEN, 1);
  }

  args(): RelayHostConnectionArgs {
    const args = new RelayHostConnectionArgs();
    args.hostId = HOST_ID;
    args.hosts = this.hosts;
    args.relayStore = this.relay;
    args.socketFactory = (): RelaySocket => this.sockets.create();
    const cryptoFactory: RelayHandshakeCryptoFactory =
      (publicKeyB64: string, deviceToken: string, relayHostId: string): HandshakeCrypto =>
        new FakeCrypto();
    args.cryptoFactory = cryptoFactory;
    args.http = this.http;
    return args;
  }
}

export default function relayResumeTest() {
  describe('relayResume', () => {
    it('resume-connects-with-current-credential', 0, async () => {
      const ctx = new ResumeContext();
      await ctx.seed();
      const result = await connectHostViaRelay(ctx.args());
      expect(result.hostId).assertEqual(HOST_ID);
      expect(result.credentialVersion).assertEqual(1);
      expect(result.acceptedAs).assertEqual('current');
      expect(result.client === null).assertFalse();
      expect(ctx.sockets.sockets.length).assertEqual(1);
      if (result.client !== null) {
        result.client.close();
      }
    });

    it('director-401-falls-back-to-grace-token', 0, async () => {
      const ctx = new ResumeContext();
      await ctx.seed();
      const metadata = await ctx.relay.readCredentialMetadata(HOST_ID);
      if (metadata !== null) {
        const grace = new RelayCredentialRef();
        grace.hash = hashRelayCredential(GRACE_TOKEN);
        grace.version = 2;
        grace.expiresAt = NOW + 30 * 24 * 3600 * 1000;
        metadata.grace = grace;
        await ctx.relay.updateCredentialMetadata(metadata);
        await ctx.relay.writeCredentialToken(HOST_ID, 'grace', GRACE_TOKEN);
      }
      ctx.sockets.tokenVersions.set(GRACE_TOKEN, 2);
      ctx.http.failCurrent = true;
      const result = await connectHostViaRelay(ctx.args());
      expect(result.credentialVersion).assertEqual(2);
      expect(ctx.http.calls.length).assertEqual(2);
      if (result.client !== null) {
        result.client.close();
      }
    });
  });
}

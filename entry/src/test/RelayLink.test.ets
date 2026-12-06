import { describe, it, expect } from '@ohos/hypium';
import {
  AuthReply,
  AuthReplyKind,
  HandshakeCrypto,
  HandshakeFraming,
  ReadyVerdict
} from '../main/ets/core/transport/handshake-types';
import {
  RelayHelloInfo,
  RelayLink,
  RelayLinkEvents,
  RelayLinkOptions,
  RelayMovedEvent,
  RelayOuterError
} from '../main/ets/core/relay/relay-link';
import {
  RelayClientState,
  RelayCredentialMismatchError,
  RelayRpcClient,
  RelayRpcClientOptions
} from '../main/ets/core/relay/relay-rpc-client';
import { RelaySocket, RelaySocketEvents } from '../main/ets/core/relay/relay-socket';

// M4-02B：Relay 外层/内层状态机与 RPC 客户端（假 socket/crypto，无系统 Kit）。

const RELAY_HOST_ID: string = 'Yw3NKWbEM2aRElRI';
const INVITE: string = 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA';

class FakeSocket implements RelaySocket {
  events: RelaySocketEvents | null = null;
  url: string = '';
  sent: string[] = [];
  closed: boolean = false;

  connect(url: string, events: RelaySocketEvents): void {
    this.url = url;
    this.events = events;
    events.opened();
  }

  sendText(value: string): boolean {
    this.sent.push(value);
    return true;
  }

  sendBinary(value: ArrayBuffer): boolean {
    return true;
  }

  close(): void {
    this.closed = true;
  }

  receive(value: string): void {
    if (this.events !== null) {
      this.events.text(value);
    }
  }

  serverClose(code: number, reason: string): void {
    if (this.events !== null) {
      this.events.closed(code, reason);
    }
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
    return 'transcript-hash';
  }

  async sealAuth(): Promise<string> {
    return 'sealed-auth';
  }

  async sealText(plaintext: string): Promise<string> {
    return 'sealed:' + plaintext;
  }

  classifyAuthReply(plaintext: string): AuthReply {
    const reply = new AuthReply();
    if (plaintext === 'authenticated') {
      reply.kind = AuthReplyKind.AUTHENTICATED;
      return reply;
    }
    reply.kind = AuthReplyKind.REJECTED;
    reply.type = 'e2ee_error';
    reply.errorCode = 'unauthorized';
    return reply;
  }

  openText(frame: string): string | null {
    return frame;
  }

  openBinary(frame: Uint8Array): Uint8Array | null {
    return frame;
  }
}

class LinkEvents implements RelayLinkEvents {
  hello: RelayHelloInfo | null = null;
  authenticated: boolean = false;
  moved: RelayMovedEvent | null = null;
  closed: RelayOuterError | null = null;
  texts: string[] = [];

  onHello(hello: RelayHelloInfo): void {
    this.hello = hello;
  }

  onAuthenticated(): void {
    this.authenticated = true;
  }

  onText(plaintext: string): void {
    this.texts.push(plaintext);
  }

  onBinary(plaintext: ArrayBuffer): void {
  }

  onMoved(moved: RelayMovedEvent): void {
    this.moved = moved;
  }

  onClosed(error: RelayOuterError): void {
    this.closed = error;
  }
}

function linkOptions(): RelayLinkOptions {
  const options = new RelayLinkOptions();
  options.cellUrl = 'https://relay-c1.onorca.dev';
  options.relayHostId = RELAY_HOST_ID;
  options.credential = INVITE;
  options.expectedCredentialKind = 'invite';
  options.deviceToken = 'device-token-value';
  options.desktopPublicKeyB64 = 'public-key';
  options.helloTimeoutMs = 2_000;
  options.handshakeTimeoutMs = 2_000;
  return options;
}

function waitTick(): Promise<void> {
  return new Promise<void>((resolve: () => void): void => {
    setTimeout(resolve, 10);
  });
}

function helloInvite(): string {
  return '{"type":"relay-hello","ok":true,"credentialKind":"invite","leaseExpiresAt":1800000000000}';
}

async function authenticate(socket: FakeSocket): Promise<void> {
  socket.receive(helloInvite());
  await waitTick();
  socket.receive('ready');
  await waitTick();
  socket.receive('authenticated');
  await waitTick();
}

export default function relayLinkTest() {
  describe('relayLink', () => {
    it('outer-hello-then-e2ee-authenticates', 0, async () => {
      const socket = new FakeSocket();
      const events = new LinkEvents();
      const link = new RelayLink(linkOptions(), events, (): RelaySocket => socket,
        (): HandshakeCrypto => new FakeCrypto());
      link.connect();
      expect(socket.sent[0].indexOf('"type":"relay-auth"') > 0).assertTrue();
      expect(socket.sent[0].indexOf(INVITE) > 0).assertTrue();
      expect(socket.url).assertEqual('wss://relay-c1.onorca.dev/v1/connect/' + RELAY_HOST_ID);

      await authenticate(socket);
      expect(events.hello === null ? '' : events.hello.credentialKind).assertEqual('invite');
      expect(events.authenticated).assertTrue();
      expect(link.isAuthenticated()).assertTrue();
      expect(socket.sent.indexOf('e2ee_hello') >= 0).assertTrue();
      expect(socket.sent.indexOf('sealed-auth') >= 0).assertTrue();

      const sealed = await link.sealText('rpc-request');
      expect(sealed === null ? '' : sealed).assertEqual('sealed:rpc-request');

      socket.receive('plaintext-event');
      await waitTick();
      expect(events.texts.indexOf('plaintext-event') >= 0).assertTrue();

      socket.serverClose(4404, '');
      expect(events.closed === null ? -1 : events.closed.code).assertEqual(4404);
      expect(events.closed === null ? '' : events.closed.kind).assertEqual('host-offline');
    });

    it('hello-refusal-is-credential-refusal', 0, async () => {
      const socket = new FakeSocket();
      const events = new LinkEvents();
      const link = new RelayLink(linkOptions(), events, (): RelaySocket => socket,
        (): HandshakeCrypto => new FakeCrypto());
      link.connect();
      socket.receive('{"type":"relay-hello","ok":false,"code":4401}');
      socket.serverClose(4401, '');
      expect(events.closed === null ? false : events.closed.rejectedByRelayHello).assertTrue();
      expect(events.closed === null ? '' : events.closed.kind).assertEqual('credential-refused');
    });

    it('bare-4401-is-not-credential-refusal', 0, () => {
      const socket = new FakeSocket();
      const events = new LinkEvents();
      const link = new RelayLink(linkOptions(), events, (): RelaySocket => socket,
        (): HandshakeCrypto => new FakeCrypto());
      link.connect();
      socket.serverClose(4401, '');
      expect(events.closed === null ? true : events.closed.rejectedByRelayHello).assertFalse();
      expect(events.closed === null ? '' : events.closed.kind).assertEqual('transport');
    });

    it('signed-out-reason-keeps-host-semantics', 0, () => {
      const socket = new FakeSocket();
      const events = new LinkEvents();
      const link = new RelayLink(linkOptions(), events, (): RelaySocket => socket,
        (): HandshakeCrypto => new FakeCrypto());
      link.connect();
      socket.serverClose(4401, 'signed-out');
      expect(events.closed === null ? '' : events.closed.kind).assertEqual('signed-out');
    });

    it('inner-e2ee-auth-rejection-is-flagged', 0, async () => {
      const socket = new FakeSocket();
      const events = new LinkEvents();
      const link = new RelayLink(linkOptions(), events, (): RelaySocket => socket,
        (): HandshakeCrypto => new FakeCrypto());
      link.connect();
      socket.receive(helloInvite());
      await waitTick();
      socket.receive('ready');
      await waitTick();
      socket.receive('auth-rejected');
      await waitTick();
      expect(events.closed === null ? false : events.closed.authRejected).assertTrue();
    });

    it('relay-moved-before-hello-closes-with-event', 0, () => {
      const socket = new FakeSocket();
      const events = new LinkEvents();
      const link = new RelayLink(linkOptions(), events, (): RelaySocket => socket,
        (): HandshakeCrypto => new FakeCrypto());
      link.connect();
      socket.receive('{"type":"relay-moved","v":1,"cellUrl":"https://relay-c2.onorca.dev","assignmentEpoch":8}');
      expect(events.moved === null ? 0 : events.moved.assignmentEpoch).assertEqual(8);
      expect(socket.closed).assertTrue();
    });

    it('unexpected-credential-kind-fails', 0, () => {
      const socket = new FakeSocket();
      const events = new LinkEvents();
      const link = new RelayLink(linkOptions(), events, (): RelaySocket => socket,
        (): HandshakeCrypto => new FakeCrypto());
      link.connect();
      socket.receive('{"type":"relay-hello","ok":true,"credentialKind":"resume","leaseExpiresAt":1800000000000,' +
        '"acceptedCredentialVersion":1,"acceptedAs":"current","resumeExpiresAt":1800000600000}');
      expect(events.closed === null).assertFalse();
      expect(events.closed === null ? '' : events.closed.kind).assertEqual('transport');
    });

    it('rpc-client-version-mismatch-rejects', 0, async () => {
      const socket = new FakeSocket();
      const options = new RelayRpcClientOptions();
      options.cellUrl = 'https://relay-c1.onorca.dev';
      options.relayHostId = RELAY_HOST_ID;
      options.credential = INVITE;
      options.expectedCredentialKind = 'resume';
      options.deviceToken = 'device-token-value';
      options.desktopPublicKeyB64 = 'public-key';
      options.expectedCredentialVersion = 3;
      options.connectTimeoutMs = 2_000;
      const client = new RelayRpcClient(options, (): RelaySocket => socket,
        (): HandshakeCrypto => new FakeCrypto());
      const connectPromise = client.connect();
      socket.receive('{"type":"relay-hello","ok":true,"credentialKind":"resume","leaseExpiresAt":1800000000000,' +
        '"acceptedCredentialVersion":2,"acceptedAs":"current","resumeExpiresAt":1800000600000}');
      let mismatched: boolean = false;
      try {
        await connectPromise;
      } catch (error) {
        mismatched = error instanceof RelayCredentialMismatchError;
      }
      expect(mismatched).assertTrue();
      expect(client.getState()).assertEqual(RelayClientState.FAILED);
    });

    it('rpc-client-request-response', 0, async () => {
      const socket = new FakeSocket();
      const options = new RelayRpcClientOptions();
      options.cellUrl = 'https://relay-c1.onorca.dev';
      options.relayHostId = RELAY_HOST_ID;
      options.credential = INVITE;
      options.expectedCredentialKind = 'invite';
      options.deviceToken = 'device-token-value';
      options.desktopPublicKeyB64 = 'public-key';
      options.connectTimeoutMs = 2_000;
      options.requestTimeoutMs = 2_000;
      const client = new RelayRpcClient(options, (): RelaySocket => socket,
        (): HandshakeCrypto => new FakeCrypto());
      const connectPromise = client.connect();
      socket.receive(helloInvite());
      await waitTick();
      socket.receive('ready');
      await waitTick();
      socket.receive('authenticated');
      await waitTick();
      const hello = await connectPromise;
      expect(hello.credentialKind).assertEqual('invite');
      expect(client.getState()).assertEqual(RelayClientState.CONNECTED);

      const requestPromise = client.request('status.get');
      await waitTick();
      const sealed = socket.sent[socket.sent.length - 1];
      expect(sealed.substring(0, 7)).assertEqual('sealed:');
      const frame = JSON.parse(sealed.substring(7)) as Record<string, Object>;
      const id: string = frame['id'] as string;
      const reply: Record<string, Object> = {};
      reply['id'] = id;
      reply['ok'] = true;
      const result: Record<string, Object> = {};
      result['machineName'] = 'desk';
      reply['result'] = result;
      socket.receive(JSON.stringify(reply));
      const response = await requestPromise;
      expect(response.ok).assertTrue();
      client.close();
      expect(client.getState()).assertEqual(RelayClientState.CLOSED);
    });
  });
}

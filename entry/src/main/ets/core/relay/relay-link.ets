/**
 * Relay 外层链路 + 内层 E2EE v2（M4-02B）。
 * 外层：relay-auth → relay-hello / relay-moved（严格解析）；
 * 内层：复用 HandshakeMachine 与注入的 HandshakeCrypto（relay 五键上下文）。
 * 本文件不导入系统 Kit，socket 与 crypto 均由调用方注入，便于本地单测。
 */
import {
  HandshakeCrypto,
  HandshakeEvents
} from '../transport/handshake-types';
import { HandshakeMachine } from '../transport/handshake-machine';
import {
  RelayCloseKind,
  RelayHello,
  classifyRelayClose,
  parseRelayHello,
  parseRelayMoved,
  relayConnectWebSocketUrl
} from './relay-contract';
import { RelaySocket, RelaySocketEvents, RelaySocketFactory } from './relay-socket';

const RELAY_ERROR_CLOSE_GRACE_MS: number = 250;
const DEFAULT_HELLO_TIMEOUT_MS: number = 10_000;
const DEFAULT_HANDSHAKE_TIMEOUT_MS: number = 10_000;

export class RelayOuterError extends Error {
  code: number;
  rejectedByRelayHello: boolean;
  closeReason: string;
  kind: RelayCloseKind;
  /** true = 内层 E2EE 鉴权被拒（设备令牌问题），不是外层 relay 凭据裁决。 */
  authRejected: boolean = false;

  constructor(code: number, rejectedByRelayHello: boolean, closeReason: string) {
    super(`relay_outer_${code}`);
    this.name = 'RelayOuterError';
    this.code = code;
    this.rejectedByRelayHello = rejectedByRelayHello;
    this.closeReason = closeReason;
    this.kind = classifyRelayClose(code, rejectedByRelayHello, closeReason);
  }
}

export class RelayLinkError extends Error {
  constructor(message: string) {
    super(message);
    this.name = 'RelayLinkError';
  }
}

export class RelayMovedEvent {
  cellUrl: string = '';
  assignmentEpoch: number = 0;
}

export class RelayHelloInfo {
  credentialKind: string = '';
  leaseExpiresAt: number = 0;
  acceptedCredentialVersion: number = 0;
  acceptedAs: string = '';
  resumeExpiresAt: number = 0;
  graceExpiresAt?: number;
}

export interface RelayLinkEvents {
  onHello(hello: RelayHelloInfo): void;
  onAuthenticated(): void;
  onText(plaintext: string): void;
  onBinary(plaintext: ArrayBuffer): void;
  onMoved(moved: RelayMovedEvent): void;
  onClosed(error: RelayOuterError): void;
}

export class RelayLinkOptions {
  cellUrl: string = '';
  relayHostId: string = '';
  credential: string = '';
  expectedCredentialKind: string = 'invite';
  deviceToken: string = '';
  desktopPublicKeyB64: string = '';
  helloTimeoutMs: number = DEFAULT_HELLO_TIMEOUT_MS;
  handshakeTimeoutMs: number = DEFAULT_HANDSHAKE_TIMEOUT_MS;
}

export type RelayHandshakeCryptoFactory = (
  desktopPublicKeyB64: string,
  deviceToken: string,
  relayHostId: string
) => HandshakeCrypto;

class LinkHandshakeEvents implements HandshakeEvents {
  private link: RelayLink;
  private generation: number;

  constructor(link: RelayLink, generation: number) {
    this.link = link;
    this.generation = generation;
  }

  sendText(text: string): void {
    this.link.sendRawTextForGeneration(text, this.generation);
  }

  readyAccepted(): void {
  }

  authenticated(): void {
    this.link.handleAuthenticated(this.generation);
  }

  authRejected(reason: string): void {
    this.link.handleAuthRejected(reason, this.generation);
  }

  protocolError(error: Error): void {
    this.link.handleHandshakeFailure(`relay e2ee protocol error: ${error.message}`, this.generation);
  }

  text(plaintext: string): void {
    this.link.handlePlaintext(plaintext, this.generation);
  }

  binary(bytes: ArrayBuffer): void {
    this.link.handlePlainBinary(bytes, this.generation);
  }
}

export class RelayLink {
  private options: RelayLinkOptions;
  private events: RelayLinkEvents;
  private socketFactory: RelaySocketFactory;
  private cryptoFactory: RelayHandshakeCryptoFactory;
  private socket: RelaySocket | null = null;
  private machine: HandshakeMachine | null = null;
  private helloInfo: RelayHelloInfo | null = null;
  private outerReady: boolean = false;
  private authenticated: boolean = false;
  private closed: boolean = false;
  private moved: boolean = false;
  private rejectedHelloCode: number | null = null;
  private generation: number = 0;
  private helloTimer: number = 0;
  private handshakeTimer: number = 0;
  private closeGraceTimer: number = 0;

  constructor(
    options: RelayLinkOptions,
    events: RelayLinkEvents,
    socketFactory: RelaySocketFactory,
    cryptoFactory: RelayHandshakeCryptoFactory
  ) {
    this.options = options;
    this.events = events;
    this.socketFactory = socketFactory;
    this.cryptoFactory = cryptoFactory;
  }

  connect(): void {
    this.generation += 1;
    const socket: RelaySocket = this.socketFactory();
    this.socket = socket;
    const events: RelaySocketEvents = new LinkSocketEvents(this, this.generation);
    this.helloTimer = setTimeout((): void => {
      if (!this.closed && !this.outerReady && !this.moved) {
        this.failOuter(1006, false, 'relay hello timeout');
      }
    }, this.options.helloTimeoutMs);
    socket.connect(
      relayConnectWebSocketUrl(this.options.cellUrl, this.options.relayHostId),
      events
    );
  }

  getHelloInfo(): RelayHelloInfo | null {
    return this.helloInfo;
  }

  isAuthenticated(): boolean {
    return this.authenticated && !this.closed;
  }

  sendRawText(text: string): void {
    const socket: RelaySocket | null = this.socket;
    if (socket !== null && !this.closed) {
      socket.sendText(text);
    }
  }

  /** 供 socket 事件层调用；代际守卫阻止旧 socket 的迟到事件。 */
  sendRawTextForGeneration(text: string, generation: number): void {
    if (generation !== this.generation || this.closed) {
      return;
    }
    this.sendRawText(text);
  }

  async sealText(plaintext: string): Promise<string | null> {
    const machine: HandshakeMachine | null = this.machine;
    if (machine === null || !this.authenticated || this.closed) {
      return null;
    }
    return machine.sealText(plaintext);
  }

  close(): void {
    if (this.closed) {
      return;
    }
    this.closed = true;
    this.clearTimers();
    this.generation += 1;
    const socket: RelaySocket | null = this.socket;
    this.socket = null;
    this.machine = null;
    if (socket !== null) {
      socket.close();
    }
  }

  // ---- socket events ----

  handleOpened(generation: number): void {
    if (generation !== this.generation || this.closed) {
      return;
    }
    this.sendRawText(JSON.stringify({
      type: 'relay-auth',
      v: 1,
      mode: 'connect',
      credential: this.options.credential
    }));
  }

  handleSocketText(value: string, generation: number): void {
    if (generation !== this.generation || this.closed) {
      return;
    }
    if (!this.outerReady) {
      this.acceptOuterFrame(value);
      return;
    }
    const machine: HandshakeMachine | null = this.machine;
    if (machine !== null) {
      machine.handleText(value).catch((error: Error): void => {
        this.handleHandshakeFailure(`relay inbound text failed: ${error.message}`, generation);
      });
    }
  }

  handleSocketBinary(value: ArrayBuffer, generation: number): void {
    if (generation !== this.generation || this.closed) {
      return;
    }
    const machine: HandshakeMachine | null = this.machine;
    if (machine !== null) {
      machine.handleBinary(new Uint8Array(value)).catch((error: Error): void => {
        this.handleHandshakeFailure(`relay inbound binary failed: ${error.message}`, generation);
      });
    }
  }

  handleSocketClosed(code: number, reason: string, generation: number): void {
    if (generation !== this.generation || this.closed) {
      return;
    }
    const rejected: boolean = this.rejectedHelloCode !== null;
    const effectiveCode: number = rejected ? (this.rejectedHelloCode as number) : code;
    this.failOuter(effectiveCode, rejected, reason);
  }

  handleSocketError(message: string, generation: number): void {
    if (generation !== this.generation || this.closed) {
      return;
    }
    // 原生 WebSocket 通常先 error 再 close；等待 close 以保留外层关闭码。
    if (this.closeGraceTimer === 0) {
      this.closeGraceTimer = setTimeout((): void => {
        this.closeGraceTimer = 0;
        if (!this.closed) {
          this.failOuter(1006, this.rejectedHelloCode !== null, message);
        }
      }, RELAY_ERROR_CLOSE_GRACE_MS);
    }
  }

  // ---- handshake events ----

  handleAuthenticated(generation: number): void {
    if (generation !== this.generation || this.closed) {
      return;
    }
    this.clearHandshakeTimer();
    this.authenticated = true;
    this.events.onAuthenticated();
  }

  handlePlaintext(plaintext: string, generation: number): void {
    if (generation !== this.generation || this.closed) {
      return;
    }
    this.events.onText(plaintext);
  }

  handlePlainBinary(bytes: ArrayBuffer, generation: number): void {
    if (generation !== this.generation || this.closed) {
      return;
    }
    this.events.onBinary(bytes);
  }

  handleAuthRejected(reason: string, generation: number): void {
    if (generation !== this.generation || this.closed) {
      return;
    }
    this.closed = true;
    this.clearTimers();
    this.generation += 1;
    const socket: RelaySocket | null = this.socket;
    this.socket = null;
    this.machine = null;
    if (socket !== null) {
      socket.close();
    }
    const error = new RelayOuterError(1006, false, reason);
    error.authRejected = true;
    this.events.onClosed(error);
  }

  handleHandshakeFailure(message: string, generation: number): void {
    if (generation !== this.generation || this.closed) {
      return;
    }
    this.closed = true;
    this.clearTimers();
    this.generation += 1;
    const socket: RelaySocket | null = this.socket;
    this.socket = null;
    this.machine = null;
    if (socket !== null) {
      socket.close();
    }
    this.events.onClosed(new RelayOuterError(1006, false, message));
  }

  // ---- outer protocol ----

  private acceptOuterFrame(value: string): void {
    const hello: RelayHello | null = parseRelayHello(value);
    if (hello !== null) {
      this.acceptHello(hello);
      return;
    }
    const moved = parseRelayMoved(value);
    if (moved !== null) {
      this.moved = true;
      this.clearHelloTimer();
      const event = new RelayMovedEvent();
      event.cellUrl = moved.cellUrl;
      event.assignmentEpoch = moved.assignmentEpoch;
      this.events.onMoved(event);
      this.close();
      return;
    }
    this.failOuter(1006, false, 'invalid relay outer frame');
  }

  private acceptHello(hello: RelayHello): void {
    this.clearHelloTimer();
    if (!hello.ok) {
      // 等待随后的 close 保留 reason；hello 明确拒绝才是凭据裁决。
      this.rejectedHelloCode = hello.code;
      this.awaitClose();
      return;
    }
    if (hello.credentialKind !== this.options.expectedCredentialKind) {
      this.failOuter(1006, false, 'unexpected relay credential kind');
      return;
    }
    const info = new RelayHelloInfo();
    info.credentialKind = hello.credentialKind;
    info.leaseExpiresAt = hello.leaseExpiresAt;
    info.acceptedCredentialVersion = hello.acceptedCredentialVersion;
    info.acceptedAs = hello.acceptedAs;
    info.resumeExpiresAt = hello.resumeExpiresAt;
    info.graceExpiresAt = hello.graceExpiresAt;
    this.helloInfo = info;
    this.outerReady = true;
    this.events.onHello(info);
    const generation: number = this.generation;
    try {
      const crypto: HandshakeCrypto = this.cryptoFactory(
        this.options.desktopPublicKeyB64,
        this.options.deviceToken,
        this.options.relayHostId
      );
      this.machine = new HandshakeMachine(crypto, new LinkHandshakeEvents(this, generation));
    } catch (error) {
      this.handleHandshakeFailure(`relay crypto init failed: ${(error as Error).message}`, generation);
      return;
    }
    this.handshakeTimer = setTimeout((): void => {
      if (generation === this.generation && !this.authenticated && !this.closed) {
        this.handleHandshakeFailure('relay e2ee handshake timeout', generation);
      }
    }, this.options.handshakeTimeoutMs);
    this.machine.start().catch((error: Error): void => {
      this.handleHandshakeFailure(`relay e2ee start failed: ${error.message}`, generation);
    });
  }

  private awaitClose(): void {
    if (this.closeGraceTimer !== 0) {
      clearTimeout(this.closeGraceTimer);
    }
    this.closeGraceTimer = setTimeout((): void => {
      this.closeGraceTimer = 0;
      if (!this.closed && this.rejectedHelloCode !== null) {
        this.failOuter(this.rejectedHelloCode, true, '');
      }
    }, RELAY_ERROR_CLOSE_GRACE_MS);
  }

  private failOuter(code: number, rejected: boolean, reason: string): void {
    if (this.closed) {
      return;
    }
    this.closed = true;
    this.clearTimers();
    this.generation += 1;
    const socket: RelaySocket | null = this.socket;
    this.socket = null;
    this.machine = null;
    if (socket !== null) {
      socket.close();
    }
    this.events.onClosed(new RelayOuterError(code, rejected, reason));
  }

  private clearHelloTimer(): void {
    if (this.helloTimer !== 0) {
      clearTimeout(this.helloTimer);
      this.helloTimer = 0;
    }
  }

  private clearHandshakeTimer(): void {
    if (this.handshakeTimer !== 0) {
      clearTimeout(this.handshakeTimer);
      this.handshakeTimer = 0;
    }
  }

  private clearTimers(): void {
    this.clearHelloTimer();
    this.clearHandshakeTimer();
    if (this.closeGraceTimer !== 0) {
      clearTimeout(this.closeGraceTimer);
      this.closeGraceTimer = 0;
    }
  }
}

class LinkSocketEvents implements RelaySocketEvents {
  private link: RelayLink;
  private generation: number;

  constructor(link: RelayLink, generation: number) {
    this.link = link;
    this.generation = generation;
  }

  opened(): void {
    this.link.handleOpened(this.generation);
  }

  text(value: string): void {
    this.link.handleSocketText(value, this.generation);
  }

  binary(value: ArrayBuffer): void {
    this.link.handleSocketBinary(value, this.generation);
  }

  closed(code: number, reason: string): void {
    this.link.handleSocketClosed(code, reason, this.generation);
  }

  error(message: string): void {
    this.link.handleSocketError(message, this.generation);
  }
}

/**
 * 直连 WebSocket RPC 客户端（M0 基础版）。
 * Ported from: mobile/src/transport/rpc/direct-rpc-client.ts、rpc-client-socket-session.ts @ 2026-12-01
 * 改动说明：HarmonyOS WebSocket 无 readyState/bufferedAmount；M0 只实现单次连接、v2→4001→legacy
 * 回退、握手、请求/响应与超时；重连退避、Relay、压缩与 staged reply 留 M1/M4。
 */
import { webSocket } from '@kit.NetworkKit';
import { BusinessError } from '@kit.BasicServicesKit';
import {
  HandshakeCrypto,
  HandshakeEvents,
  HandshakeFraming,
  HandshakeState
} from './handshake-types';
import { HandshakeMachine } from './handshake-machine';
import { FramingPolicy, LatchGate } from './handshake-policy';
import { LegacyHandshakeCrypto } from './legacy-handshake';
import { V2HandshakeCrypto } from './v2-handshake';
import { RpcFrameKind, RpcResponse, parseRpcFrame } from './rpc-envelope';
import { RpcRequestTracker } from './rpc-request-tracker';
import { VersionGateResult, readVersionGate } from './protocol-version';
import { RpcClientContract } from './rpc-client-contract';
import { readStagedReplyResponse } from './rpc-staged-reply';

export enum TransportConnectionState {
  IDLE = 'idle',
  CONNECTING = 'connecting',
  HANDSHAKING = 'handshaking',
  CONNECTED = 'connected',
  AUTH_FAILED = 'auth-failed',
  CLOSED = 'closed'
}

export class AuthRejectedError extends Error {
  constructor(reason: string) {
    super(reason);
    this.name = 'AuthRejectedError';
  }
}

export class HelloRefusedError extends Error {
  constructor(reason: string) {
    super(reason);
    this.name = 'HelloRefusedError';
  }
}

export class DirectRpcClientOptions {
  endpoint: string = '';
  deviceToken: string = '';
  serverPublicKeyB64: string = '';
  connectTimeoutMs: number = 12_000;
  handshakeTimeoutMs: number = 10_000;
  requestTimeoutMs: number = 30_000;
}

/** 将握手事件转给 client；带代际守卫，旧 socket 的迟到事件不得影响新连接。 */
class ClientHandshakeEvents implements HandshakeEvents {
  private client: DirectRpcClient;
  private generation: number;

  constructor(client: DirectRpcClient, generation: number) {
    this.client = client;
    this.generation = generation;
  }

  private current(): boolean {
    return this.client.isCurrentGeneration(this.generation);
  }

  sendText(text: string): void {
    if (this.current()) {
      this.client.handleHandshakeSendText(text);
    }
  }

  readyAccepted(): void {
  }

  authenticated(): void {
    if (this.current()) {
      this.client.handleHandshakeAuthenticated();
    }
  }

  authRejected(reason: string): void {
    if (this.current()) {
      this.client.handleHandshakeAuthRejected(reason);
    }
  }

  protocolError(error: Error): void {
    if (this.current()) {
      this.client.handleHandshakeProtocolError(error);
    }
  }

  text(plaintext: string): void {
    if (this.current()) {
      this.client.handleRpcText(plaintext);
    }
  }

  binary(bytes: Uint8Array): void {
    if (this.current()) {
      this.client.handleInboundBinary(bytes, this.generation);
    }
  }
}

export class DirectRpcClient implements RpcClientContract {
  private options: DirectRpcClientOptions;
  private policy: FramingPolicy;
  private tracker: RpcRequestTracker;
  private socket: webSocket.WebSocket | null = null;
  private machine: HandshakeMachine | null = null;
  private framing: HandshakeFraming = HandshakeFraming.V2;
  private state: TransportConnectionState = TransportConnectionState.IDLE;
  private closing: boolean = false;
  private generation: number = 0;
  private connectResolve: ((value: void) => void) | null = null;
  private connectReject: ((reason: Error) => void) | null = null;
  private connectTimer: number = 0;
  private handshakeTimer: number = 0;
  private binaryHandler: ((bytes: Uint8Array) => void) | null = null;

  constructor(options: DirectRpcClientOptions, latch: LatchGate) {
    this.options = options;
    this.policy = new FramingPolicy(options.serverPublicKeyB64, latch);
    this.tracker = new RpcRequestTracker(
      (text: string): Promise<boolean> => this.sendEncryptedRpcText(text),
      options.deviceToken,
      options.requestTimeoutMs
    );
  }

  getState(): TransportConnectionState {
    return this.state;
  }

  isConnected(): boolean {
    return this.state === TransportConnectionState.CONNECTED;
  }

  onBinaryFrame(callback: ((bytes: Uint8Array) => void) | null): void {
    this.binaryHandler = callback;
  }

  /** 解密后的入站二进制帧；旧代际迟到帧不得投递。 */
  handleInboundBinary(bytes: Uint8Array, generation: number): void {
    if (this.closing || generation !== this.generation) {
      return;
    }
    const handler = this.binaryHandler;
    if (handler === null) {
      return;
    }
    try {
      handler(bytes);
    } catch (error) {
      // 业务回调异常不应中断传输。
    }
  }

  getFraming(): HandshakeFraming {
    return this.framing;
  }

  async connect(): Promise<void> {
    if (this.state === TransportConnectionState.CONNECTING ||
      this.state === TransportConnectionState.HANDSHAKING) {
      return Promise.reject(new Error('connect already in progress'));
    }
    if (this.state === TransportConnectionState.CONNECTED) {
      return Promise.resolve();
    }
    this.closing = false;
    try {
      await this.policy.hydrate();
    } catch (error) {
      // latch 读失败时保持 fail-closed：后续 mayUseLegacy 为 false。
    }
    return this.dialWithFallback();
  }

  /** 旧 generation 的 socket/握手事件一律忽略。 */
  isCurrentGeneration(generation: number): boolean {
    return generation === this.generation && !this.closing;
  }

  async request(method: string, params?: Object, timeoutMs?: number): Promise<RpcResponse> {
    if (this.state !== TransportConnectionState.CONNECTED) {
      throw new Error(`Not connected: ${method}`);
    }
    const effectiveTimeout: number = timeoutMs === undefined ? this.options.requestTimeoutMs : timeoutMs;
    const deadline: number = Date.now() + effectiveTimeout;
    const first: RpcResponse = await this.tracker.request(method, params, effectiveTimeout);
    return readStagedReplyResponse(
      first,
      (readMethod: string, readParams: Object, readTimeout: number): Promise<RpcResponse> =>
        this.tracker.request(readMethod, readParams, readTimeout),
      deadline);
  }

  /** 建立流式订阅；返回请求 id，后续用 unsubscribe(id) 取消。 */
  subscribe(
    method: string,
    params: Object | undefined,
    onEvent: (response: RpcResponse) => void,
    onError: (error: Error) => void,
    timeoutMs?: number
  ): string {
    if (this.state !== TransportConnectionState.CONNECTED) {
      throw new Error(`Not connected: ${method}`);
    }
    return this.tracker.startSubscription(method, params, onEvent, onError, timeoutMs);
  }

  unsubscribe(id: string): void {
    this.tracker.unsubscribe(id);
  }

  readVersionGate(): Promise<VersionGateResult> {
    return readVersionGate((method: string): Promise<RpcResponse> => this.request(method));
  }

  close(): void {
    this.closing = true;
    this.generation += 1;
    this.clearTimers();
    this.state = TransportConnectionState.CLOSED;
    this.tracker.rejectAll('Client closed');
    const reject = this.connectReject;
    this.connectResolve = null;
    this.connectReject = null;
    if (reject !== null) {
      reject(new Error('Client closed') as Error);
    }
    const socket = this.socket;
    this.socket = null;
    this.machine = null;
    if (socket !== null) {
      socket.close().catch((): void => {});
    }
  }

  private async dialWithFallback(): Promise<void> {
    let lastError: Error = new Error('connect failed');
    for (let attempt = 0; attempt < 2; attempt++) {
      const framing: HandshakeFraming = this.policy.framingForNextDial();
      try {
        await this.dial(framing);
        return;
      } catch (error) {
        lastError = error as Error;
        if (error instanceof HelloRefusedError && this.policy.mayUseLegacy()) {
          continue;
        }
        throw error as Error;
      }
    }
    throw lastError;
  }

  private dial(framing: HandshakeFraming): Promise<void> {
    this.framing = framing;
    this.state = TransportConnectionState.CONNECTING;
    this.generation += 1;
    const generation: number = this.generation;
    return new Promise<void>((resolve: (value: void) => void,
      reject: (reason?: Error) => void): void => {
      this.connectResolve = resolve;
      this.connectReject = (reason: Error): void => {
        reject(reason);
      };
      let socket: webSocket.WebSocket;
      try {
        socket = webSocket.createWebSocket();
      } catch (error) {
        this.failConnect(error as Error);
        return;
      }
      this.socket = socket;
      this.attachHandlers(socket, generation);
      socket.connect(this.options.endpoint).then((ok: boolean): void => {
        if (generation !== this.generation) {
          return;
        }
        if (!ok) {
          this.failConnect(new Error('WebSocket connect returned false'));
        }
      }).catch((error: BusinessError): void => {
        if (generation === this.generation) {
          this.failConnect(new Error(`WebSocket connect failed: ${error.code}`));
        }
      });
      this.connectTimer = setTimeout((): void => {
        if (generation === this.generation) {
          this.failConnect(new Error('WebSocket connect timeout'));
        }
      }, this.options.connectTimeoutMs);
    });
  }

  private attachHandlers(socket: webSocket.WebSocket, generation: number): void {
    socket.on('open', (err: BusinessError, data: Object): void => {
      if (generation !== this.generation) {
        return;
      }
      if (err !== undefined && err !== null) {
        this.failConnect(new Error(`WebSocket open error: ${err.code}`));
        return;
      }
      this.handleSocketOpen(generation);
    });
    socket.on('message', (err: BusinessError, data: string | ArrayBuffer): void => {
      if (err !== undefined && err !== null || generation !== this.generation) {
        return;
      }
      this.handleInbound(data, generation);
    });
    socket.on('close', (err: BusinessError, result: webSocket.CloseResult): void => {
      if (generation === this.generation) {
        this.handleSocketClosed(result, generation);
      }
    });
    socket.on('error', (err: BusinessError): void => {
      if (generation !== this.generation) {
        return;
      }
      if (this.state === TransportConnectionState.CONNECTED) {
        this.handleTransportFailure(new Error(`WebSocket error: ${err.code}`));
      } else if (this.state !== TransportConnectionState.CLOSED &&
        this.state !== TransportConnectionState.AUTH_FAILED) {
        this.failConnect(new Error(`WebSocket error: ${err.code}`));
      }
    });
  }

  private handleSocketOpen(generation: number): void {
    this.clearConnectTimer();
    if (this.closing || generation !== this.generation) {
      return;
    }
    this.state = TransportConnectionState.HANDSHAKING;
    let crypto: HandshakeCrypto;
    try {
      crypto = this.framing === HandshakeFraming.V2
        ? new V2HandshakeCrypto(this.options.serverPublicKeyB64, this.options.deviceToken)
        : new LegacyHandshakeCrypto(
          this.options.serverPublicKeyB64,
          this.options.deviceToken,
          (): boolean => this.policy.mayUseLegacy()
        );
    } catch (error) {
      this.failConnect(error as Error);
      return;
    }
    this.machine = new HandshakeMachine(crypto, new ClientHandshakeEvents(this, generation));
    this.handshakeTimer = setTimeout((): void => {
      if (generation === this.generation) {
        this.failConnect(new Error('E2EE handshake timeout'));
      }
    }, this.options.handshakeTimeoutMs);
    this.machine.start().catch((error: Error): void => {
      if (generation === this.generation) {
        this.failConnect(error);
      }
    });
  }

  private handleInbound(data: string | ArrayBuffer, generation: number): void {
    const machine = this.machine;
    if (machine === null || generation !== this.generation) {
      return;
    }
    if (typeof data === 'string') {
      machine.handleText(data as string).catch((error: Error): void => {
        if (generation === this.generation) {
          this.handleTransportFailure(error);
        }
      });
      return;
    }
    machine.handleBinary(new Uint8Array(data as ArrayBuffer)).catch((error: Error): void => {
      if (generation === this.generation) {
        this.handleTransportFailure(error);
      }
    });
  }

  /** READY 后密封 RPC 请求再写入 socket；不能把明文请求直接发到线上。 */
  private async sendEncryptedRpcText(plaintext: string): Promise<boolean> {
    const machine = this.machine;
    if (machine === null) {
      return false;
    }
    let sealed: string | null;
    try {
      sealed = await machine.sealText(plaintext);
    } catch (error) {
      return false;
    }
    if (sealed === null) {
      return false;
    }
    return this.handleHandshakeSendText(sealed);
  }

  /** 握手与 RPC 共用的发送入口；send 为异步，返回可入队即视为 true。 */
  handleHandshakeSendText(text: string): boolean {
    const socket = this.socket;
    if (socket === null) {
      return false;
    }
    const generation: number = this.generation;
    socket.send(text).then((ok: boolean): void => {
      if (!ok && generation === this.generation) {
        this.handleSendFailure();
      }
    }).catch((error: BusinessError): void => {
      if (generation === this.generation) {
        this.handleSendFailure();
      }
    });
    return true;
  }

  handleHandshakeAuthenticated(): void {
    if (this.closing || this.state === TransportConnectionState.CLOSED ||
      this.state === TransportConnectionState.AUTH_FAILED) {
      return;
    }
    this.clearHandshakeTimer();
    if (this.framing === HandshakeFraming.V2) {
      this.policy.noteV2Authenticated();
    }
    this.state = TransportConnectionState.CONNECTED;
    const resolve = this.connectResolve;
    this.connectResolve = null;
    this.connectReject = null;
    if (resolve !== null) {
      resolve();
    }
  }

  handleHandshakeAuthRejected(reason: string): void {
    this.clearHandshakeTimer();
    this.state = TransportConnectionState.AUTH_FAILED;
    this.tracker.rejectAll(reason);
    this.failConnect(new AuthRejectedError(reason) as Error);
  }

  handleHandshakeProtocolError(error: Error): void {
    this.clearHandshakeTimer();
    this.state = TransportConnectionState.CLOSED;
    this.tracker.rejectAll(error.message);
    this.failConnect(error);
  }

  handleRpcText(plaintext: string): void {
    const parsed = parseRpcFrame(plaintext);
    if (parsed.kind === RpcFrameKind.RESPONSE && parsed.response !== undefined) {
      this.tracker.resolve(parsed.response);
    }
    // KEEPALIVE 与未知帧一律忽略。
  }

  private handleSocketClosed(result: webSocket.CloseResult, generation: number): void {
    if (generation !== this.generation) {
      return;
    }
    this.clearTimers();
    const machine = this.machine;
    this.socket = null;
    this.machine = null;
    if (this.state === TransportConnectionState.CONNECTED) {
      this.generation += 1;
      this.tracker.rejectAll('Connection closed');
      this.state = TransportConnectionState.CLOSED;
      return;
    }
    if (this.closing || this.state === TransportConnectionState.AUTH_FAILED ||
      this.state === TransportConnectionState.CLOSED) {
      return;
    }
    const preReady: boolean = machine !== null &&
      machine.getState() === HandshakeState.AWAITING_READY;
    if (this.framing === HandshakeFraming.V2 && preReady && result.code === 4001) {
      if (this.policy.helloRefusalIsAuthFailure()) {
        this.state = TransportConnectionState.AUTH_FAILED;
        this.failConnect(new AuthRejectedError('v2 hello refused by latched host') as Error);
      } else {
        this.policy.noteV2HelloRefused();
        this.failConnect(new HelloRefusedError('v2 hello refused') as Error);
      }
      return;
    }
    this.failConnect(new Error(`WebSocket closed: ${result.code}`));
  }

  private handleSendFailure(): void {
    if (this.state === TransportConnectionState.CONNECTED) {
      this.handleTransportFailure(new Error('WebSocket send failed'));
    } else {
      this.failConnect(new Error('WebSocket send failed'));
    }
  }

  private handleTransportFailure(error: Error): void {
    this.tracker.rejectAll(error.message);
    this.failConnect(error);
  }

  /** 统一失败出口：清定时器、作废旧代际、关闭 socket、置终态并拒绝 connect。 */
  private failConnect(error: Error): void {
    this.clearTimers();
    const reject = this.connectReject;
    this.connectResolve = null;
    this.connectReject = null;
    const socket = this.socket;
    this.socket = null;
    this.machine = null;
    this.generation += 1;
    if (this.state !== TransportConnectionState.AUTH_FAILED) {
      this.state = TransportConnectionState.CLOSED;
    }
    if (socket !== null) {
      socket.close().catch((): void => {});
    }
    if (reject !== null) {
      reject(error);
    }
  }

  private clearConnectTimer(): void {
    if (this.connectTimer !== 0) {
      clearTimeout(this.connectTimer);
      this.connectTimer = 0;
    }
  }

  private clearHandshakeTimer(): void {
    if (this.handshakeTimer !== 0) {
      clearTimeout(this.handshakeTimer);
      this.handshakeTimer = 0;
    }
  }

  private clearTimers(): void {
    this.clearConnectTimer();
    this.clearHandshakeTimer();
  }
}

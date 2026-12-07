/**
 * Relay RPC 客户端（M4-02B）：外层 relay-auth/hello/moved + 内层 E2EE v2 + JSON-RPC。
 * 与 DirectRpcClient 相同的请求/订阅语义；socket 与 crypto 注入，便于本地单测。
 */
import { RpcFrameKind, RpcResponse, parseRpcFrame } from '../transport/rpc-envelope';
import { RpcRequestTracker } from '../transport/rpc-request-tracker';
import { RpcClientContract } from '../transport/rpc-client-contract';
import { readStagedReplyResponse } from '../transport/rpc-staged-reply';
import {
  RelayHelloInfo,
  RelayLink,
  RelayLinkEvents,
  RelayLinkOptions,
  RelayMovedEvent,
  RelayOuterError
} from './relay-link';
import { RelayHandshakeCryptoFactory } from './relay-link';
import { RelaySocketFactory } from './relay-socket';

export enum RelayClientState {
  IDLE = 'idle',
  CONNECTING = 'connecting',
  CONNECTED = 'connected',
  FAILED = 'failed',
  CLOSED = 'closed'
}

export class RelayMovedError extends Error {
  cellUrl: string;
  assignmentEpoch: number;

  constructor(cellUrl: string, assignmentEpoch: number) {
    super('relay moved to another cell');
    this.name = 'RelayMovedError';
    this.cellUrl = cellUrl;
    this.assignmentEpoch = assignmentEpoch;
  }
}

export class RelayCredentialMismatchError extends Error {
  constructor(message: string) {
    super(message);
    this.name = 'RelayCredentialMismatchError';
  }
}

export class RelayRpcClientOptions {
  cellUrl: string = '';
  relayHostId: string = '';
  credential: string = '';
  expectedCredentialKind: string = 'invite';
  deviceToken: string = '';
  desktopPublicKeyB64: string = '';
  expectedCredentialVersion?: number;
  connectTimeoutMs: number = 12_000;
  requestTimeoutMs: number = 30_000;
}

class ClientLinkEvents implements RelayLinkEvents {
  private client: RelayRpcClient;

  constructor(client: RelayRpcClient) {
    this.client = client;
  }

  onHello(hello: RelayHelloInfo): void {
    this.client.handleHello(hello);
  }

  onAuthenticated(): void {
    this.client.handleAuthenticated();
  }

  onText(plaintext: string): void {
    this.client.handleRpcText(plaintext);
  }

  onBinary(plaintext: ArrayBuffer): void {
    this.client.handleInboundBinary(new Uint8Array(plaintext));
  }

  onMoved(moved: RelayMovedEvent): void {
    this.client.handleMoved(moved);
  }

  onClosed(error: RelayOuterError): void {
    this.client.handleClosed(error);
  }
}

export class RelayRpcClient implements RpcClientContract {
  private options: RelayRpcClientOptions;
  private link: RelayLink;
  private tracker: RpcRequestTracker;
  private state: RelayClientState = RelayClientState.IDLE;
  private hello: RelayHelloInfo | null = null;
  private closeError: RelayOuterError | null = null;
  private connectResolve: ((value: RelayHelloInfo) => void) | null = null;
  private connectReject: ((reason: Error) => void) | null = null;
  private connectTimer: number = 0;
  private binaryHandler: ((bytes: Uint8Array) => void) | null = null;

  constructor(
    options: RelayRpcClientOptions,
    socketFactory: RelaySocketFactory,
    cryptoFactory: RelayHandshakeCryptoFactory
  ) {
    this.options = options;
    const linkOptions = new RelayLinkOptionsFactory().create(options);
    this.link = new RelayLink(linkOptions, new ClientLinkEvents(this), socketFactory, cryptoFactory);
    this.tracker = new RpcRequestTracker(
      (text: string): Promise<boolean> => this.sendEncryptedRpcText(text),
      options.deviceToken,
      options.requestTimeoutMs
    );
  }

  getState(): RelayClientState {
    return this.state;
  }

  isConnected(): boolean {
    return this.state === RelayClientState.CONNECTED;
  }

  onBinaryFrame(callback: ((bytes: Uint8Array) => void) | null): void {
    this.binaryHandler = callback;
  }

  handleInboundBinary(bytes: Uint8Array): void {
    if (this.state !== RelayClientState.CONNECTED) {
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

  getHello(): RelayHelloInfo | null {
    return this.hello;
  }

  getCloseError(): RelayOuterError | null {
    return this.closeError;
  }

  connect(): Promise<RelayHelloInfo> {
    if (this.state === RelayClientState.CONNECTED && this.hello !== null) {
      return Promise.resolve(this.hello);
    }
    if (this.state === RelayClientState.CONNECTING) {
      return Promise.reject(new Error('relay connect already in progress'));
    }
    this.state = RelayClientState.CONNECTING;
    return new Promise<RelayHelloInfo>((resolve: (value: RelayHelloInfo) => void,
      reject: (reason?: Error) => void): void => {
      this.connectResolve = resolve;
      this.connectReject = reject;
      this.connectTimer = setTimeout((): void => {
        if (this.state === RelayClientState.CONNECTING) {
          this.failConnect(new Error('relay connect timeout'));
        }
      }, this.options.connectTimeoutMs);
      this.link.connect();
    });
  }

  async request(method: string, params?: Object, timeoutMs?: number): Promise<RpcResponse> {
    if (this.state !== RelayClientState.CONNECTED) {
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

  subscribe(
    method: string,
    params: Object | undefined,
    onEvent: (response: RpcResponse) => void,
    onError: (error: Error) => void,
    timeoutMs?: number
  ): string {
    if (this.state !== RelayClientState.CONNECTED) {
      throw new Error(`Not connected: ${method}`);
    }
    return this.tracker.startSubscription(method, params, onEvent, onError, timeoutMs);
  }

  unsubscribe(id: string): void {
    this.tracker.unsubscribe(id);
  }

  close(): void {
    if (this.state === RelayClientState.CLOSED) {
      return;
    }
    this.state = RelayClientState.CLOSED;
    this.clearConnectTimer();
    this.tracker.rejectAll('Client closed');
    this.connectResolve = null;
    this.connectReject = null;
    this.link.close();
  }

  // ---- link events ----

  handleHello(hello: RelayHelloInfo): void {
    if (this.state !== RelayClientState.CONNECTING) {
      return;
    }
    if (this.options.expectedCredentialVersion !== undefined) {
      if (hello.credentialKind !== 'resume' ||
        hello.acceptedCredentialVersion !== this.options.expectedCredentialVersion) {
        this.failConnect(new RelayCredentialMismatchError(
          `relay accepted credential v${hello.acceptedCredentialVersion} as ${hello.acceptedAs}`) as Error);
        return;
      }
    }
    this.hello = hello;
  }

  handleAuthenticated(): void {
    if (this.state !== RelayClientState.CONNECTING || this.hello === null) {
      return;
    }
    this.clearConnectTimer();
    this.state = RelayClientState.CONNECTED;
    const resolve = this.connectResolve;
    this.connectResolve = null;
    this.connectReject = null;
    if (resolve !== null) {
      resolve(this.hello);
    }
  }

  handleRpcText(plaintext: string): void {
    const parsed = parseRpcFrame(plaintext);
    if (parsed.kind === RpcFrameKind.RESPONSE && parsed.response !== undefined) {
      this.tracker.resolve(parsed.response);
    }
  }

  handleMoved(moved: RelayMovedEvent): void {
    if (this.state === RelayClientState.CONNECTING) {
      this.failConnect(new RelayMovedError(moved.cellUrl, moved.assignmentEpoch) as Error);
    }
  }

  handleClosed(error: RelayOuterError): void {
    this.closeError = error;
    this.tracker.rejectAll(error.message);
    if (this.state === RelayClientState.CONNECTING) {
      this.failConnect(error as Error);
      return;
    }
    if (this.state === RelayClientState.CONNECTED) {
      this.state = RelayClientState.FAILED;
    }
  }

  private async sendEncryptedRpcText(plaintext: string): Promise<boolean> {
    const sealed: string | null = await this.link.sealText(plaintext);
    if (sealed === null) {
      return false;
    }
    this.link.sendRawText(sealed);
    return true;
  }

  private failConnect(error: Error): void {
    this.clearConnectTimer();
    const reject = this.connectReject;
    this.connectResolve = null;
    this.connectReject = null;
    if (this.state !== RelayClientState.CLOSED) {
      this.state = RelayClientState.FAILED;
    }
    this.link.close();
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
}

/** 把 RelayRpcClientOptions 转成 RelayLinkOptions（避免循环导入）。 */
class RelayLinkOptionsFactory {
  create(options: RelayRpcClientOptions): RelayLinkOptions {
    const link = new RelayLinkOptions();
    link.cellUrl = options.cellUrl;
    link.relayHostId = options.relayHostId;
    link.credential = options.credential;
    link.expectedCredentialKind = options.expectedCredentialKind;
    link.deviceToken = options.deviceToken;
    link.desktopPublicKeyB64 = options.desktopPublicKeyB64;
    return link;
  }
}

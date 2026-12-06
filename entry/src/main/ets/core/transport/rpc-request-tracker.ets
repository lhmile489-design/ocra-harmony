/**
 * 在途 RPC 请求跟踪与超时。
 * Ported from: mobile/src/transport/rpc/rpc-client-request-tracker.ts @ 2026-12-01
 * 改动说明：AbortSignal/连接等待由调用方负责；超时按“投递未知”拒绝，不发送取消帧。
 */
import { RpcRequestFrame, RpcResponse, buildRpcRequestText } from './rpc-envelope';

export const DEFAULT_REQUEST_TIMEOUT_MS: number = 30_000;

export class RpcTimeoutError extends Error {
  /** 超时不代表宿主未执行；调用方不得安全重放。 */
  deliveryUnknown: boolean = true;
  method: string;

  constructor(method: string) {
    super(`Request timed out: ${method}`);
    this.name = 'RpcTimeoutError';
    this.method = method;
  }
}

export class DeliveryUnknownError extends Error {
  deliveryUnknown: boolean = true;

  constructor(message: string) {
    super(message);
    this.name = 'DeliveryUnknownError';
  }
}

class PendingRequest {
  resolve: (response: RpcResponse) => void;
  reject: (error: Error) => void;
  timer: number;
  subscription: boolean;
  onEvent: ((response: RpcResponse) => void) | null;
  onError: ((error: Error) => void) | null;

  constructor(
    resolve: (response: RpcResponse) => void,
    reject: (error: Error) => void,
    timer: number,
    subscription: boolean = false,
    onEvent: ((response: RpcResponse) => void) | null = null,
    onError: ((error: Error) => void) | null = null
  ) {
    this.resolve = resolve;
    this.reject = reject;
    this.timer = timer;
    this.subscription = subscription;
    this.onEvent = onEvent;
    this.onError = onError;
  }
}

export class RpcRequestTracker {
  private pending: Map<string, PendingRequest> = new Map<string, PendingRequest>();
  private nextCounter: number = 0;
  private sendText: (text: string) => Promise<boolean>;
  private deviceToken: string;
  private defaultTimeoutMs: number;

  constructor(
    sendText: (text: string) => Promise<boolean>,
    deviceToken: string,
    defaultTimeoutMs: number = DEFAULT_REQUEST_TIMEOUT_MS
  ) {
    this.sendText = sendText;
    this.deviceToken = deviceToken;
    this.defaultTimeoutMs = defaultTimeoutMs;
  }

  request(method: string, params?: Object, timeoutMs?: number): Promise<RpcResponse> {
    const effectiveTimeout: number = timeoutMs === undefined ? this.defaultTimeoutMs : timeoutMs;
    return new Promise<RpcResponse>((resolve: (value: RpcResponse) => void,
      reject: (reason?: Error) => void): void => {
      this.nextCounter += 1;
      const frame = new RpcRequestFrame();
      frame.id = `rpc-${this.nextCounter}-${Date.now()}`;
      frame.deviceToken = this.deviceToken;
      frame.method = method;
      if (params !== undefined) {
        frame.params = params;
      }
      let text: string;
      try {
        text = buildRpcRequestText(frame);
      } catch (error) {
        reject(error as Error);
        return;
      }
      const timer: number = setTimeout((): void => {
        this.pending.delete(frame.id);
        reject(new RpcTimeoutError(method) as Error);
      }, effectiveTimeout);
      const pendingResolve = (response: RpcResponse): void => {
        resolve(response);
      };
      const pendingReject = (error: Error): void => {
        reject(error);
      };
      this.pending.set(frame.id, new PendingRequest(pendingResolve, pendingReject, timer));
      this.sendText(text).then((sent: boolean): void => {
        if (!sent) {
          this.failPending(frame.id, new Error('Connection interrupted'));
        }
      }).catch((error: Error): void => {
        this.failPending(frame.id, error);
      });
    });
  }

  /** 建立订阅：首帧前超时；之后持续把同 id 的流式帧交给 onEvent，直到 unsubscribe/close。 */
  startSubscription(
    method: string,
    params: Object | undefined,
    onEvent: (response: RpcResponse) => void,
    onError: (error: Error) => void,
    timeoutMs?: number
  ): string {
    const effectiveTimeout: number = timeoutMs === undefined ? this.defaultTimeoutMs : timeoutMs;
    this.nextCounter += 1;
    const id: string = `rpc-sub-${this.nextCounter}-${Date.now()}`;
    const frame = new RpcRequestFrame();
    frame.id = id;
    frame.deviceToken = this.deviceToken;
    frame.method = method;
    if (params !== undefined) {
      frame.params = params;
    }
    const text: string = buildRpcRequestText(frame);
    const timer: number = setTimeout((): void => {
      const current: PendingRequest | undefined = this.pending.get(id);
      if (current === undefined) {
        return;
      }
      this.pending.delete(id);
      if (current.onError !== null) {
        current.onError(new RpcTimeoutError(method) as Error);
      }
    }, effectiveTimeout);
    const pending = new PendingRequest(
      (response: RpcResponse): void => {},
      (error: Error): void => {},
      timer,
      true,
      onEvent,
      onError
    );
    this.pending.set(id, pending);
    this.sendText(text).then((sent: boolean): void => {
      if (!sent) {
        this.failSubscription(id, new Error('Connection interrupted'));
      }
    }).catch((error: Error): void => {
      this.failSubscription(id, error);
    });
    return id;
  }

  unsubscribe(id: string): void {
    const request: PendingRequest | undefined = this.pending.get(id);
    if (request === undefined) {
      return;
    }
    this.pending.delete(id);
    clearTimeout(request.timer);
  }

  /** 按 id 结算；订阅帧交给 onEvent 并保留，普通请求首帧即结算。 */
  resolve(response: RpcResponse): boolean {
    const request: PendingRequest | undefined = this.pending.get(response.id);
    if (request === undefined) {
      return false;
    }
    if (request.subscription) {
      clearTimeout(request.timer);
      request.timer = 0;
      if (request.onEvent !== null) {
        request.onEvent(response);
      }
      return true;
    }
    this.pending.delete(response.id);
    clearTimeout(request.timer);
    request.resolve(response);
    return true;
  }

  rejectAll(reason: string, deliveryUnknown: boolean = true): void {
    const ids: string[] = [];
    this.pending.forEach((request: PendingRequest, id: string): void => {
      ids.push(id);
    });
    for (let i = 0; i < ids.length; i++) {
      const request: PendingRequest | undefined = this.pending.get(ids[i]);
      if (request === undefined) {
        continue;
      }
      this.pending.delete(ids[i]);
      clearTimeout(request.timer);
      if (request.subscription) {
        if (request.onError !== null) {
          request.onError((deliveryUnknown
            ? new DeliveryUnknownError(reason)
            : new Error(reason)) as Error);
        }
      } else if (deliveryUnknown) {
        request.reject(new DeliveryUnknownError(reason) as Error);
      } else {
        request.reject(new Error(reason));
      }
    }
  }

  pendingCount(): number {
    return this.pending.size;
  }

  private failPending(id: string, error: Error): void {
    const request: PendingRequest | undefined = this.pending.get(id);
    if (request === undefined) {
      return;
    }
    this.pending.delete(id);
    clearTimeout(request.timer);
    request.reject(error);
  }

  private failSubscription(id: string, error: Error): void {
    const request: PendingRequest | undefined = this.pending.get(id);
    if (request === undefined) {
      return;
    }
    this.pending.delete(id);
    clearTimeout(request.timer);
    if (request.onError !== null) {
      request.onError(error);
    }
  }
}

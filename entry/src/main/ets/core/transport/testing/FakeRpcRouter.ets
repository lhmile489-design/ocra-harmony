/**
 * 可编程 Fake RPC 路由（M7-02 测试底座）。
 * 实现 RpcClientContract；支持按方法/领域注册确定性 handler、reply_staged 分片、
 * 入站二进制帧推送、订阅事件、断线/超时/切换异常注入。
 * 仅用于本地单测与 Debug 自检，不连接网络。
 */
import { RpcClientContract } from '../rpc-client-contract';
import { RpcErrorInfo, RpcResponse } from '../rpc-envelope';
import {
  RPC_READ_STAGED_REPLY_METHOD,
  RPC_STAGED_REPLY_CODE,
  RPC_STAGED_REPLY_PART_CHARS
} from '../rpc-staged-reply';

export type FakeRpcHandler =
  (method: string, params: Object | undefined) => Promise<RpcResponse>;

class FakeSubscription {
  id: string = '';
  method: string = '';
  onEvent: (response: RpcResponse) => void = (response: RpcResponse): void => {};
  onError: (error: Error) => void = (error: Error): void => {};
}

function asRecord(value: Object | undefined): Record<string, Object> | null {
  if (value === undefined || value === null || typeof value !== 'object' || Array.isArray(value)) {
    return null;
  }
  return value as Record<string, Object>;
}

function okResult(result: Object): RpcResponse {
  const response = new RpcResponse();
  response.ok = true;
  response.result = result;
  return response;
}

function errorResponse(code: string, message: string): RpcResponse {
  const response = new RpcResponse();
  response.ok = false;
  const error = new RpcErrorInfo();
  error.code = code;
  error.message = message;
  response.error = error;
  return response;
}

export class FakeRpcRouter implements RpcClientContract {
  private exact: Map<string, FakeRpcHandler> = new Map<string, FakeRpcHandler>();
  private domains: Map<string, FakeRpcHandler> = new Map<string, FakeRpcHandler>();
  private subscriptions: Map<string, FakeSubscription> = new Map<string, FakeSubscription>();
  private staged: Map<string, string> = new Map<string, string>();
  private binaryHandler: ((bytes: Uint8Array) => void) | null = null;
  private connected: boolean = true;
  private failure: Error | null = null;
  private nextSubscription: number = 0;

  register(method: string, handler: FakeRpcHandler): void {
    this.exact.set(method, handler);
  }

  registerDomain(domain: string, handler: FakeRpcHandler): void {
    this.domains.set(domain, handler);
  }

  stageReply(replyId: string, text: string): void {
    this.staged.set(replyId, text);
  }

  setConnected(connected: boolean): void {
    this.connected = connected;
  }

  setFailure(error: Error | null): void {
    this.failure = error;
  }

  pushBinary(bytes: Uint8Array): void {
    const handler = this.binaryHandler;
    if (handler !== null) {
      handler(bytes);
    }
  }

  emit(method: string, response: RpcResponse): void {
    this.subscriptions.forEach((subscription: FakeSubscription): void => {
      if (subscription.method === method) {
        subscription.onEvent(response);
      }
    });
  }

  async request(method: string, params?: Object, timeoutMs?: number): Promise<RpcResponse> {
    if (!this.connected) {
      throw new Error('fake router disconnected');
    }
    if (this.failure !== null) {
      throw this.failure;
    }
    if (method === RPC_READ_STAGED_REPLY_METHOD) {
      const custom = this.exact.get(method);
      if (custom !== undefined) {
        return custom(method, params);
      }
      return this.readStagedPart(params);
    }
    const exact = this.exact.get(method);
    if (exact !== undefined) {
      return exact(method, params);
    }
    const dot: number = method.indexOf('.');
    const domain: string = dot > 0 ? method.substring(0, dot) : method;
    const domainHandler = this.domains.get(domain);
    if (domainHandler !== undefined) {
      return domainHandler(method, params);
    }
    return errorResponse('method_not_found', method);
  }

  subscribe(
    method: string,
    params: Object | undefined,
    onEvent: (response: RpcResponse) => void,
    onError: (error: Error) => void,
    timeoutMs?: number
  ): string {
    if (!this.connected) {
      throw new Error('fake router disconnected');
    }
    this.nextSubscription += 1;
    const id: string = `fake-sub-${this.nextSubscription}`;
    const subscription = new FakeSubscription();
    subscription.id = id;
    subscription.method = method;
    subscription.onEvent = onEvent;
    subscription.onError = onError;
    this.subscriptions.set(id, subscription);
    return id;
  }

  unsubscribe(id: string): void {
    this.subscriptions.delete(id);
  }

  onBinaryFrame(callback: ((bytes: Uint8Array) => void) | null): void {
    this.binaryHandler = callback;
  }

  close(): void {
    this.connected = false;
    this.binaryHandler = null;
    this.subscriptions.clear();
  }

  isConnected(): boolean {
    return this.connected;
  }

  private readStagedPart(params?: Object): RpcResponse {
    const record: Record<string, Object> | null = asRecord(params);
    if (record === null) {
      return errorResponse('bad_request', 'missing staged reply params');
    }
    const replyIdValue: Object = record['replyId'];
    const offsetValue: Object = record['offset'];
    if (typeof replyIdValue !== 'string' || typeof offsetValue !== 'number') {
      return errorResponse('bad_request', 'invalid staged reply params');
    }
    const text: string | undefined = this.staged.get(replyIdValue as string);
    if (text === undefined) {
      return errorResponse('not_found', 'staged reply not found');
    }
    const offset: number = offsetValue as number;
    if (offset < 0 || offset > text.length) {
      return errorResponse('bad_request', 'offset out of range');
    }
    const end: number = Math.min(text.length, offset + RPC_STAGED_REPLY_PART_CHARS);
    const result: Record<string, Object> = {};
    result['text'] = text.substring(offset, end);
    return okResult(result);
  }
}

/** 构造 reply_staged 首帧（供 FakeRpcRouter handler 使用）。 */
export function stagedReplyResponse(id: string, replyId: string, length: number): RpcResponse {
  const response = new RpcResponse();
  response.id = id;
  response.ok = false;
  const error = new RpcErrorInfo();
  error.code = RPC_STAGED_REPLY_CODE;
  error.message = 'reply staged';
  const data: Record<string, Object> = {};
  data['replyId'] = replyId;
  data['length'] = length;
  error.data = data;
  response.error = error;
  return response;
}

/**
 * 逻辑 RPC 客户端（M4-03A）。
 * 在直连/Relay 物理会话之间迁移：先在新物理会话重建订阅，再原子切换，最后关闭旧会话；
 * 在途请求以“投递未知”失败，不重放；终端输入不缓存/不自动重试（由上层保留草稿）。
 */
import { RpcClientContract } from './rpc-client-contract';
import { RpcResponse } from './rpc-envelope';

export enum LogicalPath {
  NONE = 'none',
  DIRECT = 'direct',
  RELAY = 'relay'
}

export class LogicalClientCutoverError extends Error {
  deliveryUnknown: boolean = true;

  constructor(method: string) {
    super(`Logical client cut over during ${method}`);
    this.name = 'LogicalClientCutoverError';
  }
}

export class LogicalClientDisconnectedError extends Error {
  deliveryUnknown: boolean = true;

  constructor(reason: string) {
    super(`Logical client disconnected: ${reason}`);
    this.name = 'LogicalClientDisconnectedError';
  }
}

export class LogicalClientClosedError extends Error {
  deliveryUnknown: boolean = true;

  constructor() {
    super('Logical client closed');
    this.name = 'LogicalClientClosedError';
  }
}

class LogicalSubscription {
  id: string = '';
  method: string = '';
  params: Object | undefined = undefined;
  onEvent: (response: RpcResponse) => void = (response: RpcResponse): void => {};
  onError: (error: Error) => void = (error: Error): void => {};
  timeoutMs?: number;
  physicalId: string = '';
}

class PendingLogicalRequest {
  reject: (reason: Error) => void;

  constructor(reject: (reason: Error) => void) {
    this.reject = reject;
  }
}

export class LogicalRpcClient implements RpcClientContract {
  private current: RpcClientContract | null = null;
  private path: LogicalPath = LogicalPath.NONE;
  private generation: number = 0;
  private subscriptions: Map<string, LogicalSubscription> = new Map<string, LogicalSubscription>();
  private pending: Map<number, PendingLogicalRequest> = new Map<number, PendingLogicalRequest>();
  private nextSubscription: number = 0;
  private nextRequest: number = 0;
  private migrating: boolean = false;
  private closed: boolean = false;
  private lastError: string = '';
  private binaryHandler: ((bytes: Uint8Array) => void) | null = null;

  constructor(initial: RpcClientContract | null = null, path: LogicalPath = LogicalPath.NONE) {
    this.current = initial;
    this.path = initial === null ? LogicalPath.NONE : path;
  }

  getPath(): LogicalPath {
    return this.path;
  }

  getGeneration(): number {
    return this.generation;
  }

  getLastError(): string {
    return this.lastError;
  }

  isConnected(): boolean {
    const client: RpcClientContract | null = this.current;
    return !this.closed && !this.migrating && client !== null && client.isConnected();
  }

  onBinaryFrame(callback: ((bytes: Uint8Array) => void) | null): void {
    this.binaryHandler = callback;
    this.attachBinary(this.current);
  }

  private attachBinary(client: RpcClientContract | null): void {
    if (client === null) {
      return;
    }
    const handler = this.binaryHandler;
    if (handler === null) {
      client.onBinaryFrame(null);
      return;
    }
    const generation: number = this.generation;
    client.onBinaryFrame((bytes: Uint8Array): void => {
      if (!this.closed && this.current === client && this.generation === generation) {
        handler(bytes);
      }
    });
  }

  request(method: string, params?: Object, timeoutMs?: number): Promise<RpcResponse> {
    return new Promise<RpcResponse>((resolve: (value: RpcResponse) => void,
      reject: (reason?: Error) => void): void => {
      if (this.closed) {
        reject(new LogicalClientClosedError() as Error);
        return;
      }
      if (this.migrating) {
        reject(new LogicalClientCutoverError(method) as Error);
        return;
      }
      const client: RpcClientContract | null = this.current;
      if (client === null || !client.isConnected()) {
        reject(new Error(`Not connected: ${method}`));
        return;
      }
      this.nextRequest += 1;
      const requestId: number = this.nextRequest;
      this.pending.set(requestId, new PendingLogicalRequest(
        (reason: Error): void => reject(reason)));
      client.request(method, params, timeoutMs).then(
        (response: RpcResponse): void => {
          this.pending.delete(requestId);
          resolve(response);
        },
        (error: Error): void => {
          this.pending.delete(requestId);
          reject(error);
        }
      );
    });
  }

  subscribe(
    method: string,
    params: Object | undefined,
    onEvent: (response: RpcResponse) => void,
    onError: (error: Error) => void,
    timeoutMs?: number
  ): string {
    if (this.closed) {
      throw new LogicalClientClosedError();
    }
    if (this.migrating) {
      throw new LogicalClientCutoverError(method);
    }
    this.nextSubscription += 1;
    const id: string = `logical-sub-${this.nextSubscription}`;
    const subscription = new LogicalSubscription();
    subscription.id = id;
    subscription.method = method;
    subscription.params = params;
    subscription.onEvent = onEvent;
    subscription.onError = onError;
    subscription.timeoutMs = timeoutMs;
    this.subscriptions.set(id, subscription);
    const client: RpcClientContract | null = this.current;
    if (client !== null && client.isConnected()) {
      const generation: number = this.generation;
      const guardedEvent = (response: RpcResponse): void => {
        if (!this.closed && this.current === client && this.generation === generation) {
          subscription.onEvent(response);
        }
      };
      const guardedError = (error: Error): void => {
        if (!this.closed && this.current === client && this.generation === generation) {
          subscription.onError(error);
        }
      };
      try {
        subscription.physicalId = client.subscribe(method, params, guardedEvent, guardedError, timeoutMs);
      } catch (error) {
        this.subscriptions.delete(id);
        throw error as Error;
      }
    }
    return id;
  }

  unsubscribe(id: string): void {
    const subscription: LogicalSubscription | undefined = this.subscriptions.get(id);
    if (subscription === undefined) {
      return;
    }
    this.subscriptions.delete(id);
    const client: RpcClientContract | null = this.current;
    if (client !== null && subscription.physicalId.length > 0) {
      try {
        client.unsubscribe(subscription.physicalId);
      } catch (error) {
        // 旧订阅取消失败不影响逻辑取消；代际守卫阻止旧 socket 继续投递。
      }
    }
  }

  /**
   * 新物理会话必须已完成鉴权。迁移顺序：重建订阅 → 原子切换 → 拒绝在途请求 → 关闭旧会话。
   * 任一订阅重建失败时保留旧会话。
   */
  async migrateTo(next: RpcClientContract, path: LogicalPath): Promise<void> {
    if (this.closed) {
      next.close();
      throw new LogicalClientClosedError();
    }
    if (!next.isConnected()) {
      next.close();
      throw new Error('physical client is not connected');
    }
    if (this.migrating) {
      next.close();
      throw new LogicalClientCutoverError('migrate');
    }
    this.migrating = true;
    const previousGeneration: number = this.generation;
    const nextGeneration: number = previousGeneration + 1;
    this.generation = nextGeneration;
    const createdPhysicalIds: string[] = [];
    const assignments: Map<string, string> = new Map<string, string>();
    let failed: Error | null = null;
    this.subscriptions.forEach((subscription: LogicalSubscription): void => {
      if (failed !== null) {
        return;
      }
      const guardedEvent = (response: RpcResponse): void => {
        if (!this.closed && this.current === next && this.generation === nextGeneration) {
          subscription.onEvent(response);
        }
      };
      const guardedError = (error: Error): void => {
        if (!this.closed && this.current === next && this.generation === nextGeneration) {
          subscription.onError(error);
        }
      };
      try {
        const physicalId: string = next.subscribe(
          subscription.method, subscription.params,
          guardedEvent, guardedError, subscription.timeoutMs);
        assignments.set(subscription.id, physicalId);
        createdPhysicalIds.push(physicalId);
      } catch (error) {
        failed = error as Error;
      }
    });
    if (failed !== null) {
      for (let i = 0; i < createdPhysicalIds.length; i++) {
        try {
          next.unsubscribe(createdPhysicalIds[i]);
        } catch (error) {
          // 尽力清理新会话上的半成品订阅。
        }
      }
      next.close();
      this.generation = previousGeneration;
      this.migrating = false;
      throw failed as Error;
    }

    const previous: RpcClientContract | null = this.current;
    this.current = next;
    this.path = path;
    this.lastError = '';
    this.attachBinary(next);
    this.subscriptions.forEach((subscription: LogicalSubscription): void => {
      const physicalId: string | undefined = assignments.get(subscription.id);
      subscription.physicalId = physicalId === undefined ? '' : physicalId;
    });
    this.migrating = false;
    this.rejectPending(new LogicalClientCutoverError('migrate') as Error);
    if (previous !== null && previous !== next) {
      previous.onBinaryFrame(null);
      previous.close();
    }
  }

  /** 物理会话断开：保留订阅注册，等待下一次 migrateTo 重建。 */
  detach(reason: string): void {
    this.lastError = reason;
    const client: RpcClientContract | null = this.current;
    this.current = null;
    this.path = LogicalPath.NONE;
    this.rejectPending(new LogicalClientDisconnectedError(reason) as Error);
    if (client !== null) {
      client.onBinaryFrame(null);
      client.close();
    }
  }

  close(): void {
    if (this.closed) {
      return;
    }
    this.closed = true;
    this.rejectPending(new LogicalClientClosedError() as Error);
    this.subscriptions.clear();
    const client: RpcClientContract | null = this.current;
    this.current = null;
    this.path = LogicalPath.NONE;
    if (client !== null) {
      client.onBinaryFrame(null);
      client.close();
    }
  }

  private rejectPending(error: Error): void {
    const pending: Map<number, PendingLogicalRequest> = this.pending;
    this.pending = new Map<number, PendingLogicalRequest>();
    pending.forEach((request: PendingLogicalRequest): void => {
      request.reject(error);
    });
  }
}

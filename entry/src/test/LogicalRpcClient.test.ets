import { describe, it, expect } from '@ohos/hypium';
import {
  LogicalClientCutoverError,
  LogicalPath,
  LogicalRpcClient
} from '../main/ets/core/transport/logical-rpc-client';
import { RpcClientContract } from '../main/ets/core/transport/rpc-client-contract';
import { RpcResponse } from '../main/ets/core/transport/rpc-envelope';

// M4-03A：逻辑连接层的订阅重建、原子切换与在途请求不重放。

class PendingRequest {
  resolve: (value: RpcResponse) => void;
  reject: (reason: Error) => void;

  constructor(resolve: (value: RpcResponse) => void, reject: (reason: Error) => void) {
    this.resolve = resolve;
    this.reject = reject;
  }
}

class FakePhysical implements RpcClientContract {
  name: string = '';
  connected: boolean = true;
  failSubscribe: boolean = false;
  requests: string[] = [];
  subscriptions: string[] = [];
  unsubscriptions: string[] = [];
  closed: boolean = false;
  pending: PendingRequest[] = [];
  nextSub: number = 0;
  binaryHandler: ((bytes: Uint8Array) => void) | null = null;

  constructor(name: string) {
    this.name = name;
  }

  request(method: string, params?: Object, timeoutMs?: number): Promise<RpcResponse> {
    this.requests.push(method);
    return new Promise<RpcResponse>((resolve: (value: RpcResponse) => void,
      reject: (reason?: Error) => void): void => {
      this.pending.push(new PendingRequest(resolve, (reason: Error): void => reject(reason)));
    });
  }

  subscribe(
    method: string,
    params: Object | undefined,
    onEvent: (response: RpcResponse) => void,
    onError: (error: Error) => void,
    timeoutMs?: number
  ): string {
    if (this.failSubscribe) {
      throw new Error('subscribe failed');
    }
    this.nextSub += 1;
    const id = `${this.name}-sub-${this.nextSub}`;
    this.subscriptions.push(method);
    return id;
  }

  unsubscribe(id: string): void {
    this.unsubscriptions.push(id);
  }

  close(): void {
    this.closed = true;
    this.connected = false;
    const pending = this.pending;
    this.pending = [];
    for (let i = 0; i < pending.length; i++) {
      pending[i].reject(new Error('physical closed'));
    }
  }

  isConnected(): boolean {
    return this.connected && !this.closed;
  }

  onBinaryFrame(callback: ((bytes: Uint8Array) => void) | null): void {
    this.binaryHandler = callback;
  }

  pushBinary(bytes: Uint8Array): void {
    const handler = this.binaryHandler;
    if (handler !== null) {
      handler(bytes);
    }
  }

  resolveNext(result: RpcResponse): void {
    const request = this.pending.shift();
    if (request !== undefined) {
      request.resolve(result);
    }
  }
}

function okResponse(): RpcResponse {
  const response = new RpcResponse();
  response.ok = true;
  return response;
}

function noopEvent(response: RpcResponse): void {
}

function noopError(error: Error): void {
}

export default function logicalRpcClientTest() {
  describe('logicalRpcClient', () => {
    it('request-and-subscribe-through-current', 0, async () => {
      const physical = new FakePhysical('a');
      const logical = new LogicalRpcClient(physical, LogicalPath.DIRECT);
      expect(logical.isConnected()).assertTrue();

      const request = logical.request('status.get');
      physical.resolveNext(okResponse());
      const response = await request;
      expect(response.ok).assertTrue();

      const id = logical.subscribe('terminal.subscribe', undefined, noopEvent, noopError);
      expect(physical.subscriptions.length).assertEqual(1);
      logical.unsubscribe(id);
      expect(physical.unsubscriptions.length).assertEqual(1);
    });

    it('migration-rebuilds-subscriptions-and-rejects-inflight', 0, async () => {
      const direct = new FakePhysical('direct');
      const relay = new FakePhysical('relay');
      const logical = new LogicalRpcClient(direct, LogicalPath.DIRECT);
      logical.subscribe('terminal.subscribe', undefined, noopEvent, noopError);
      const inFlight = logical.request('terminal.send');

      let cutover: boolean = false;
      try {
        await logical.migrateTo(relay, LogicalPath.RELAY);
        await inFlight;
      } catch (error) {
        cutover = error instanceof LogicalClientCutoverError;
      }
      expect(cutover).assertTrue();
      expect(logical.getPath()).assertEqual(LogicalPath.RELAY);
      expect(logical.isConnected()).assertTrue();
      expect(direct.closed).assertTrue();
      expect(relay.subscriptions.length).assertEqual(1);

      logical.unsubscribe('logical-sub-1');
      expect(relay.unsubscriptions[0].indexOf('relay-sub-') === 0).assertTrue();
    });

    it('migration-failure-keeps-old-path', 0, async () => {
      const direct = new FakePhysical('direct');
      const relay = new FakePhysical('relay');
      relay.failSubscribe = true;
      const logical = new LogicalRpcClient(direct, LogicalPath.DIRECT);
      logical.subscribe('terminal.subscribe', undefined, noopEvent, noopError);

      let failed: boolean = false;
      try {
        await logical.migrateTo(relay, LogicalPath.RELAY);
      } catch (error) {
        failed = true;
      }
      expect(failed).assertTrue();
      expect(logical.getPath()).assertEqual(LogicalPath.DIRECT);
      expect(logical.isConnected()).assertTrue();
      expect(direct.closed).assertFalse();
      expect(relay.closed).assertTrue();
    });

    it('detach-keeps-registry-for-next-migration', 0, async () => {
      const direct = new FakePhysical('direct');
      const relay = new FakePhysical('relay');
      const logical = new LogicalRpcClient(direct, LogicalPath.DIRECT);
      logical.subscribe('terminal.subscribe', undefined, noopEvent, noopError);
      logical.detach('network lost');
      expect(logical.isConnected()).assertFalse();
      expect(logical.getPath()).assertEqual(LogicalPath.NONE);

      await logical.migrateTo(relay, LogicalPath.RELAY);
      expect(relay.subscriptions.length).assertEqual(1);
      expect(logical.getPath()).assertEqual(LogicalPath.RELAY);
    });

    it('close-rejects-pending-and-subscriptions', 0, async () => {
      const physical = new FakePhysical('direct');
      const logical = new LogicalRpcClient(physical, LogicalPath.DIRECT);
      const inFlight = logical.request('status.get');
      logical.close();
      let closed: boolean = false;
      try {
        await inFlight;
      } catch (error) {
        closed = true;
      }
      expect(closed).assertTrue();
      expect(logical.isConnected()).assertFalse();
      expect(physical.closed).assertTrue();
    });

    it('binary-frame-guarded-across-migration', 0, async () => {
      const direct = new FakePhysical('direct');
      const relay = new FakePhysical('relay');
      const logical = new LogicalRpcClient(direct, LogicalPath.DIRECT);
      let count: number = 0;
      let last: number = 0;
      logical.onBinaryFrame((bytes: Uint8Array): void => {
        count += 1;
        last = bytes.length > 0 ? bytes[0] : -1;
      });
      direct.pushBinary(new Uint8Array([1]));
      expect(count).assertEqual(1);
      expect(last).assertEqual(1);

      await logical.migrateTo(relay, LogicalPath.RELAY);
      direct.pushBinary(new Uint8Array([2]));
      expect(count).assertEqual(1);
      relay.pushBinary(new Uint8Array([3]));
      expect(count).assertEqual(2);
      expect(last).assertEqual(3);
      logical.close();
      relay.pushBinary(new Uint8Array([4]));
      expect(count).assertEqual(2);
    });
  });
}

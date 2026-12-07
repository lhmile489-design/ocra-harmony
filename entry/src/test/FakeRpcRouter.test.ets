import { describe, it, expect } from '@ohos/hypium';
import { RpcResponse } from '../main/ets/core/transport/rpc-envelope';
import { FakeRpcRouter, stagedReplyResponse } from '../main/ets/core/transport/testing/FakeRpcRouter';

function okResponse(): RpcResponse {
  const response = new RpcResponse();
  response.ok = true;
  return response;
}

export default function fakeRpcRouterTest() {
  describe('fakeRpcRouter', () => {
    it('exact-domain-and-missing', 0, async () => {
      const router = new FakeRpcRouter();
      router.register('status.get', async (method: string, params?: Object): Promise<RpcResponse> =>
        okResponse());
      router.registerDomain('git', async (method: string, params?: Object): Promise<RpcResponse> =>
        okResponse());
      expect((await router.request('status.get')).ok).assertTrue();
      expect((await router.request('git.status')).ok).assertTrue();
      const missing = await router.request('unknown.method');
      expect(missing.ok).assertFalse();
      expect(missing.error?.code).assertEqual('method_not_found');
    });

    it('staged-reply-parts', 0, async () => {
      const router = new FakeRpcRouter();
      const text = '{"id":"rpc-1","ok":true,"result":{"value":"ok"}}';
      router.stageReply('reply-1', text);
      router.register('agentSession.history',
        async (method: string, params?: Object): Promise<RpcResponse> =>
          stagedReplyResponse('rpc-1', 'reply-1', text.length));
      const first = await router.request('agentSession.history');
      expect(first.error?.code).assertEqual('reply_staged');
      const params: Record<string, Object> = {};
      params['replyId'] = 'reply-1';
      params['offset'] = 0;
      const part = await router.request('rpc.readStagedReply', params);
      expect(part.ok).assertTrue();
      const result = part.result as Record<string, Object>;
      expect(result['text']).assertEqual(text);
    });

    it('binary-and-subscription-events', 0, () => {
      const router = new FakeRpcRouter();
      let binaryCount = 0;
      router.onBinaryFrame((bytes: Uint8Array): void => {
        binaryCount += 1;
      });
      router.pushBinary(new Uint8Array([1, 2]));
      expect(binaryCount).assertEqual(1);

      let events = 0;
      const id = router.subscribe('terminal.subscribe', undefined,
        (response: RpcResponse): void => {
          events += 1;
        }, (error: Error): void => {
        });
      router.emit('terminal.subscribe', okResponse());
      expect(events).assertEqual(1);
      router.unsubscribe(id);
      router.emit('terminal.subscribe', okResponse());
      expect(events).assertEqual(1);
    });

    it('failure-and-close', 0, async () => {
      const router = new FakeRpcRouter();
      router.setFailure(new Error('cutover'));
      let failed = false;
      try {
        await router.request('status.get');
      } catch (error) {
        failed = true;
      }
      expect(failed).assertTrue();
      router.setFailure(null);
      router.close();
      expect(router.isConnected()).assertFalse();
    });
  });
}

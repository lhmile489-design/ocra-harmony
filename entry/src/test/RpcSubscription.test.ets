import { describe, it, expect } from '@ohos/hypium';
import { RpcRequestTracker } from '../main/ets/core/transport/rpc-request-tracker';
import { RpcResponse } from '../main/ets/core/transport/rpc-envelope';

function streamingResponse(id: string, chunk: string): RpcResponse {
  const response = new RpcResponse();
  response.id = id;
  response.ok = true;
  response.streaming = true;
  const result: Record<string, Object> = { 'type': 'data', 'chunk': chunk };
  response.result = result;
  return response;
}

export default function rpcSubscriptionTest() {
  describe('rpcSubscription', () => {
    it('delivers-streaming-frames-until-unsubscribe', 0, () => {
      const sent: string[] = [];
      const tracker = new RpcRequestTracker(
        async (text: string): Promise<boolean> => {
          sent.push(text);
          return true;
        },
        'test-token',
        500
      );
      const events: string[] = [];
      const errors: string[] = [];
      const params: Record<string, Object> = { 'terminal': 'term-1' };
      const id: string = tracker.startSubscription(
        'terminal.subscribe',
        params,
        (response: RpcResponse): void => {
          const record = response.result as Record<string, Object>;
          events.push(record['chunk'] as string);
        },
        (error: Error): void => {
          errors.push(error.message);
        },
        100
      );
      const frame = JSON.parse(sent[0]) as Record<string, Object>;
      expect(frame['id']).assertEqual(id);
      expect(tracker.resolve(streamingResponse(id, 'a'))).assertEqual(true);
      expect(tracker.resolve(streamingResponse(id, 'b'))).assertEqual(true);
      expect(events.length).assertEqual(2);
      expect(events[0]).assertEqual('a');
      expect(tracker.pendingCount()).assertEqual(1);
      tracker.unsubscribe(id);
      expect(tracker.resolve(streamingResponse(id, 'c'))).assertEqual(false);
      expect(events.length).assertEqual(2);
      expect(errors.length).assertEqual(0);
    });
  });
}

import { describe, it, expect } from '@ohos/hypium';
import { RpcErrorInfo, RpcResponse } from '../main/ets/core/transport/rpc-envelope';
import {
  RPC_STAGED_REPLY_MAX_CHARS,
  readStagedReplyResponse
} from '../main/ets/core/transport/rpc-staged-reply';
import {
  announceClientCapabilities,
  CLIENT_CAPABILITY_UPDATE_METHOD,
  M7_CLIENT_CAPABILITIES
} from '../main/ets/core/transport/client-capabilities';
import { RpcClientContract } from '../main/ets/core/transport/rpc-client-contract';
import { DraftStore, DRAFT_MAX_CHARS } from '../main/ets/core/store/DraftStore';
import {
  isSensitiveCacheValue,
  QueryCacheStore
} from '../main/ets/core/store/QueryCacheStore';
import { centerSquareCrop, fitWithin, ImageCropRect, ImageSize } from '../main/ets/core/platform/ImageGeometry';
import { MemoryKeyValueStore } from './StoreTestFakes';

class CapabilityFakeClient implements RpcClientContract {
  methods: string[] = [];
  lastParams: Object | undefined = undefined;
  responseCode: string = '';

  async request(method: string, params?: Object, timeoutMs?: number): Promise<RpcResponse> {
    this.methods.push(method);
    this.lastParams = params;
    const response = new RpcResponse();
    if (this.responseCode.length === 0) {
      response.ok = true;
    } else {
      response.ok = false;
      const error = new RpcErrorInfo();
      error.code = this.responseCode;
      error.message = this.responseCode;
      response.error = error;
    }
    return response;
  }

  subscribe(method: string, params: Object | undefined,
    onEvent: (response: RpcResponse) => void,
    onError: (error: Error) => void, timeoutMs?: number): string {
    return 'sub';
  }

  unsubscribe(id: string): void {
  }

  onBinaryFrame(callback: ((bytes: Uint8Array) => void) | null): void {
  }

  close(): void {
  }

  isConnected(): boolean {
    return true;
  }
}

function stagedResponse(id: string, replyId: string, length: number): RpcResponse {
  const response = new RpcResponse();
  response.id = id;
  response.ok = false;
  const error = new RpcErrorInfo();
  error.code = 'reply_staged';
  error.message = 'reply staged';
  const data: Record<string, Object> = {};
  data['replyId'] = replyId;
  data['length'] = length;
  error.data = data;
  response.error = error;
  return response;
}

function partResponse(text: string): RpcResponse {
  const response = new RpcResponse();
  response.ok = true;
  const result: Record<string, Object> = {};
  result['text'] = text;
  response.result = result;
  return response;
}

function stagedRequestFor(text: string) {
  return async (method: string, params: Object, timeoutMs: number): Promise<RpcResponse> => {
    const record = params as Record<string, Object>;
    const offset = record['offset'] as number;
    const end = Math.min(text.length, offset + 1024 * 1024);
    return partResponse(text.substring(offset, end));
  };
}

function okRpcText(id: string, value: string): string {
  const result: Record<string, Object> = {};
  result['value'] = value;
  const payload: Record<string, Object> = {};
  payload['id'] = id;
  payload['ok'] = true;
  payload['result'] = result;
  return JSON.stringify(payload);
}

export default function m7FoundationTest() {
  describe('m7StagedReply', () => {
    it('single-part', 0, async () => {
      const text = okRpcText('rpc-1', 'hello');
      const response = await readStagedReplyResponse(
        stagedResponse('rpc-1', 'reply-1', text.length),
        stagedRequestFor(text), Date.now() + 5_000);
      const result = response.result as Record<string, Object>;
      expect(result['value']).assertEqual('hello');
    });

    it('multi-part', 0, async () => {
      const value = 'x'.repeat(1024 * 1024 + 64);
      const text = okRpcText('rpc-2', value);
      const response = await readStagedReplyResponse(
        stagedResponse('rpc-2', 'reply-2', text.length),
        stagedRequestFor(text), Date.now() + 5_000);
      const result = response.result as Record<string, Object>;
      expect((result['value'] as string).length).assertEqual(value.length);
    });

    it('oversize-rejected', 0, async () => {
      let failed = false;
      try {
        await readStagedReplyResponse(
          stagedResponse('rpc-3', 'reply-3', RPC_STAGED_REPLY_MAX_CHARS + 1),
          stagedRequestFor(''), Date.now() + 5_000);
      } catch (error) {
        failed = true;
      }
      expect(failed).assertTrue();
    });

    it('corrupt-part-rejected', 0, async () => {
      let failed = false;
      try {
        await readStagedReplyResponse(
          stagedResponse('rpc-4', 'reply-4', 4),
          async (method: string, params: Object, timeoutMs: number): Promise<RpcResponse> => {
            const response = new RpcResponse();
            response.ok = true;
            const result: Record<string, Object> = {};
            result['text'] = '';
            response.result = result;
            return response;
          }, Date.now() + 5_000);
      } catch (error) {
        failed = true;
      }
      expect(failed).assertTrue();
    });

    it('timeout-rejected', 0, async () => {
      let failed = false;
      try {
        await readStagedReplyResponse(
          stagedResponse('rpc-5', 'reply-5', 4),
          stagedRequestFor('abcd'), Date.now() - 1);
      } catch (error) {
        failed = true;
      }
      expect(failed).assertTrue();
    });
  });

  describe('m7ClientCapabilities', () => {
    it('announces-capability-set', 0, async () => {
      const client = new CapabilityFakeClient();
      await announceClientCapabilities(client);
      expect(client.methods[0]).assertEqual(CLIENT_CAPABILITY_UPDATE_METHOD);
      const params = client.lastParams as Record<string, Object>;
      const capabilities = params['clientCapabilities'] as string[];
      expect(capabilities.length).assertEqual(M7_CLIENT_CAPABILITIES.length);
      expect(capabilities[0]).assertEqual('rpc.staged-reply.v1');
    });

    it('method-not-found-is-silent', 0, async () => {
      const client = new CapabilityFakeClient();
      client.responseCode = 'method_not_found';
      await announceClientCapabilities(client);
      expect(client.methods.length).assertEqual(1);
    });
  });

  describe('m7Stores', () => {
    it('draft-roundtrip-and-limit', 0, async () => {
      const kv = new MemoryKeyValueStore();
      const store = new DraftStore(kv);
      await store.save('chat', 'host-1', 'draft:1', 'hello');
      expect(await store.load('chat', 'host-1', 'draft:1')).assertEqual('hello');
      let failed = false;
      try {
        await store.save('chat', 'host-1', 'draft:2', 'x'.repeat(DRAFT_MAX_CHARS + 1));
      } catch (error) {
        failed = true;
      }
      expect(failed).assertTrue();
      await store.clearHost('host-1');
      expect(await store.load('chat', 'host-1', 'draft:1')).assertNull();
    });

    it('cache-roundtrip-sensitive-and-clear', 0, async () => {
      const kv = new MemoryKeyValueStore();
      const store = new QueryCacheStore(kv);
      await store.save('sessions', 'host-1', 'a', '{"rows":[]}');
      expect(await store.load('sessions', 'host-1', 'a')).assertEqual('{"rows":[]}');
      expect(isSensitiveCacheValue('{"deviceToken":"x"}')).assertTrue();
      let failed = false;
      try {
        await store.save('sessions', 'host-1', 'b', '{"deviceToken":"x"}');
      } catch (error) {
        failed = true;
      }
      expect(failed).assertTrue();
      await store.clearHost('host-1');
      expect(await store.load('sessions', 'host-1', 'a')).assertNull();
    });
  });

  describe('m7ImageGeometry', () => {
    it('center-crop-and-fit', 0, () => {
      const crop: ImageCropRect = centerSquareCrop(100, 50);
      expect(crop.x).assertEqual(25);
      expect(crop.y).assertEqual(0);
      expect(crop.width).assertEqual(50);
      const large: ImageSize = fitWithin(2000, 1000, 512);
      expect(large.width).assertEqual(512);
      expect(large.height).assertEqual(256);
      const small: ImageSize = fitWithin(100, 100, 512);
      expect(small.width).assertEqual(100);
    });
  });
}

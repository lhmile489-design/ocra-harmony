/**
 * rpc.staged-reply.v1 客户端续读（M7-02）。
 * 共享契约：src/shared/remote-runtime/rpc/runtime-rpc-staged-reply.ts；
 * 手机端硬上限 32 Mi 字符、每片 1 Mi 字符、全部分片共享单次请求超时预算。
 */
import { RpcFrameKind, RpcResponse, parseRpcFrame } from './rpc-envelope';

export const RPC_STAGED_REPLY_CODE: string = 'reply_staged';
export const RPC_READ_STAGED_REPLY_METHOD: string = 'rpc.readStagedReply';
export const RPC_STAGED_REPLY_PART_CHARS: number = 1024 * 1024;
export const RPC_STAGED_REPLY_MAX_CHARS: number = 32 * 1024 * 1024;

export type StagedReplyPartRequest =
  (method: string, params: Object, timeoutMs: number) => Promise<RpcResponse>;

class StagedReplyHandle {
  replyId: string = '';
  length: number = 0;
}

function asRecord(value: Object): Record<string, Object> | null {
  if (value === null || typeof value !== 'object' || Array.isArray(value)) {
    return null;
  }
  return value as Record<string, Object>;
}

function parseHandle(first: RpcResponse): StagedReplyHandle {
  if (first.error === undefined || first.error.data === undefined) {
    throw new Error('staged reply handle missing');
  }
  const record: Record<string, Object> | null = asRecord(first.error.data as Object);
  if (record === null) {
    throw new Error('staged reply handle invalid');
  }
  const replyIdValue: Object = record['replyId'];
  const lengthValue: Object = record['length'];
  if (typeof replyIdValue !== 'string' || (replyIdValue as string).length === 0) {
    throw new Error('staged reply id invalid');
  }
  if (typeof lengthValue !== 'number' || !Number.isInteger(lengthValue as number)) {
    throw new Error('staged reply length invalid');
  }
  const length: number = lengthValue as number;
  if (length <= 0 || length > RPC_STAGED_REPLY_MAX_CHARS) {
    throw new Error('staged reply length out of range');
  }
  const handle = new StagedReplyHandle();
  handle.replyId = replyIdValue as string;
  handle.length = length;
  return handle;
}

/** 若首帧为 reply_staged，则按同一物理会话续读并返回完整响应；其他错误/成功原样返回。 */
export async function readStagedReplyResponse(
  first: RpcResponse,
  request: StagedReplyPartRequest,
  deadline: number
): Promise<RpcResponse> {
  if (first.ok || first.error === undefined || first.error.code !== RPC_STAGED_REPLY_CODE) {
    return first;
  }
  const handle: StagedReplyHandle = parseHandle(first);
  let offset: number = 0;
  const parts: string[] = [];
  while (offset < handle.length) {
    const remaining: number = deadline - Date.now();
    if (remaining <= 0) {
      throw new Error('staged reply timeout');
    }
    const params: Record<string, Object> = {};
    params['replyId'] = handle.replyId;
    params['offset'] = offset;
    const partPromise: Promise<RpcResponse> =
      request(RPC_READ_STAGED_REPLY_METHOD, params, remaining);
    const part: RpcResponse = await partPromise;
    if (!part.ok) {
      const code: string = part.error === undefined ? 'unknown' : part.error.code;
      throw new Error(`staged reply read failed: ${code}`);
    }
    const record: Record<string, Object> | null = asRecord(part.result as Object);
    if (record === null) {
      throw new Error('staged reply part invalid');
    }
    const textValue: Object = record['text'];
    if (typeof textValue !== 'string' || (textValue as string).length === 0) {
      throw new Error('staged reply part text invalid');
    }
    const text: string = textValue as string;
    if (text.length > RPC_STAGED_REPLY_PART_CHARS) {
      throw new Error('staged reply part too large');
    }
    if (offset + text.length > handle.length) {
      throw new Error('staged reply part exceeds length');
    }
    parts.push(text);
    offset += text.length;
  }
  if (offset !== handle.length) {
    throw new Error('staged reply incomplete');
  }
  const parsed = parseRpcFrame(parts.join(''));
  if (parsed.kind !== RpcFrameKind.RESPONSE || parsed.response === undefined) {
    throw new Error('staged reply response invalid');
  }
  const response: RpcResponse = parsed.response;
  if (response.id !== first.id) {
    throw new Error('staged reply id mismatch');
  }
  return response;
}

/**
 * RPC 请求/响应信封与 keepalive 识别。
 * Ported from: mobile/src/transport/rpc/rpc-wire-types.ts、src/shared/remote-runtime/rpc/runtime-rpc-envelope.ts @ 2026-12-01
 * 改动说明：手写宽松解析；未知字段忽略；error.code 保持开放字符串。
 */

export class RpcRequestFrame {
  id: string = '';
  deviceToken: string = '';
  method: string = '';
  params?: Object;
}

export class RpcErrorInfo {
  code: string = '';
  message: string = '';
  data?: Object;
}

export class RpcResponse {
  id: string = '';
  ok: boolean = false;
  result?: Object;
  error?: RpcErrorInfo;
  streaming: boolean = false;
  runtimeId: string = '';
}

export enum RpcFrameKind {
  RESPONSE = 'response',
  KEEPALIVE = 'keepalive',
  INVALID = 'invalid'
}

export class RpcFrameParseResult {
  kind: RpcFrameKind = RpcFrameKind.INVALID;
  response?: RpcResponse;
}

function asRecord(value: Object): Record<string, Object> | null {
  if (value === null || typeof value !== 'object' || Array.isArray(value)) {
    return null;
  }
  return value as Record<string, Object>;
}

/** 请求信封必须携带每请求 deviceToken（API.md 2.4）。 */
export function buildRpcRequestText(frame: RpcRequestFrame): string {
  if (frame.id.length === 0) {
    throw new Error('RPC request id must not be empty');
  }
  if (frame.method.length === 0) {
    throw new Error('RPC request method must not be empty');
  }
  if (frame.deviceToken.length === 0) {
    throw new Error('RPC request deviceToken must not be empty');
  }
  return JSON.stringify(frame);
}

/**
 * 解析服务端文本帧：
 * - `{_keepalive:true}`（无 id/ok）→ KEEPALIVE；
 * - 合法响应 → RESPONSE（忽略未知字段；id 对不上由 tracker 静默忽略）；
 * - 其他 → INVALID。
 */
export function parseRpcFrame(text: string): RpcFrameParseResult {
  const result = new RpcFrameParseResult();
  let parsed: Object;
  try {
    parsed = JSON.parse(text) as Object;
  } catch (error) {
    return result;
  }
  const record: Record<string, Object> | null = asRecord(parsed);
  if (record === null) {
    return result;
  }
  if (record['_keepalive'] === true && record['id'] === undefined && record['ok'] === undefined) {
    result.kind = RpcFrameKind.KEEPALIVE;
    return result;
  }
  const idValue: Object = record['id'];
  if (typeof idValue !== 'string' || (idValue as string).length === 0) {
    return result;
  }
  const okValue: Object = record['ok'];
  if (typeof okValue !== 'boolean') {
    return result;
  }

  const response = new RpcResponse();
  response.id = idValue as string;
  response.ok = okValue as boolean;
  if (response.ok) {
    const resultValue: Object = record['result'];
    if (resultValue !== undefined) {
      response.result = resultValue;
    }
  } else {
    const errorValue: Object = record['error'];
    const errorRecord: Record<string, Object> | null = asRecord(errorValue);
    if (errorRecord === null) {
      return result;
    }
    const codeValue: Object = errorRecord['code'];
    if (typeof codeValue !== 'string' || (codeValue as string).length === 0) {
      return result;
    }
    const errorInfo = new RpcErrorInfo();
    errorInfo.code = codeValue as string;
    const messageValue: Object = errorRecord['message'];
    errorInfo.message = typeof messageValue === 'string' ? messageValue as string : '';
    const dataValue: Object = errorRecord['data'];
    if (dataValue !== undefined && dataValue !== null && typeof dataValue === 'object') {
      errorInfo.data = dataValue;
    }
    response.error = errorInfo;
  }
  response.streaming = record['streaming'] === true;
  const metaValue: Object = record['_meta'];
  const metaRecord: Record<string, Object> | null = asRecord(metaValue);
  if (metaRecord !== null) {
    const runtimeIdValue: Object = metaRecord['runtimeId'];
    if (typeof runtimeIdValue === 'string') {
      response.runtimeId = runtimeIdValue as string;
    }
  }
  result.kind = RpcFrameKind.RESPONSE;
  result.response = response;
  return result;
}

/**
 * 协议版本常量与兼容判定。
 * Ported from: mobile/src/transport/connection/protocol-version.ts、protocol-compat.ts、
 * host-status-gates.ts @ 2026-12-01
 * 改动说明：zod 宽松解析改为手写读取；状态读取失败的语义保持 fail-open。
 */
import { RpcResponse } from './rpc-envelope';

export const MOBILE_PROTOCOL_VERSION: number = 3;
export const MIN_COMPATIBLE_DESKTOP_VERSION: number = 2;

export enum CompatVerdictKind {
  OK = 'ok',
  MOBILE_TOO_OLD = 'mobile-too-old',
  DESKTOP_TOO_OLD = 'desktop-too-old'
}

export class CompatVerdict {
  kind: CompatVerdictKind = CompatVerdictKind.OK;
  desktopVersion: number = 0;
  requiredMobileVersion: number = 0;
  requiredDesktopVersion: number = 0;
}

export class VersionGateResult {
  /** false = status.get 读取失败；按 fail-open 放行并标记不可读。 */
  statusReadable: boolean = false;
  verdict: CompatVerdict = new CompatVerdict();
}

function asRecord(value: Object): Record<string, Object> | null {
  if (value === null || typeof value !== 'object' || Array.isArray(value)) {
    return null;
  }
  return value as Record<string, Object>;
}

function readNumber(record: Record<string, Object>, key: string): number | undefined {
  const value: Object = record[key];
  return typeof value === 'number' ? value as number : undefined;
}

/** 缺字段按 0 处理（旧桌面 → desktop-too-old），与 Android evaluateCompat 一致。 */
export function evaluateCompat(
  desktopProtocolVersion: number | undefined,
  desktopMinCompatibleMobileVersion: number | undefined
): CompatVerdict {
  let desktopVersion: number = 0;
  if (desktopProtocolVersion !== undefined) {
    desktopVersion = desktopProtocolVersion;
  }
  let requiredMobile: number = 0;
  if (desktopMinCompatibleMobileVersion !== undefined) {
    requiredMobile = desktopMinCompatibleMobileVersion;
  }

  const verdict = new CompatVerdict();
  verdict.desktopVersion = desktopVersion;
  if (MOBILE_PROTOCOL_VERSION < requiredMobile) {
    verdict.kind = CompatVerdictKind.MOBILE_TOO_OLD;
    verdict.requiredMobileVersion = requiredMobile;
    return verdict;
  }
  if (desktopVersion < MIN_COMPATIBLE_DESKTOP_VERSION) {
    verdict.kind = CompatVerdictKind.DESKTOP_TOO_OLD;
    verdict.requiredDesktopVersion = MIN_COMPATIBLE_DESKTOP_VERSION;
    return verdict;
  }
  return verdict;
}

/** 可读的 status.get result → 判定；result 不是对象时按不可读 fail-open。 */
export function versionGateFromStatusResult(result: Object): VersionGateResult {
  const gate = new VersionGateResult();
  const record: Record<string, Object> | null = asRecord(result);
  if (record === null) {
    return gate;
  }
  gate.statusReadable = true;
  gate.verdict = evaluateCompat(
    readNumber(record, 'protocolVersion'),
    readNumber(record, 'minCompatibleMobileVersion')
  );
  return gate;
}

/** 鉴权成功后读取 status.get；读取失败（RPC 错误/超时）→ fail-open。 */
export async function readVersionGate(
  request: (method: string) => Promise<RpcResponse>
): Promise<VersionGateResult> {
  let response: RpcResponse;
  try {
    response = await request('status.get');
  } catch (error) {
    return new VersionGateResult();
  }
  if (!response.ok || response.result === undefined) {
    return new VersionGateResult();
  }
  return versionGateFromStatusResult(response.result);
}

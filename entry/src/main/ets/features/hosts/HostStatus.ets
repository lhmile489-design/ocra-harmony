/**
 * status.get 宽松解析与协议兼容判定（M1-05）。
 * 契约：docs/API.md 2.5、PRD F16；M0-06 protocol-version.ets。
 * status 不可读 → fail-open（不拦截），由 UI 标记状态不可读。
 */
import { RpcResponse } from '../../core/transport/rpc-envelope';
import {
  CompatVerdict,
  CompatVerdictKind,
  VersionGateResult,
  versionGateFromStatusResult
} from '../../core/transport/protocol-version';

export class HostStatusInfo {
  statusReadable: boolean = false;
  appVersion?: string;
  machineName?: string;
  hostPlatform?: string;
  machineKind?: string;
  machineModel?: string;
  protocolVersion?: number;
  minCompatibleMobileVersion?: number;
  installationId?: string;
  verdict: CompatVerdict = new CompatVerdict();
}

function asRecord(value: Object): Record<string, Object> | null {
  if (value === null || typeof value !== 'object' || Array.isArray(value)) {
    return null;
  }
  return value as Record<string, Object>;
}

function readString(record: Record<string, Object>, key: string): string | undefined {
  const value: Object = record[key];
  if (typeof value !== 'string' || (value as string).length === 0) {
    return undefined;
  }
  return value as string;
}

function readNumber(record: Record<string, Object>, key: string): number | undefined {
  const value: Object = record[key];
  return typeof value === 'number' && Number.isFinite(value as number)
    ? value as number
    : undefined;
}

export function parseHostStatus(response: RpcResponse): HostStatusInfo {
  const info = new HostStatusInfo();
  if (!response.ok || response.result === undefined) {
    return info;
  }
  const record: Record<string, Object> | null = asRecord(response.result as Object);
  if (record === null) {
    return info;
  }
  info.statusReadable = true;
  info.appVersion = readString(record, 'appVersion');
  info.machineName = readString(record, 'machineName');
  info.hostPlatform = readString(record, 'hostPlatform');
  info.protocolVersion = readNumber(record, 'protocolVersion');
  info.minCompatibleMobileVersion = readNumber(record, 'minCompatibleMobileVersion');
  const machine: Record<string, Object> | null =
    record['hostMachine'] === undefined ? null : asRecord(record['hostMachine'] as Object);
  if (machine !== null) {
    info.machineKind = readString(machine, 'kind');
    const model: string | undefined = readString(machine, 'model');
    if (model !== undefined) {
      info.machineModel = model.trim();
    }
  }
  const descriptor: Record<string, Object> | null =
    record['hostDescriptor'] === undefined ? null : asRecord(record['hostDescriptor'] as Object);
  if (descriptor !== null) {
    info.installationId = readString(descriptor, 'installationId');
  }
  const gate: VersionGateResult = versionGateFromStatusResult(response.result as Object);
  info.statusReadable = gate.statusReadable;
  info.verdict = gate.verdict;
  return info;
}

export function isProtocolBlocked(info: HostStatusInfo): boolean {
  return info.statusReadable &&
    info.verdict.kind !== CompatVerdictKind.OK;
}

export function blockKindLabel(info: HostStatusInfo): string {
  return info.verdict.kind === CompatVerdictKind.MOBILE_TOO_OLD ? 'mobile-too-old' : 'desktop-too-old';
}

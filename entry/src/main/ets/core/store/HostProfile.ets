/**
 * 主机记录模型与解析。
 * Ported from: mobile/src/host-catalog/host-profile.ts、host-metadata-store.ts @ 2026-12-01
 * 改动说明：zod schema 改为手写校验；保留“令牌不落主机记录、旧记录丢弃、可选字段逐项 salvage、
 * 未知键忽略、解析失败 fail-closed”的语义。
 */

export const NODE_PLATFORM_NAMES: string[] = [
  'aix',
  'android',
  'darwin',
  'freebsd',
  'haiku',
  'linux',
  'openbsd',
  'sunos',
  'win32',
  'cygwin',
  'netbsd'
];

export const HOST_MACHINE_KINDS: string[] = ['laptop', 'desktop', 'server'];

export class HostMachine {
  kind: string = '';
  model: string | null = null;
}

export class StoredHostProfile {
  id: string = '';
  name: string = '';
  personalName?: string;
  lastKnownMachineName?: string;
  lastKnownHostPlatform?: string;
  lastKnownHostMachine?: HostMachine;
  endpoint: string = '';
  directEndpointOrigin?: string;
  publicKeyB64: string = '';
  lastConnected: number = 0;
}

export class HostListParseResult {
  /** false = 存储内容不可读/非数组：调用方不得当作空列表覆盖写（fail-closed）。 */
  ok: boolean = false;
  hosts: StoredHostProfile[] = [];
  legacyTokenRows: number = 0;
  invalidRows: number = 0;
}

export class SaveHostMergeResult {
  hosts: StoredHostProfile[] = [];
  removedHostIds: string[] = [];
}

function asRecord(value: Object): Record<string, Object> | null {
  if (value === null || typeof value !== 'object' || Array.isArray(value)) {
    return null;
  }
  return value as Record<string, Object>;
}

function readRequiredString(record: Record<string, Object>, key: string): string | null {
  const value: Object = record[key];
  if (typeof value !== 'string') {
    return null;
  }
  const text: string = value as string;
  return text.length > 0 ? text : null;
}

function readOptionalString(record: Record<string, Object>, key: string): string | undefined {
  const value: Object = record[key];
  if (typeof value !== 'string') {
    return undefined;
  }
  const text: string = value as string;
  return text.length > 0 ? text : undefined;
}

function parseHostMachine(value: Object): HostMachine | undefined {
  const record: Record<string, Object> | null = asRecord(value);
  if (record === null) {
    return undefined;
  }
  const kind: string | null = readRequiredString(record, 'kind');
  if (kind === null || HOST_MACHINE_KINDS.indexOf(kind) < 0) {
    return undefined;
  }
  let model: string | null = null;
  const rawModel: Object = record['model'];
  if (typeof rawModel === 'string') {
    const trimmed: string = (rawModel as string).trim();
    if (trimmed.length >= 1 && trimmed.length <= 128) {
      model = trimmed;
    }
  }
  const machine = new HostMachine();
  machine.kind = kind;
  machine.model = model;
  return machine;
}

function parseHostItem(value: Object): StoredHostProfile | null {
  const record: Record<string, Object> | null = asRecord(value);
  if (record === null) {
    return null;
  }
  // Why: pre-v0.0.3 记录内嵌设备令牌；按 Android 语义整条丢弃，用户重新配对。
  if (record['deviceToken'] !== undefined) {
    return null;
  }
  const id: string | null = readRequiredString(record, 'id');
  const name: string | null = readRequiredString(record, 'name');
  const endpoint: string | null = readRequiredString(record, 'endpoint');
  const publicKeyB64: string | null = readRequiredString(record, 'publicKeyB64');
  if (id === null || name === null || endpoint === null || publicKeyB64 === null) {
    return null;
  }
  const rawLastConnected: Object = record['lastConnected'];
  if (typeof rawLastConnected !== 'number') {
    return null;
  }
  const lastConnected: number = rawLastConnected as number;
  if (!Number.isFinite(lastConnected)) {
    return null;
  }

  const host = new StoredHostProfile();
  host.id = id;
  host.name = name;
  host.endpoint = endpoint;
  host.publicKeyB64 = publicKeyB64;
  host.lastConnected = lastConnected;

  const personalName: string | undefined = readOptionalString(record, 'personalName');
  if (personalName !== undefined) {
    host.personalName = personalName;
  }
  const lastKnownMachineName: string | undefined = readOptionalString(record, 'lastKnownMachineName');
  if (lastKnownMachineName !== undefined) {
    host.lastKnownMachineName = lastKnownMachineName;
  }
  const platform: string | undefined = readOptionalString(record, 'lastKnownHostPlatform');
  if (platform !== undefined && NODE_PLATFORM_NAMES.indexOf(platform) >= 0) {
    host.lastKnownHostPlatform = platform;
  }
  const machine: HostMachine | undefined = parseHostMachine(record['lastKnownHostMachine']);
  if (machine !== undefined) {
    host.lastKnownHostMachine = machine;
  }
  const origin: string | undefined = readOptionalString(record, 'directEndpointOrigin');
  if (origin === 'host' || origin === 'manual') {
    host.directEndpointOrigin = origin;
  }
  return host;
}

/**
 * 解析 orca:hosts（JSON 数组）。
 * - null/空串 → ok=true、空列表（Android 语义）；
 * - JSON 坏 / 非数组 → ok=false（unreadable，变更操作必须失败，不得覆盖写）；
 * - 数组内非法项逐条丢弃并计数；带 deviceToken 的旧记录计入 legacyTokenRows。
 */
export function parseHostList(raw: string | null): HostListParseResult {
  const result = new HostListParseResult();
  if (raw === null || raw.length === 0) {
    result.ok = true;
    return result;
  }
  let parsed: Object;
  try {
    parsed = JSON.parse(raw) as Object;
  } catch (error) {
    result.ok = false;
    return result;
  }
  if (!Array.isArray(parsed)) {
    result.ok = false;
    return result;
  }
  result.ok = true;
  const items: Object[] = parsed as Object[];
  for (let i = 0; i < items.length; i++) {
    const record: Record<string, Object> | null = asRecord(items[i]);
    if (record === null) {
      result.invalidRows += 1;
      continue;
    }
    if (record['deviceToken'] !== undefined) {
      result.legacyTokenRows += 1;
      continue;
    }
    const host: StoredHostProfile | null = parseHostItem(items[i]);
    if (host === null) {
      result.invalidRows += 1;
      continue;
    }
    result.hosts.push(host);
  }
  return result;
}

export function serializeHostList(hosts: StoredHostProfile[]): string {
  return JSON.stringify(hosts);
}

/**
 * 保存前的合并：按 id 原位替换；按 publicKeyB64 去重（保留新记录，旧记录 id 进入 removedHostIds）。
 * 与 Android savePairedHost 的“同公钥去重 + 先发布凭据再清理”语义对应，清理意图/重试由 M1 接入。
 */
export function mergeHostForSave(
  hosts: StoredHostProfile[],
  incoming: StoredHostProfile
): SaveHostMergeResult {
  const result = new SaveHostMergeResult();
  const kept: StoredHostProfile[] = [];
  let replaced = false;
  for (let i = 0; i < hosts.length; i++) {
    const current: StoredHostProfile = hosts[i];
    if (current.id === incoming.id) {
      if (!replaced) {
        kept.push(incoming);
        replaced = true;
      }
      continue;
    }
    if (current.publicKeyB64 === incoming.publicKeyB64) {
      result.removedHostIds.push(current.id);
      continue;
    }
    kept.push(current);
  }
  if (!replaced) {
    kept.push(incoming);
  }
  result.hosts = kept;
  return result;
}

export function sortHostsForDisplay(hosts: StoredHostProfile[]): StoredHostProfile[] {
  const copy: StoredHostProfile[] = hosts.slice();
  copy.sort((a: StoredHostProfile, b: StoredHostProfile): number => b.lastConnected - a.lastConnected);
  return copy;
}

export function validateHostProfile(host: StoredHostProfile): void {
  if (host.id.length === 0) {
    throw new Error('host id must not be empty');
  }
  if (host.name.length === 0) {
    throw new Error('host name must not be empty');
  }
  if (host.endpoint.length === 0) {
    throw new Error('host endpoint must not be empty');
  }
  if (host.publicKeyB64.length === 0) {
    throw new Error('host publicKeyB64 must not be empty');
  }
  if (!Number.isFinite(host.lastConnected)) {
    throw new Error('host lastConnected must be finite');
  }
}

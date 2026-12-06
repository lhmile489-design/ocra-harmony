/**
 * Orca Relay 协议契约（M4-02A，无网络）。
 * 依据（只读）：
 * - src/shared/remote-runtime/pairing/mobile-relay-pairing-offer.ts
 * - src/shared/remote-runtime/relay/mobile-relay-phone-protocol.ts
 * - src/shared/remote-runtime/relay/mobile-relay-credential-contract.ts
 * - src/shared/remote-runtime/relay/mobile-relay-close-codes.ts
 * - src/shared/remote-runtime/relay/relay-host-close-reason.ts
 * - src/main/runtime/mobile-cloud-relay/director/relay-http-client.ts（relayHostId 派生）
 * 本文件只做纯解析/校验/派生，不创建 socket，不访问生产 Relay。
 */
import {
  base64UrlEncode,
  decodeCanonicalBase64,
  utf8Encode
} from '../crypto/pure-bytes';
import { sha256Bytes } from '../crypto/sha256';

export const RELAY_URL_MAX_CHARACTERS: number = 2048;
export const RELAY_MAX_INVITE_TTL_MS: number = 10 * 60 * 1000;
export const RELAY_INVITE_CLOCK_SKEW_MS: number = 30 * 1000;
export const RELAY_HOST_ID_PATTERN: RegExp = /^[A-Za-z0-9_-]{16}$/;
export const RELAY_TOKEN_PATTERN: RegExp = /^[A-Za-z0-9_-]{43}$/;
export const RELAY_OPAQUE_ID_MAX_CHARACTERS: number = 128;
export const RELAY_RESUME_TOKEN_HASH_PATTERN: RegExp = /^[A-Za-z0-9_-]{43}$/;

export const RELAY_CLOSE_BAD_OUTER_CREDENTIAL: number = 4401;
export const RELAY_CLOSE_HOST_OFFLINE: number = 4404;
export const RELAY_CLOSE_PEER_DROPPED: number = 4408;
export const RELAY_CLOSE_WRONG_CELL: number = 4409;
export const RELAY_CLOSE_LIMIT_EXCEEDED: number = 4429;
export const RELAY_CLOSE_DRAINING: number = 4503;
export const RELAY_CLOSE_TRANSPORT: number = 1006;

export const RELAY_REASON_ATTACH_TIMEOUT: string = 'attach-timeout';
export const RELAY_REASON_SIGNED_OUT: string = 'signed-out';

const CANONICAL_HTTPS_ORIGIN: RegExp =
  /^https:\/\/([a-z0-9](?:[a-z0-9-]*[a-z0-9])?(?:\.[a-z0-9](?:[a-z0-9-]*[a-z0-9])?)*)(?::([0-9]{1,5}))?$/;

export enum RelayCloseKind {
  CREDENTIAL_REFUSED = 'credential-refused',
  HOST_OFFLINE = 'host-offline',
  PEER_DROPPED = 'peer-dropped',
  WRONG_CELL = 'wrong-cell',
  LIMIT_EXCEEDED = 'limit-exceeded',
  DRAINING = 'draining',
  SIGNED_OUT = 'signed-out',
  TRANSPORT = 'transport'
}

export class PairingRelay {
  v: number = 1;
  directorUrl: string = '';
  cellUrl: string = '';
  assignmentEpoch: number = 0;
  relayHostId: string = '';
  inviteToken: string = '';
  inviteExpiresAt: number = 0;
  e2eeFraming: number = 2;
}

export class RelayHello {
  ok: boolean = false;
  code: number = 0;
  credentialKind: string = '';
  leaseExpiresAt: number = 0;
  acceptedCredentialVersion: number = 0;
  acceptedAs: string = '';
  resumeExpiresAt: number = 0;
  graceExpiresAt?: number;
}

export class RelayMoved {
  type: string = 'relay-moved';
  v: number = 1;
  cellUrl: string = '';
  assignmentEpoch: number = 0;
}

export class MobileRelayEndpoint {
  v: number = 1;
  directorUrl: string = '';
  cellUrl: string = '';
  assignmentEpoch: number = 0;
  relayHostId: string = '';
  e2eeFraming: number = 2;
}

export class DeviceCredentialInstalled {
  v: number = 1;
  reqId: string = '';
  authorizationMode: string = '';
  currentVersion: number = 0;
  resumeExpiresAt: number = 0;
  graceExpiresAt?: number;
}

export class DeviceCredentialInstallStatus {
  v: number = 1;
  reqId: string = '';
  state: string = '';
  result?: DeviceCredentialInstalled;
}

export class DeviceResumeConfirmed {
  v: number = 1;
  reqId: string = '';
  currentVersion: number = 0;
  acceptedAs: string = '';
  renewed: boolean = false;
  resumeExpiresAt: number = 0;
  graceExpiresAt?: number;
}

export class PairingGetEndpointsResult {
  v: number = 1;
  relay: MobileRelayEndpoint | null = null;
  installStatus?: DeviceCredentialInstallStatus;
  resumeConfirmation?: DeviceResumeConfirmed;
}

export class PairingProvisionRelayParams {
  reqId: string = '';
  newResumeTokenHash: string = '';
  expectedCurrentHash?: string;
}

export class PairingGetEndpointsParams {
  installReqId?: string;
  resumeConfirmReqId?: string;
}

/** 配对/恢复连接使用的 Relay 凭据（invite 或 resume）。 */
export class RelayPairingCredential {
  kind: string = 'invite';
  token: string = '';
  version?: number;
}

function asRecord(value: Object): Record<string, Object> | null {
  if (value === null || typeof value !== 'object' || Array.isArray(value)) {
    return null;
  }
  return value as Record<string, Object>;
}

function parseJson(text: string): Object | null {
  try {
    return JSON.parse(text) as Object;
  } catch (error) {
    return null;
  }
}

function readString(record: Record<string, Object>, key: string): string | null {
  const value: Object = record[key];
  return typeof value === 'string' ? value as string : null;
}

function readNumber(record: Record<string, Object>, key: string): number | null {
  const value: Object = record[key];
  return typeof value === 'number' ? value as number : null;
}

function readBoolean(record: Record<string, Object>, key: string): boolean | null {
  const value: Object = record[key];
  return typeof value === 'boolean' ? value as boolean : null;
}

function hasExactKeys(record: Record<string, Object>, expected: string[]): boolean {
  const keys: string[] = Object.keys(record);
  if (keys.length !== expected.length) {
    return false;
  }
  for (let i = 0; i < keys.length; i++) {
    if (expected.indexOf(keys[i]) < 0) {
      return false;
    }
  }
  return true;
}

/** 允许 required + optional 键；任何其他键都视为非法（对应 zod .strict()）。 */
function hasAllowedKeys(
  record: Record<string, Object>,
  required: string[],
  optional: string[]
): boolean {
  const keys: string[] = Object.keys(record);
  for (let i = 0; i < keys.length; i++) {
    const key: string = keys[i];
    if (required.indexOf(key) < 0 && optional.indexOf(key) < 0) {
      return false;
    }
  }
  for (let i = 0; i < required.length; i++) {
    if (record[required[i]] === undefined) {
      return false;
    }
  }
  return true;
}

export function isSafeNonNegativeInteger(value: number): boolean {
  return Number.isSafeInteger(value) && value >= 0;
}

/** 规范 HTTPS origin：小写域名/IP + 可选非 443 端口，无路径/查询/用户信息/末尾斜杠。 */
export function isCanonicalHttpsOrigin(value: string): boolean {
  if (value.length === 0 || value.length > RELAY_URL_MAX_CHARACTERS) {
    return false;
  }
  const match: RegExpMatchArray | null = value.match(CANONICAL_HTTPS_ORIGIN);
  if (match === null) {
    return false;
  }
  const host: string = match[1];
  if (host.length > 253) {
    return false;
  }
  const labels: string[] = host.split('.');
  for (let i = 0; i < labels.length; i++) {
    if (labels[i].length === 0 || labels[i].length > 63) {
      return false;
    }
  }
  const portText: string | undefined = match[2];
  if (portText !== undefined) {
    if (portText.length > 1 && portText.charAt(0) === '0') {
      return false;
    }
    const port: number = Number(portText);
    if (!Number.isInteger(port) || port < 1 || port > 65535 || port === 443) {
      return false;
    }
  }
  return true;
}

export function isBase64Url16(value: string): boolean {
  return RELAY_HOST_ID_PATTERN.test(value);
}

export function isBase64Url43(value: string): boolean {
  return RELAY_TOKEN_PATTERN.test(value);
}

export function isOpaqueId(value: string): boolean {
  return value.length >= 1 && value.length <= RELAY_OPAQUE_ID_MAX_CHARACTERS;
}

/**
 * Relay offer 的 relay 对象；未知键忽略。
 * inviteExpiresAt 必须 > now 且 <= now + 10 min + 30 s（cell 时钟偏斜）。
 */
export function parsePairingRelay(value: Object, now: number): PairingRelay | null {
  const record: Record<string, Object> | null = asRecord(value);
  if (record === null) {
    return null;
  }
  if (readNumber(record, 'v') !== 1) {
    return null;
  }
  const directorUrl: string | null = readString(record, 'directorUrl');
  const cellUrl: string | null = readString(record, 'cellUrl');
  if (directorUrl === null || cellUrl === null ||
    !isCanonicalHttpsOrigin(directorUrl) || !isCanonicalHttpsOrigin(cellUrl)) {
    return null;
  }
  const assignmentEpoch: number | null = readNumber(record, 'assignmentEpoch');
  if (assignmentEpoch === null || !isSafeNonNegativeInteger(assignmentEpoch)) {
    return null;
  }
  const relayHostId: string | null = readString(record, 'relayHostId');
  const inviteToken: string | null = readString(record, 'inviteToken');
  if (relayHostId === null || inviteToken === null ||
    !isBase64Url16(relayHostId) || !isBase64Url43(inviteToken)) {
    return null;
  }
  const inviteExpiresAt: number | null = readNumber(record, 'inviteExpiresAt');
  if (inviteExpiresAt === null || !isSafeNonNegativeInteger(inviteExpiresAt)) {
    return null;
  }
  if (inviteExpiresAt <= now || inviteExpiresAt > now + RELAY_MAX_INVITE_TTL_MS + RELAY_INVITE_CLOCK_SKEW_MS) {
    return null;
  }
  if (readNumber(record, 'e2eeFraming') !== 2) {
    return null;
  }
  const relay = new PairingRelay();
  relay.v = 1;
  relay.directorUrl = directorUrl;
  relay.cellUrl = cellUrl;
  relay.assignmentEpoch = assignmentEpoch;
  relay.relayHostId = relayHostId;
  relay.inviteToken = inviteToken;
  relay.inviteExpiresAt = inviteExpiresAt;
  relay.e2eeFraming = 2;
  return relay;
}

/** relayHostId = base64url(sha256(publicKey bytes)) 前 16 字符（桌面 deriveRelayHostId）。 */
export function deriveRelayHostId(publicKeyB64: string): string | null {
  const bytes: Uint8Array | null = decodeCanonicalBase64(publicKeyB64);
  if (bytes === null || bytes.length !== 32) {
    return null;
  }
  return base64UrlEncode(sha256Bytes(bytes)).substring(0, 16);
}

/** 凭据哈希：base64url(sha256(UTF-8 token))，与 relay 存储的摘要一致。 */
export function hashRelayCredential(token: string): string {
  return base64UrlEncode(sha256Bytes(utf8Encode(token)));
}

export function relayConnectWebSocketUrl(baseUrl: string, relayHostId: string): string {
  return 'wss://' + baseUrl.substring('https://'.length) +
    '/v1/connect/' + encodeURIComponent(relayHostId);
}

/** relay-hello 严格解析：拒绝/邀请/resume 三种精确键集。 */
export function parseRelayHello(text: string): RelayHello | null {
  const parsed: Object | null = parseJson(text);
  if (parsed === null) {
    return null;
  }
  const record: Record<string, Object> | null = asRecord(parsed);
  if (record === null || readString(record, 'type') !== 'relay-hello') {
    return null;
  }
  const ok: boolean | null = readBoolean(record, 'ok');
  if (ok === null) {
    return null;
  }
  const hello = new RelayHello();
  hello.ok = ok;
  if (!ok) {
    if (!hasExactKeys(record, ['type', 'ok', 'code'])) {
      return null;
    }
    const code: number | null = readNumber(record, 'code');
    if (code === null || !Number.isInteger(code) || code < 4000 || code > 4999) {
      return null;
    }
    hello.code = code;
    return hello;
  }
  const kind: string | null = readString(record, 'credentialKind');
  if (kind === 'invite') {
    if (!hasExactKeys(record, ['type', 'ok', 'credentialKind', 'leaseExpiresAt'])) {
      return null;
    }
    const lease: number | null = readNumber(record, 'leaseExpiresAt');
    if (lease === null || !isSafeNonNegativeInteger(lease)) {
      return null;
    }
    hello.credentialKind = 'invite';
    hello.leaseExpiresAt = lease;
    return hello;
  }
  if (kind === 'resume') {
    if (!hasAllowedKeys(record,
      ['type', 'ok', 'credentialKind', 'leaseExpiresAt', 'acceptedCredentialVersion',
        'acceptedAs', 'resumeExpiresAt'],
      ['graceExpiresAt'])) {
      return null;
    }
    const lease: number | null = readNumber(record, 'leaseExpiresAt');
    const version: number | null = readNumber(record, 'acceptedCredentialVersion');
    const acceptedAs: string | null = readString(record, 'acceptedAs');
    const resumeExpiresAt: number | null = readNumber(record, 'resumeExpiresAt');
    if (lease === null || !isSafeNonNegativeInteger(lease) ||
      version === null || !Number.isInteger(version) || version <= 0 ||
      (acceptedAs !== 'current' && acceptedAs !== 'grace') ||
      resumeExpiresAt === null || !isSafeNonNegativeInteger(resumeExpiresAt)) {
      return null;
    }
    hello.credentialKind = 'resume';
    hello.leaseExpiresAt = lease;
    hello.acceptedCredentialVersion = version;
    hello.acceptedAs = acceptedAs;
    hello.resumeExpiresAt = resumeExpiresAt;
    const grace: Object = record['graceExpiresAt'];
    if (grace !== undefined) {
      if (typeof grace !== 'number' || !isSafeNonNegativeInteger(grace as number)) {
        return null;
      }
      hello.graceExpiresAt = grace as number;
    }
    return hello;
  }
  return null;
}

export function parseRelayMoved(text: string): RelayMoved | null {
  const parsed: Object | null = parseJson(text);
  if (parsed === null) {
    return null;
  }
  const record: Record<string, Object> | null = asRecord(parsed);
  if (record === null || !hasExactKeys(record, ['type', 'v', 'cellUrl', 'assignmentEpoch'])) {
    return null;
  }
  if (readString(record, 'type') !== 'relay-moved' || readNumber(record, 'v') !== 1) {
    return null;
  }
  const cellUrl: string | null = readString(record, 'cellUrl');
  const epoch: number | null = readNumber(record, 'assignmentEpoch');
  if (cellUrl === null || !isCanonicalHttpsOrigin(cellUrl) ||
    epoch === null || !isSafeNonNegativeInteger(epoch)) {
    return null;
  }
  const moved = new RelayMoved();
  moved.cellUrl = cellUrl;
  moved.assignmentEpoch = epoch;
  return moved;
}

export function parseMobileRelayEndpoint(value: Object): MobileRelayEndpoint | null {
  const record: Record<string, Object> | null = asRecord(value);
  if (record === null ||
    !hasExactKeys(record, ['v', 'directorUrl', 'cellUrl', 'assignmentEpoch', 'relayHostId', 'e2eeFraming'])) {
    return null;
  }
  const directorUrl: string | null = readString(record, 'directorUrl');
  const cellUrl: string | null = readString(record, 'cellUrl');
  const epoch: number | null = readNumber(record, 'assignmentEpoch');
  const relayHostId: string | null = readString(record, 'relayHostId');
  if (readNumber(record, 'v') !== 1 || readNumber(record, 'e2eeFraming') !== 2 ||
    directorUrl === null || cellUrl === null || relayHostId === null ||
    !isCanonicalHttpsOrigin(directorUrl) || !isCanonicalHttpsOrigin(cellUrl) ||
    epoch === null || !isSafeNonNegativeInteger(epoch) || !isBase64Url16(relayHostId)) {
    return null;
  }
  const endpoint = new MobileRelayEndpoint();
  endpoint.directorUrl = directorUrl;
  endpoint.cellUrl = cellUrl;
  endpoint.assignmentEpoch = epoch;
  endpoint.relayHostId = relayHostId;
  return endpoint;
}

export function parseDeviceCredentialInstalled(value: Object): DeviceCredentialInstalled | null {
  const record: Record<string, Object> | null = asRecord(value);
  if (record === null ||
    !hasAllowedKeys(record, ['v', 'reqId', 'authorizationMode', 'currentVersion', 'resumeExpiresAt'], ['graceExpiresAt'])) {
    return null;
  }
  const reqId: string | null = readString(record, 'reqId');
  const mode: string | null = readString(record, 'authorizationMode');
  const version: number | null = readNumber(record, 'currentVersion');
  const expiresAt: number | null = readNumber(record, 'resumeExpiresAt');
  if (readNumber(record, 'v') !== 1 || reqId === null || !isOpaqueId(reqId) ||
    (mode !== 'relay-basis' && mode !== 'authenticated-direct') ||
    version === null || !Number.isInteger(version) || version <= 0 ||
    expiresAt === null || !isSafeNonNegativeInteger(expiresAt)) {
    return null;
  }
  const installed = new DeviceCredentialInstalled();
  installed.reqId = reqId;
  installed.authorizationMode = mode;
  installed.currentVersion = version;
  installed.resumeExpiresAt = expiresAt;
  const grace: Object = record['graceExpiresAt'];
  if (grace !== undefined) {
    if (typeof grace !== 'number' || !isSafeNonNegativeInteger(grace as number)) {
      return null;
    }
    installed.graceExpiresAt = grace as number;
  }
  return installed;
}

export function parseDeviceCredentialInstallStatus(value: Object): DeviceCredentialInstallStatus | null {
  const record: Record<string, Object> | null = asRecord(value);
  if (record === null) {
    return null;
  }
  const state: string | null = readString(record, 'state');
  if (state === 'not-found') {
    if (!hasExactKeys(record, ['v', 'reqId', 'state'])) {
      return null;
    }
    const reqId: string | null = readString(record, 'reqId');
    if (readNumber(record, 'v') !== 1 || reqId === null || !isOpaqueId(reqId)) {
      return null;
    }
    const status = new DeviceCredentialInstallStatus();
    status.reqId = reqId;
    status.state = 'not-found';
    return status;
  }
  if (state === 'committed') {
    if (!hasExactKeys(record, ['v', 'reqId', 'state', 'result'])) {
      return null;
    }
    const reqId: string | null = readString(record, 'reqId');
    const result: DeviceCredentialInstalled | null =
      parseDeviceCredentialInstalled(record['result']);
    if (readNumber(record, 'v') !== 1 || reqId === null || !isOpaqueId(reqId) ||
      result === null || result.reqId !== reqId) {
      return null;
    }
    const status = new DeviceCredentialInstallStatus();
    status.reqId = reqId;
    status.state = 'committed';
    status.result = result;
    return status;
  }
  return null;
}

export function parseDeviceResumeConfirmed(value: Object): DeviceResumeConfirmed | null {
  const record: Record<string, Object> | null = asRecord(value);
  if (record === null ||
    !hasAllowedKeys(record,
      ['v', 'reqId', 'currentVersion', 'acceptedAs', 'renewed', 'resumeExpiresAt'],
      ['graceExpiresAt'])) {
    return null;
  }
  const reqId: string | null = readString(record, 'reqId');
  const version: number | null = readNumber(record, 'currentVersion');
  const acceptedAs: string | null = readString(record, 'acceptedAs');
  const renewed: boolean | null = readBoolean(record, 'renewed');
  const expiresAt: number | null = readNumber(record, 'resumeExpiresAt');
  if (readNumber(record, 'v') !== 1 || reqId === null || !isOpaqueId(reqId) ||
    version === null || !Number.isInteger(version) || version <= 0 ||
    (acceptedAs !== 'current' && acceptedAs !== 'grace') || renewed === null ||
    expiresAt === null || !isSafeNonNegativeInteger(expiresAt)) {
    return null;
  }
  const confirmed = new DeviceResumeConfirmed();
  confirmed.reqId = reqId;
  confirmed.currentVersion = version;
  confirmed.acceptedAs = acceptedAs;
  confirmed.renewed = renewed;
  confirmed.resumeExpiresAt = expiresAt;
  const grace: Object = record['graceExpiresAt'];
  if (grace !== undefined) {
    if (typeof grace !== 'number' || !isSafeNonNegativeInteger(grace as number)) {
      return null;
    }
    confirmed.graceExpiresAt = grace as number;
  }
  return confirmed;
}

export function parsePairingGetEndpointsResult(value: Object): PairingGetEndpointsResult | null {
  const record: Record<string, Object> | null = asRecord(value);
  if (record === null ||
    !hasAllowedKeys(record, ['v', 'relay'], ['installStatus', 'resumeConfirmation'])) {
    return null;
  }
  if (readNumber(record, 'v') !== 1) {
    return null;
  }
  const relayValue: Object = record['relay'];
  const result = new PairingGetEndpointsResult();
  if (relayValue === null) {
    result.relay = null;
  } else {
    const endpoint: MobileRelayEndpoint | null = parseMobileRelayEndpoint(relayValue);
    if (endpoint === null) {
      return null;
    }
    result.relay = endpoint;
  }
  const statusValue: Object = record['installStatus'];
  if (statusValue !== undefined) {
    const status: DeviceCredentialInstallStatus | null =
      parseDeviceCredentialInstallStatus(statusValue);
    if (status === null) {
      return null;
    }
    result.installStatus = status;
  }
  const confirmValue: Object = record['resumeConfirmation'];
  if (confirmValue !== undefined) {
    const confirmed: DeviceResumeConfirmed | null = parseDeviceResumeConfirmed(confirmValue);
    if (confirmed === null) {
      return null;
    }
    result.resumeConfirmation = confirmed;
  }
  return result;
}

export function buildPairingProvisionRelayParams(
  reqId: string,
  newResumeTokenHash: string,
  expectedCurrentHash?: string
): PairingProvisionRelayParams | null {
  if (!isOpaqueId(reqId) || !RELAY_RESUME_TOKEN_HASH_PATTERN.test(newResumeTokenHash)) {
    return null;
  }
  if (expectedCurrentHash !== undefined &&
    !RELAY_RESUME_TOKEN_HASH_PATTERN.test(expectedCurrentHash)) {
    return null;
  }
  const params = new PairingProvisionRelayParams();
  params.reqId = reqId;
  params.newResumeTokenHash = newResumeTokenHash;
  if (expectedCurrentHash !== undefined) {
    params.expectedCurrentHash = expectedCurrentHash;
  }
  return params;
}

export function isAttachTimeoutReason(reason: string): boolean {
  return reason === RELAY_REASON_ATTACH_TIMEOUT;
}

/**
 * 关闭码语义。仅 relay-hello 明确拒绝 + 4401 才是凭据被拒；裸 4401 不是。
 * signed-out 优先保留主机（桌面云会话退出不是凭据撤销）。
 */
export function classifyRelayClose(
  code: number,
  helloRejected: boolean,
  reason: string
): RelayCloseKind {
  if (reason === RELAY_REASON_SIGNED_OUT) {
    return RelayCloseKind.SIGNED_OUT;
  }
  if (helloRejected && code === RELAY_CLOSE_BAD_OUTER_CREDENTIAL) {
    return RelayCloseKind.CREDENTIAL_REFUSED;
  }
  if (code === RELAY_CLOSE_HOST_OFFLINE) {
    return RelayCloseKind.HOST_OFFLINE;
  }
  if (code === RELAY_CLOSE_PEER_DROPPED) {
    return RelayCloseKind.PEER_DROPPED;
  }
  if (code === RELAY_CLOSE_WRONG_CELL) {
    return RelayCloseKind.WRONG_CELL;
  }
  if (code === RELAY_CLOSE_LIMIT_EXCEEDED) {
    return RelayCloseKind.LIMIT_EXCEEDED;
  }
  if (code === RELAY_CLOSE_DRAINING) {
    return RelayCloseKind.DRAINING;
  }
  return RelayCloseKind.TRANSPORT;
}

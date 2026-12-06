/**
 * Relay Director 解析（M4-02B）：
 * - 配对期：WebSocket 连接 director，relay-auth(invite) → relay-moved；
 * - 恢复期：HTTPS POST /v1/resolve，严格 schema、16 KiB 上限、5 s/10 s 超时预算与 Retry-After。
 * socket/HTTP 均注入，便于本地单测；本文件不导入系统 Kit。
 */
import { utf8Encode } from '../crypto/pure-bytes';
import {
  MobileRelayEndpoint,
  PairingRelay,
  isCanonicalHttpsOrigin,
  isSafeNonNegativeInteger,
  parseRelayMoved,
  relayConnectWebSocketUrl
} from './relay-contract';
import { RelaySocket, RelaySocketEvents, RelaySocketFactory } from './relay-socket';

export const RELAY_DIRECTOR_RESPONSE_MAX_BYTES: number = 16 * 1024;
export const RELAY_RETRY_AFTER_MAX_MS: number = 120_000;

export class RelayDirectorMoveNotNewerError extends Error {
  cellUrl: string;
  assignmentEpoch: number;
  currentCellUrl: string;
  currentAssignmentEpoch: number;

  constructor(
    cellUrl: string,
    assignmentEpoch: number,
    currentCellUrl: string,
    currentAssignmentEpoch: number
  ) {
    super('relay director move was not strictly newer');
    this.name = 'RelayDirectorMoveNotNewerError';
    this.cellUrl = cellUrl;
    this.assignmentEpoch = assignmentEpoch;
    this.currentCellUrl = currentCellUrl;
    this.currentAssignmentEpoch = currentAssignmentEpoch;
  }
}

export class RelayDirectorHttpError extends Error {
  status: number;
  retryAfterMs: number | null;

  constructor(status: number, retryAfterMs: number | null) {
    super(`relay director resolve failed (${status})`);
    this.name = 'RelayDirectorHttpError';
    this.status = status;
    this.retryAfterMs = retryAfterMs;
  }
}

export class RelayDirectorResolveTimeoutError extends Error {
  timeoutMs: number;

  constructor(timeoutMs: number) {
    super(`relay director resolve timed out after ${timeoutMs}ms`);
    this.name = 'RelayDirectorResolveTimeoutError';
    this.timeoutMs = timeoutMs;
  }
}

export class RelayHttpResponse {
  status: number = 0;
  headers: Record<string, string> = {};
  bodyText: string = '';
}

export interface RelayHttpClient {
  postJson(url: string, bodyText: string, timeoutMs: number): Promise<RelayHttpResponse>;
}

export class RelayResolveResult {
  endpoint: MobileRelayEndpoint = new MobileRelayEndpoint();
  leaseExpiresAt: number = 0;
}

/** 首次 5 s；一旦超时，后续放宽到 10 s，直到一次成功。 */
export class RelayResolveTimeoutBudget {
  private widened: boolean = false;

  get timeoutMs(): number {
    return this.widened ? 10_000 : 5_000;
  }

  succeeded(): void {
    this.widened = false;
  }

  failed(error: Error | null): void {
    if (error instanceof RelayDirectorResolveTimeoutError) {
      this.widened = true;
    }
  }
}

/**
 * Retry-After（RFC 9110）：delta-seconds 或 HTTP-date；上限 maxMs。
 * null = 服务端未要求 pacing，调用方保留自身退避。
 */
export function parseRetryAfterHeaderMs(
  value: string | null,
  maxMs: number,
  nowMs: number
): number | null {
  if (value === null || value.length === 0) {
    return null;
  }
  const seconds: number = Number(value);
  let delayMs: number;
  if (Number.isFinite(seconds)) {
    delayMs = seconds * 1000;
  } else {
    const parsedDate: number = Date.parse(value);
    delayMs = parsedDate - nowMs;
  }
  if (!Number.isFinite(delayMs) || delayMs <= 0) {
    return null;
  }
  return Math.min(maxMs, Math.ceil(delayMs));
}

function headerValue(headers: Record<string, string>, name: string): string | null {
  const keys: string[] = Object.keys(headers);
  for (let i = 0; i < keys.length; i++) {
    if (keys[i].toLowerCase() === name) {
      return headers[keys[i]];
    }
  }
  return null;
}

class DirectorSocketEvents implements RelaySocketEvents {
  private resolve: (value: PairingRelay) => void;
  private reject: (reason: Error) => void;
  private invite: PairingRelay;
  private socket: RelaySocket;
  private settled: boolean = false;
  private timer: number;

  constructor(
    invite: PairingRelay,
    socket: RelaySocket,
    timer: number,
    resolve: (value: PairingRelay) => void,
    reject: (reason: Error) => void
  ) {
    this.invite = invite;
    this.socket = socket;
    this.timer = timer;
    this.resolve = resolve;
    this.reject = reject;
  }

  opened(): void {
    this.socket.sendText(JSON.stringify({
      type: 'relay-auth',
      v: 1,
      mode: 'connect',
      credential: this.invite.inviteToken
    }));
  }

  text(value: string): void {
    if (this.settled) {
      return;
    }
    const moved = parseRelayMoved(value);
    if (moved === null) {
      this.finish(new Error('invalid relay director move'));
      return;
    }
    if (moved.assignmentEpoch <= this.invite.assignmentEpoch) {
      this.finish(new RelayDirectorMoveNotNewerError(
        moved.cellUrl, moved.assignmentEpoch,
        this.invite.cellUrl, this.invite.assignmentEpoch
      ) as Error);
      return;
    }
    this.settled = true;
    clearTimeout(this.timer);
    this.socket.close();
    const next = new PairingRelay();
    next.v = this.invite.v;
    next.directorUrl = this.invite.directorUrl;
    next.cellUrl = moved.cellUrl;
    next.assignmentEpoch = moved.assignmentEpoch;
    next.relayHostId = this.invite.relayHostId;
    next.inviteToken = this.invite.inviteToken;
    next.inviteExpiresAt = this.invite.inviteExpiresAt;
    next.e2eeFraming = 2;
    this.resolve(next);
  }

  binary(value: ArrayBuffer): void {
    this.finish(new Error('invalid relay director frame'));
  }

  closed(code: number, reason: string): void {
    if (!this.settled) {
      this.finish(new Error(`relay director closed before move: ${code}`));
    }
  }

  error(message: string): void {
    if (!this.settled) {
      this.finish(new Error(`relay director transport error: ${message}`));
    }
  }

  private finish(error: Error): void {
    if (this.settled) {
      return;
    }
    this.settled = true;
    clearTimeout(this.timer);
    this.socket.close();
    this.reject(error);
  }
}

/** 配对期 director 解析；仅接受严格更新的 assignmentEpoch。 */
export function resolveInviteThroughDirector(
  relay: PairingRelay,
  socketFactory: RelaySocketFactory,
  timeoutMs: number = 5_000
): Promise<PairingRelay> {
  const socket: RelaySocket = socketFactory();
  return new Promise<PairingRelay>((resolve: (value: PairingRelay) => void,
    reject: (reason?: Error) => void): void => {
    const timer: number = setTimeout((): void => {
      socket.close();
      reject(new Error('relay director resolution timed out'));
    }, timeoutMs);
    const events = new DirectorSocketEvents(relay, socket, timer, resolve, reject);
    socket.connect(relayConnectWebSocketUrl(relay.directorUrl, relay.relayHostId), events);
  });
}

function parseResolveResponse(
  relay: MobileRelayEndpoint,
  bodyText: string
): RelayResolveResult | null {
  let parsed: Object;
  try {
    parsed = JSON.parse(bodyText) as Object;
  } catch (error) {
    return null;
  }
  if (parsed === null || typeof parsed !== 'object' || Array.isArray(parsed)) {
    return null;
  }
  const record = parsed as Record<string, Object>;
  const keys: string[] = Object.keys(record);
  const expected: string[] = ['v', 'cellUrl', 'assignmentEpoch', 'leaseExpiresAt'];
  if (keys.length !== expected.length) {
    return null;
  }
  for (let i = 0; i < keys.length; i++) {
    if (expected.indexOf(keys[i]) < 0) {
      return null;
    }
  }
  const cellUrl: Object = record['cellUrl'];
  const epoch: Object = record['assignmentEpoch'];
  const lease: Object = record['leaseExpiresAt'];
  if (record['v'] !== 1 || typeof cellUrl !== 'string' || typeof epoch !== 'number' ||
    typeof lease !== 'number' || !isCanonicalHttpsOrigin(cellUrl as string) ||
    !isSafeNonNegativeInteger(epoch as number) || !isSafeNonNegativeInteger(lease as number)) {
    return null;
  }
  if ((epoch as number) < relay.assignmentEpoch) {
    return null;
  }
  const result = new RelayResolveResult();
  result.endpoint = relay;
  if ((epoch as number) > relay.assignmentEpoch) {
    const next = new MobileRelayEndpoint();
    next.v = relay.v;
    next.directorUrl = relay.directorUrl;
    next.cellUrl = cellUrl as string;
    next.assignmentEpoch = epoch as number;
    next.relayHostId = relay.relayHostId;
    next.e2eeFraming = 2;
    result.endpoint = next;
  }
  result.leaseExpiresAt = lease as number;
  return result;
}

/** 恢复期 HTTPS director 解析；调用方负责提供已授权的 relay 与 resumeToken。 */
export async function resolveResumeEndpoint(
  relay: MobileRelayEndpoint,
  resumeToken: string,
  http: RelayHttpClient,
  budget: RelayResolveTimeoutBudget
): Promise<RelayResolveResult> {
  const timeoutMs: number = budget.timeoutMs;
  let response: RelayHttpResponse;
  try {
    response = await http.postJson(
      relay.directorUrl + '/v1/resolve',
      JSON.stringify({ v: 1, relayHostId: relay.relayHostId, resumeToken }),
      timeoutMs
    );
  } catch (error) {
    const failure: Error = error as Error;
    budget.failed(failure as Error);
    if (failure instanceof RelayDirectorResolveTimeoutError) {
      throw failure;
    }
    throw failure;
  }
  if (response.status < 200 || response.status >= 300) {
    const retryAfter: number | null = parseRetryAfterHeaderMs(
      headerValue(response.headers, 'retry-after'),
      RELAY_RETRY_AFTER_MAX_MS,
      Date.now()
    );
    const failure = new RelayDirectorHttpError(response.status, retryAfter);
    budget.failed(failure as Error);
    throw failure;
  }
  const declaredLength: number = Number(headerValue(response.headers, 'content-length') ?? '0');
  if (Number.isFinite(declaredLength) && declaredLength > RELAY_DIRECTOR_RESPONSE_MAX_BYTES) {
    budget.failed(null);
    throw new Error('relay director resolve response too large');
  }
  if (utf8Encode(response.bodyText).length > RELAY_DIRECTOR_RESPONSE_MAX_BYTES) {
    budget.failed(null);
    throw new Error('relay director resolve response too large');
  }
  const result: RelayResolveResult | null = parseResolveResponse(relay, response.bodyText);
  if (result === null) {
    budget.failed(null);
    throw new Error('invalid relay director resolve response');
  }
  budget.succeeded();
  return result;
}

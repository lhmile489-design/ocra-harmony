/**
 * 通知投递策略（M5-02）：事件解析、过滤、去重/冷却、本地通知 ID 与路由参数。
 * 纯逻辑，不依赖系统 Kit，便于本地单测。
 */
import { AppI18n } from '../i18n/AppI18n';

export const NOTIFICATION_COOLDOWN_MS: number = 5_000;
const MAX_COOLDOWN_KEYS: number = 50;
const MAX_SEEN_IDS: number = 200;

export class NotificationDeliveryPreferences {
  onlyWhenDesktopAway: boolean = true;
  onlyWhenAgentNeedsInput: boolean = false;
  sound: boolean = true;
  suppressWhileViewing: boolean = true;

  static defaults(): NotificationDeliveryPreferences {
    return new NotificationDeliveryPreferences();
  }
}

export class NotificationEvent {
  hostId: string = '';
  source: string = '';
  agentState?: string;
  title: string = '';
  body: string = '';
  worktreeId?: string;
  paneKey?: string;
  executionHost?: string;
  notificationId?: string;
  notificationEpoch?: string;
  notificationSeq?: number;
  desktopAllowed?: boolean;
  desktopAway?: boolean;
  attentionKey?: string;
  emittedAt?: number;
}

export class NotificationDismiss {
  hostId: string = '';
  notificationId: string = '';
  notificationEpoch?: string;
  notificationSeq?: number;
}

export class NotificationRoute {
  hostId: string = '';
  worktreeId: string = '';
  paneKey?: string;
  executionHost?: string;
}

export class NotificationWatermark {
  epoch: string = '';
  seq: number = 0;
}

function asRecord(value: Object): Record<string, Object> | null {
  if (value === null || typeof value !== 'object' || Array.isArray(value)) {
    return null;
  }
  return value as Record<string, Object>;
}

function readString(record: Record<string, Object>, key: string): string | undefined {
  const value: Object = record[key];
  return typeof value === 'string' ? value as string : undefined;
}

function readNumber(record: Record<string, Object>, key: string): number | undefined {
  const value: Object = record[key];
  return typeof value === 'number' && Number.isFinite(value as number)
    ? value as number
    : undefined;
}

function readBoolean(record: Record<string, Object>, key: string): boolean | undefined {
  const value: Object = record[key];
  return typeof value === 'boolean' ? value as boolean : undefined;
}

export function parseNotificationDeliveryPreferences(
  raw: string | null
): NotificationDeliveryPreferences {
  const prefs = NotificationDeliveryPreferences.defaults();
  if (raw === null || raw.length === 0) {
    return prefs;
  }
  let parsed: Object;
  try {
    parsed = JSON.parse(raw) as Object;
  } catch (error) {
    return prefs;
  }
  const record: Record<string, Object> | null = asRecord(parsed);
  if (record === null) {
    return prefs;
  }
  const away: boolean | undefined = readBoolean(record, 'onlyWhenDesktopAway');
  const needs: boolean | undefined = readBoolean(record, 'onlyWhenAgentNeedsInput');
  const sound: boolean | undefined = readBoolean(record, 'sound');
  const suppress: boolean | undefined = readBoolean(record, 'suppressWhileViewing');
  if (away !== undefined) {
    prefs.onlyWhenDesktopAway = away;
  }
  if (needs !== undefined) {
    prefs.onlyWhenAgentNeedsInput = needs;
  }
  if (sound !== undefined) {
    prefs.sound = sound;
  }
  if (suppress !== undefined) {
    prefs.suppressWhileViewing = suppress;
  }
  return prefs;
}

export function serializeNotificationDeliveryPreferences(
  prefs: NotificationDeliveryPreferences
): string {
  const record: Record<string, Object> = {};
  record['onlyWhenDesktopAway'] = prefs.onlyWhenDesktopAway;
  record['onlyWhenAgentNeedsInput'] = prefs.onlyWhenAgentNeedsInput;
  record['sound'] = prefs.sound;
  record['suppressWhileViewing'] = prefs.suppressWhileViewing;
  return JSON.stringify(record);
}

export function parseNotificationEvent(result: Object, hostId: string): NotificationEvent | null {
  const record: Record<string, Object> | null = asRecord(result);
  if (record === null || readString(record, 'type') !== 'notification') {
    return null;
  }
  const source: string | undefined = readString(record, 'source');
  const title: string | undefined = readString(record, 'title');
  const body: string | undefined = readString(record, 'body');
  if (source === undefined || title === undefined || body === undefined) {
    return null;
  }
  if (source !== 'agent-task-complete' && source !== 'terminal-bell' &&
    source !== 'test' && source !== 'plugin') {
    return null;
  }
  const event = new NotificationEvent();
  event.hostId = hostId;
  event.source = source;
  event.title = title;
  event.body = body;
  event.agentState = readString(record, 'agentState');
  event.worktreeId = readString(record, 'worktreeId');
  event.paneKey = readString(record, 'paneKey');
  event.executionHost = readString(record, 'executionHost');
  event.notificationId = readString(record, 'notificationId');
  event.notificationEpoch = readString(record, 'notificationEpoch');
  event.notificationSeq = readNumber(record, 'notificationSeq');
  event.desktopAllowed = readBoolean(record, 'desktopAllowed');
  event.desktopAway = readBoolean(record, 'desktopAway');
  event.attentionKey = readString(record, 'attentionKey');
  event.emittedAt = readNumber(record, 'emittedAt');
  return event;
}

export function parseNotificationDismiss(
  result: Object,
  hostId: string
): NotificationDismiss | null {
  const record: Record<string, Object> | null = asRecord(result);
  if (record === null || readString(record, 'type') !== 'dismiss') {
    return null;
  }
  const notificationId: string | undefined = readString(record, 'notificationId');
  if (notificationId === undefined || notificationId.length === 0) {
    return null;
  }
  const dismiss = new NotificationDismiss();
  dismiss.hostId = hostId;
  dismiss.notificationId = notificationId;
  dismiss.notificationEpoch = readString(record, 'notificationEpoch');
  dismiss.notificationSeq = readNumber(record, 'notificationSeq');
  return dismiss;
}

/** 与 Android allowsMobilePushDelivery 对齐；fallback 模式无 desktopAway 信号。 */
export function allowsNotification(
  event: NotificationEvent,
  prefs: NotificationDeliveryPreferences,
  viewingHostId: string,
  viewingWorktreeId: string,
  supportsDesktopAway: boolean
): boolean {
  if (event.desktopAllowed === false) {
    return false;
  }
  if (prefs.onlyWhenDesktopAway && supportsDesktopAway && event.desktopAway === false) {
    return false;
  }
  if (prefs.onlyWhenAgentNeedsInput && event.source === 'agent-task-complete' &&
    event.agentState !== 'needs-input') {
    return false;
  }
  if (prefs.suppressWhileViewing && viewingHostId.length > 0 &&
    viewingHostId === event.hostId && viewingWorktreeId.length > 0 &&
    event.worktreeId !== undefined && viewingWorktreeId === event.worktreeId) {
    return false;
  }
  return true;
}

function cooldownActive(last: number | undefined, now: number): boolean {
  return last !== undefined && Math.abs(now - last) < NOTIFICATION_COOLDOWN_MS;
}

function pruneMap(map: Map<string, number>, limit: number, now: number): void {
  if (map.size <= limit) {
    return;
  }
  const stale: string[] = [];
  map.forEach((ts: number, key: string): void => {
    if (!cooldownActive(ts, now)) {
      stale.push(key);
    }
  });
  for (let i = 0; i < stale.length; i++) {
    map.delete(stale[i]);
  }
  while (map.size > limit) {
    const first: string | undefined = map.keys().next().value;
    if (first === undefined) {
      break;
    }
    map.delete(first);
  }
}

export class NotificationDedupe {
  private seen: Map<string, number> = new Map<string, number>();
  private cooldown: Map<string, number> = new Map<string, number>();

  /** true = 可以投递；重复事件或 5 s 内同一工作区返回 false。 */
  accept(event: NotificationEvent, now: number): boolean {
    const key: string = notificationCooldownKey(event);
    if (cooldownActive(this.cooldown.get(key), now)) {
      return false;
    }
    const identity: string = notificationIdentity(event);
    if (identity.length > 0) {
      if (this.seen.has(identity)) {
        return false;
      }
      this.seen.set(identity, now);
      while (this.seen.size > MAX_SEEN_IDS) {
        const first: string | undefined = this.seen.keys().next().value;
        if (first === undefined) {
          break;
        }
        this.seen.delete(first);
      }
    }
    this.cooldown.set(key, now);
    pruneMap(this.cooldown, MAX_COOLDOWN_KEYS, now);
    return true;
  }

  reset(): void {
    this.seen.clear();
    this.cooldown.clear();
  }
}

export function notificationIdentity(event: NotificationEvent): string {
  if (event.notificationId !== undefined && event.notificationId.length > 0) {
    return event.notificationId;
  }
  if (event.notificationEpoch !== undefined && event.notificationEpoch.length > 0 &&
    event.notificationSeq !== undefined) {
    return `${event.notificationEpoch}:${event.notificationSeq}`;
  }
  return '';
}

export function notificationCooldownKey(event: NotificationEvent): string {
  if (event.attentionKey !== undefined && event.attentionKey.length > 0) {
    return event.attentionKey;
  }
  if (event.worktreeId !== undefined && event.worktreeId.length > 0) {
    return event.worktreeId;
  }
  return 'global';
}

/** FNV-1a 31 位稳定 ID；用于 NotificationRequest.id 与 dismiss 取消。 */
export function notificationLocalId(key: string): number {
  let hash: number = 0x811c9dc5;
  for (let i = 0; i < key.length; i++) {
    hash ^= key.charCodeAt(i);
    hash = (hash * 0x01000193) >>> 0;
  }
  const id: number = hash & 0x7fffffff;
  return id === 0 ? 1 : id;
}

export function localIdForEvent(event: NotificationEvent): number {
  const identity: string = notificationIdentity(event);
  if (identity.length > 0) {
    return notificationLocalId(identity);
  }
  return notificationLocalId(`${event.hostId}:${event.worktreeId ?? ''}:${event.source}`);
}

export function localIdForDismiss(dismiss: NotificationDismiss): number {
  if (dismiss.notificationEpoch !== undefined && dismiss.notificationEpoch.length > 0 &&
    dismiss.notificationSeq !== undefined) {
    return notificationLocalId(`${dismiss.notificationEpoch}:${dismiss.notificationSeq}`);
  }
  return notificationLocalId(dismiss.notificationId);
}

export function parseNotificationRoute(parameters: Record<string, Object>): NotificationRoute | null {
  const marker: Object = parameters['orcaNotification'];
  if (marker !== true && marker !== 'true') {
    return null;
  }
  const hostId: string | undefined = readString(parameters, 'hostId');
  const worktreeId: string | undefined = readString(parameters, 'worktreeId');
  if (hostId === undefined || hostId.length === 0 ||
    worktreeId === undefined || worktreeId.length === 0) {
    return null;
  }
  const route = new NotificationRoute();
  route.hostId = hostId;
  route.worktreeId = worktreeId;
  route.paneKey = readString(parameters, 'paneKey');
  route.executionHost = readString(parameters, 'executionHost');
  return route;
}

export function notificationTitleForTrigger(kind: string, name: string): string {
  return kind === 'needs-input'
    ? AppI18n.text('notif_needs_title').replace('%s', name)
    : AppI18n.text('notif_finished_title').replace('%s', name);
}

export function notificationBodyForTrigger(kind: string): string {
  return kind === 'needs-input'
    ? AppI18n.text('notif_needs_body')
    : AppI18n.text('notif_finished_body');
}

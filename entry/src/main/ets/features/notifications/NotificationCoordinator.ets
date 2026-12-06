/**
 * 通知协调器（M5-02）：桌面通知流优先，旧宿主降级为 WorktreeStore 状态边沿；
 * 过滤/去重/抑制/角标/点击路由，不依赖远程推送。
 */
import { AppI18n } from '../../core/i18n/AppI18n';
import {
  NotificationDedupe,
  NotificationDeliveryPreferences,
  NotificationDismiss,
  NotificationEvent,
  NotificationRoute,
  NotificationWatermark,
  allowsNotification,
  localIdForDismiss,
  localIdForEvent,
  notificationBodyForTrigger,
  notificationLocalId,
  notificationTitleForTrigger,
  parseNotificationDismiss,
  parseNotificationEvent
} from '../../core/notifications/NotificationPolicy';
import {
  NotificationConsent,
  NotificationPreferences
} from '../../core/notifications/NotificationPreferences';
import {
  cancelLocalNotification,
  isNotificationEnabled,
  publishLocalNotification,
  setAppBadge
} from '../../core/notifications/LocalNotifications';
import { RpcResponse } from '../../core/transport/rpc-envelope';
import { LogicalRpcClient } from '../../core/transport/logical-rpc-client';
import { KeyValueStore } from '../../core/store/KeyValueStore';
import {
  HostConnectionManager,
  HostConnectionSnapshot,
  HostConnectionState
} from '../hosts/HostConnectionManager';
import { WorktreeStore } from '../worktrees/WorktreeStore';
import { WorktreeRow, agentNeedsYou } from '../worktrees/WorktreeModels';
import { NotificationTrigger, StateEdgeDetector } from './StateEdgeDetector';

const STREAM_TIMEOUT_MS: number = 5_000;
const MISSED_TIMEOUT_MS: number = 5_000;
const MAX_DELIVERED_IDS: number = 50;
const TEST_NOTIFICATION_ID: number = 1_001;

class HostStreamState {
  client: LogicalRpcClient;
  subscriptionId: string;

  constructor(client: LogicalRpcClient, subscriptionId: string) {
    this.client = client;
    this.subscriptionId = subscriptionId;
  }
}

class GetMissedSinceParams {
  lastSeenSeq: number = 0;
  epoch?: string;
  includeDesktopSuppressed: boolean = true;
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

function clip(value: string, maxLength: number): string {
  const normalized: string = value.replace(/\s+/g, ' ').trim();
  return normalized.length <= maxLength ? normalized : `${normalized.substring(0, maxLength - 1)}…`;
}

export class NotificationCoordinator {
  private connections: HostConnectionManager;
  private worktrees: WorktreeStore;
  private prefs: NotificationPreferences;
  private bundleName: string;
  private now: () => number;
  private dedupe: NotificationDedupe = new NotificationDedupe();
  private detector: StateEdgeDetector = new StateEdgeDetector();
  private streams: Map<string, HostStreamState> = new Map<string, HostStreamState>();
  private unsupported: Set<string> = new Set<string>();
  private delivered: Map<string, number[]> = new Map<string, number[]>();
  private connectionListener: (() => void) | null = null;
  private worktreeListener: (() => void) | null = null;
  private consent: NotificationConsent = NotificationConsent.UNSET;
  private delivery: NotificationDeliveryPreferences = NotificationDeliveryPreferences.defaults();
  private permissionGranted: boolean = false;
  private active: boolean = false;
  private started: boolean = false;
  private viewingHostId: string = '';
  private viewingWorktreeId: string = '';
  private lastBadge: number = -1;

  constructor(
    connections: HostConnectionManager,
    worktrees: WorktreeStore,
    kv: KeyValueStore,
    bundleName: string,
    now: () => number = (): number => Date.now()
  ) {
    this.connections = connections;
    this.worktrees = worktrees;
    this.prefs = new NotificationPreferences(kv);
    this.bundleName = bundleName;
    this.now = now;
  }

  start(): void {
    if (this.started) {
      return;
    }
    this.started = true;
    this.connectionListener = (): void => {
      this.onConnectionsChanged();
    };
    this.connections.subscribe(this.connectionListener);
    this.worktreeListener = (): void => {
      this.onWorktreesChanged();
    };
    this.worktrees.subscribe(this.worktreeListener);
    this.refreshPreferences().catch((): void => {});
  }

  stop(): void {
    if (!this.started) {
      return;
    }
    this.started = false;
    if (this.connectionListener !== null) {
      this.connections.unsubscribe(this.connectionListener);
      this.connectionListener = null;
    }
    if (this.worktreeListener !== null) {
      this.worktrees.unsubscribe(this.worktreeListener);
      this.worktreeListener = null;
    }
    this.dropAllStreams();
  }

  /** 设置页/引导保存偏好或系统权限变化后调用。 */
  async refreshPreferences(): Promise<void> {
    this.consent = await this.prefs.loadConsent();
    this.delivery = await this.prefs.loadDelivery();
    this.permissionGranted = await isNotificationEnabled();
    this.active = this.consent === NotificationConsent.ENABLED && this.permissionGranted;
    if (!this.active) {
      this.dropAllStreams();
      this.lastBadge = 0;
      await setAppBadge(0);
      return;
    }
    this.onConnectionsChanged();
    this.onWorktreesChanged();
    await this.updateBadge();
  }

  isActive(): boolean {
    return this.active;
  }

  supportsDesktopAway(): boolean {
    return this.streams.size > 0;
  }

  setViewing(hostId: string, worktreeId: string): void {
    this.viewingHostId = hostId;
    this.viewingWorktreeId = worktreeId;
  }

  clearViewing(hostId: string, worktreeId: string): void {
    if (this.viewingHostId === hostId && this.viewingWorktreeId === worktreeId) {
      this.viewingHostId = '';
      this.viewingWorktreeId = '';
    }
  }

  async publishTestNotification(): Promise<void> {
    const route = new NotificationRoute();
    route.hostId = '';
    route.worktreeId = '';
    await publishLocalNotification(
      this.bundleName,
      TEST_NOTIFICATION_ID,
      AppI18n.text('notif_test_title'),
      AppI18n.text('notif_test_body'),
      route,
      this.delivery.sound
    );
  }

  async onHostRemoved(hostId: string): Promise<void> {
    this.dropStream(hostId);
    this.unsupported.delete(hostId);
    this.detector.resetHost(hostId);
    const ids: number[] = await this.prefs.loadDeliveredIds(hostId);
    for (let i = 0; i < ids.length; i++) {
      await cancelLocalNotification(ids[i]);
    }
    this.delivered.delete(hostId);
    await this.prefs.clearDeliveredIds(hostId);
    await this.prefs.clearWatermark(hostId);
    await this.updateBadge();
  }

  private onConnectionsChanged(): void {
    if (!this.active) {
      return;
    }
    const snapshots: HostConnectionSnapshot[] = this.connections.getSnapshots();
    for (let i = 0; i < snapshots.length; i++) {
      const snapshot: HostConnectionSnapshot = snapshots[i];
      if (snapshot.state === HostConnectionState.ONLINE) {
        this.ensureStream(snapshot.hostId);
      } else if (snapshot.state === HostConnectionState.OFFLINE ||
        snapshot.state === HostConnectionState.AUTH_FAILED) {
        this.detector.resetHost(snapshot.hostId);
      }
    }
  }

  private ensureStream(hostId: string): void {
    if (this.unsupported.has(hostId)) {
      return;
    }
    const client: LogicalRpcClient | null = this.connections.getClient(hostId);
    if (client === null) {
      return;
    }
    const existing: HostStreamState | undefined = this.streams.get(hostId);
    if (existing !== undefined && existing.client === client) {
      return;
    }
    if (existing !== undefined) {
      try {
        existing.client.unsubscribe(existing.subscriptionId);
      } catch (error) {
        // 旧逻辑客户端可能已关闭。
      }
      this.streams.delete(hostId);
    }
    try {
      const params: Record<string, Object> = {};
      params['includeDesktopSuppressed'] = true;
      const subscriptionId: string = client.subscribe(
        'notifications.subscribe',
        params,
        (response: RpcResponse): void => {
          this.handleStreamResponse(hostId, response);
        },
        (error: Error): void => {
          this.handleStreamError(hostId, error);
        },
        STREAM_TIMEOUT_MS
      );
      this.streams.set(hostId, new HostStreamState(client, subscriptionId));
    } catch (error) {
      if (client.isConnected()) {
        this.markUnsupported(hostId);
      }
    }
  }

  private handleStreamResponse(hostId: string, response: RpcResponse): void {
    if (!response.ok) {
      const code: string = response.error === undefined ? '' : response.error.code;
      if (code === 'method_not_found' || code === 'forbidden' ||
        code === 'method_not_supported') {
        this.markUnsupported(hostId);
      } else {
        this.dropStream(hostId);
      }
      return;
    }
    if (response.result === undefined) {
      return;
    }
    const record: Record<string, Object> | null = asRecord(response.result as Object);
    if (record === null) {
      return;
    }
    const type: string | undefined = readString(record, 'type');
    if (type === 'ready') {
      this.handleReady(hostId, record).catch((): void => {});
      return;
    }
    if (type === 'notification') {
      const event: NotificationEvent | null =
        parseNotificationEvent(response.result as Object, hostId);
      if (event !== null) {
        this.present(event).catch((): void => {});
      }
      return;
    }
    if (type === 'dismiss') {
      const dismiss = parseNotificationDismiss(response.result as Object, hostId);
      if (dismiss !== null) {
        this.dismiss(dismiss).catch((): void => {});
      }
      return;
    }
    if (type === 'end') {
      this.dropStream(hostId);
    }
  }

  private handleStreamError(hostId: string, error: Error): void {
    const message: string = error.message.toLowerCase();
    if (message.indexOf('method_not_found') >= 0 || message.indexOf('forbidden') >= 0 ||
      message.indexOf('not supported') >= 0) {
      this.markUnsupported(hostId);
      return;
    }
    this.dropStream(hostId);
  }

  private markUnsupported(hostId: string): void {
    this.unsupported.add(hostId);
    this.dropStream(hostId);
    this.detector.resetHost(hostId);
  }

  private dropStream(hostId: string): void {
    const state: HostStreamState | undefined = this.streams.get(hostId);
    if (state === undefined) {
      return;
    }
    this.streams.delete(hostId);
    try {
      state.client.unsubscribe(state.subscriptionId);
    } catch (error) {
      // 逻辑客户端已关闭。
    }
  }

  private dropAllStreams(): void {
    const hostIds: string[] = [];
    this.streams.forEach((state: HostStreamState, hostId: string): void => {
      hostIds.push(hostId);
    });
    for (let i = 0; i < hostIds.length; i++) {
      this.dropStream(hostIds[i]);
    }
  }

  private async handleReady(hostId: string, record: Record<string, Object>): Promise<void> {
    const epoch: string | undefined = readString(record, 'epoch');
    if (epoch === undefined || epoch.length === 0) {
      return;
    }
    const watermark: NotificationWatermark | null = await this.prefs.loadWatermark(hostId);
    if (watermark === null || watermark.epoch !== epoch) {
      const next = new NotificationWatermark();
      next.epoch = epoch;
      next.seq = 0;
      await this.prefs.saveWatermark(hostId, next);
      return;
    }
    const client: LogicalRpcClient | null = this.connections.getClient(hostId);
    if (client === null) {
      return;
    }
    const params = new GetMissedSinceParams();
    params.lastSeenSeq = watermark.seq;
    params.epoch = epoch;
    params.includeDesktopSuppressed = true;
    let response: RpcResponse;
    try {
      response = await client.request('notifications.getMissedSince', params, MISSED_TIMEOUT_MS);
    } catch (error) {
      return;
    }
    if (!response.ok || response.result === undefined) {
      return;
    }
    const result: Record<string, Object> | null = asRecord(response.result as Object);
    if (result === null) {
      return;
    }
    const notificationsValue: Object = result['notifications'];
    let maxSeq: number = watermark.seq;
    if (Array.isArray(notificationsValue)) {
      const items: Object[] = notificationsValue as Object[];
      for (let i = 0; i < items.length; i++) {
        const item: Record<string, Object> | null = asRecord(items[i]);
        if (item === null) {
          continue;
        }
        const seq: number | undefined = readNumber(item, 'notificationSeq');
        if (seq !== undefined && seq > maxSeq) {
          maxSeq = seq;
        }
      }
    }
    const dismissedValue: Object = result['dismissedPushes'];
    if (Array.isArray(dismissedValue)) {
      const dismissed: Object[] = dismissedValue as Object[];
      for (let i = 0; i < dismissed.length; i++) {
        const item: Record<string, Object> | null = asRecord(dismissed[i]);
        if (item === null) {
          continue;
        }
        const notificationId: string | undefined = readString(item, 'notificationId');
        const itemEpoch: string | undefined = readString(item, 'notificationEpoch');
        const itemSeq: number | undefined = readNumber(item, 'notificationSeq');
        let localId: number;
        if (itemEpoch !== undefined && itemSeq !== undefined) {
          localId = notificationLocalId(`${itemEpoch}:${itemSeq}`);
        } else if (notificationId !== undefined) {
          localId = notificationLocalId(notificationId);
        } else {
          continue;
        }
        await cancelLocalNotification(localId);
      }
    }
    const next = new NotificationWatermark();
    next.epoch = epoch;
    next.seq = maxSeq;
    await this.prefs.saveWatermark(hostId, next);
  }

  private async present(event: NotificationEvent): Promise<void> {
    if (!this.active) {
      return;
    }
    if (!allowsNotification(
      event, this.delivery, this.viewingHostId, this.viewingWorktreeId, true)) {
      return;
    }
    if (!this.dedupe.accept(event, this.now())) {
      return;
    }
    const route = new NotificationRoute();
    route.hostId = event.hostId;
    route.worktreeId = event.worktreeId === undefined ? '' : event.worktreeId;
    route.paneKey = event.paneKey;
    route.executionHost = event.executionHost;
    const id: number = localIdForEvent(event);
    try {
      await publishLocalNotification(
        this.bundleName,
        id,
        clip(event.title, 80),
        clip(event.body, 180),
        route,
        this.delivery.sound
      );
      await this.rememberDelivered(event.hostId, id);
      await this.updateWatermark(event);
      await this.updateBadge();
    } catch (error) {
      // 通知失败不阻断连接/会话。
    }
  }

  private async dismiss(dismiss: NotificationDismiss): Promise<void> {
    const id: number = localIdForDismiss(dismiss);
    await cancelLocalNotification(id);
    await this.forgetDelivered(dismiss.hostId, id);
    await this.updateBadge();
  }

  private onWorktreesChanged(): void {
    if (!this.active) {
      return;
    }
    const snapshots: HostConnectionSnapshot[] = this.connections.getSnapshots();
    for (let i = 0; i < snapshots.length; i++) {
      const snapshot: HostConnectionSnapshot = snapshots[i];
      if (snapshot.state !== HostConnectionState.ONLINE) {
        this.detector.resetHost(snapshot.hostId);
        continue;
      }
      if (!this.unsupported.has(snapshot.hostId)) {
        continue;
      }
      const rows: WorktreeRow[] = this.worktrees.getRows(snapshot.hostId);
      const triggers: NotificationTrigger[] = this.detector.update(snapshot.hostId, rows);
      for (let j = 0; j < triggers.length; j++) {
        this.presentFallback(triggers[j]).catch((): void => {});
      }
    }
    this.updateBadge().catch((): void => {});
  }

  private async presentFallback(trigger: NotificationTrigger): Promise<void> {
    if (!this.active) {
      return;
    }
    const event = new NotificationEvent();
    event.hostId = trigger.hostId;
    event.source = 'agent-task-complete';
    event.agentState = trigger.kind === 'needs-input' ? 'needs-input' : 'finished';
    event.title = notificationTitleForTrigger(trigger.kind, trigger.worktreeName);
    event.body = notificationBodyForTrigger(trigger.kind);
    event.worktreeId = trigger.worktreeId;
    event.paneKey = trigger.paneKey;
    if (!allowsNotification(
      event, this.delivery, this.viewingHostId, this.viewingWorktreeId, false)) {
      return;
    }
    if (!this.dedupe.accept(event, this.now())) {
      return;
    }
    const route = new NotificationRoute();
    route.hostId = trigger.hostId;
    route.worktreeId = trigger.worktreeId;
    route.paneKey = trigger.paneKey;
    const id: number = notificationLocalId(
      `${trigger.hostId}:${trigger.worktreeId}:${trigger.paneKey}:${trigger.kind}`);
    try {
      await publishLocalNotification(
        this.bundleName,
        id,
        clip(event.title, 80),
        clip(event.body, 180),
        route,
        this.delivery.sound
      );
      await this.rememberDelivered(trigger.hostId, id);
      await this.updateBadge();
    } catch (error) {
      // 通知失败不阻断。
    }
  }

  private async updateWatermark(event: NotificationEvent): Promise<void> {
    if (event.notificationEpoch === undefined || event.notificationSeq === undefined) {
      return;
    }
    const watermark = new NotificationWatermark();
    watermark.epoch = event.notificationEpoch;
    watermark.seq = event.notificationSeq;
    await this.prefs.saveWatermark(event.hostId, watermark);
  }

  private async rememberDelivered(hostId: string, id: number): Promise<void> {
    let loaded: number[] | undefined = this.delivered.get(hostId);
    if (loaded === undefined) {
      loaded = await this.prefs.loadDeliveredIds(hostId);
    }
    const ids: number[] = loaded;
    if (ids.indexOf(id) >= 0) {
      return;
    }
    ids.push(id);
    while (ids.length > MAX_DELIVERED_IDS) {
      ids.shift();
    }
    this.delivered.set(hostId, ids);
    await this.prefs.saveDeliveredIds(hostId, ids);
  }

  private async forgetDelivered(hostId: string, id: number): Promise<void> {
    let loaded: number[] | undefined = this.delivered.get(hostId);
    if (loaded === undefined) {
      loaded = await this.prefs.loadDeliveredIds(hostId);
    }
    const ids: number[] = loaded;
    const next: number[] = [];
    for (let i = 0; i < ids.length; i++) {
      if (ids[i] !== id) {
        next.push(ids[i]);
      }
    }
    this.delivered.set(hostId, next);
    await this.prefs.saveDeliveredIds(hostId, next);
  }

  private async updateBadge(): Promise<void> {
    if (!this.active) {
      if (this.lastBadge !== 0) {
        this.lastBadge = 0;
        await setAppBadge(0);
      }
      return;
    }
    const rows: WorktreeRow[] = this.worktrees.getAllRows();
    let count: number = 0;
    for (let i = 0; i < rows.length; i++) {
      for (let j = 0; j < rows[i].agents.length; j++) {
        if (agentNeedsYou(rows[i].agents[j])) {
          count += 1;
        }
      }
    }
    if (count === this.lastBadge) {
      return;
    }
    this.lastBadge = count;
    await setAppBadge(count);
  }
}

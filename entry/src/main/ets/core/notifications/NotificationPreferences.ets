/**
 * 通知偏好与 watermark（M5-02）。
 * 键与默认值见 docs/数据库设计.md §3.3；不存 Push Token。
 */
import { KeyValueStore } from '../store/KeyValueStore';
import {
  NotificationDeliveryPreferences,
  NotificationWatermark,
  parseNotificationDeliveryPreferences,
  serializeNotificationDeliveryPreferences
} from './NotificationPolicy';

export const NOTIFICATION_CONSENT_KEY: string = 'orca:pushNotificationsEnabled';
export const NOTIFICATION_DELIVERY_KEY: string = 'orca:notificationDeliveryPreferences';
export const NOTIFICATION_WATERMARK_PREFIX: string = 'orca:notificationWatermark.v1.';
export const NOTIFICATION_DELIVERED_PREFIX: string = 'orca:notificationDelivered.v1.';

export enum NotificationConsent {
  UNSET = 'unset',
  ENABLED = 'enabled',
  DISABLED = 'disabled'
}

export function parseNotificationConsent(raw: string | null): NotificationConsent {
  if (raw === 'enabled') {
    return NotificationConsent.ENABLED;
  }
  if (raw === 'disabled') {
    return NotificationConsent.DISABLED;
  }
  return NotificationConsent.UNSET;
}

export class NotificationPreferences {
  private kv: KeyValueStore;

  constructor(kv: KeyValueStore) {
    this.kv = kv;
  }

  async loadConsent(): Promise<NotificationConsent> {
    try {
      return parseNotificationConsent(await this.kv.getString(NOTIFICATION_CONSENT_KEY));
    } catch (error) {
      return NotificationConsent.UNSET;
    }
  }

  saveConsent(consent: NotificationConsent): Promise<void> {
    return this.kv.putString(NOTIFICATION_CONSENT_KEY, consent);
  }

  async loadDelivery(): Promise<NotificationDeliveryPreferences> {
    try {
      return parseNotificationDeliveryPreferences(
        await this.kv.getString(NOTIFICATION_DELIVERY_KEY));
    } catch (error) {
      return NotificationDeliveryPreferences.defaults();
    }
  }

  saveDelivery(prefs: NotificationDeliveryPreferences): Promise<void> {
    return this.kv.putString(
      NOTIFICATION_DELIVERY_KEY, serializeNotificationDeliveryPreferences(prefs));
  }

  async loadWatermark(hostId: string): Promise<NotificationWatermark | null> {
    let raw: string | null;
    try {
      raw = await this.kv.getString(this.watermarkKey(hostId));
    } catch (error) {
      return null;
    }
    if (raw === null || raw.length === 0) {
      return null;
    }
    let parsed: Object;
    try {
      parsed = JSON.parse(raw) as Object;
    } catch (error) {
      return null;
    }
    if (parsed === null || typeof parsed !== 'object' || Array.isArray(parsed)) {
      return null;
    }
    const record = parsed as Record<string, Object>;
    const epoch: Object = record['epoch'];
    const seq: Object = record['seq'];
    if (typeof epoch !== 'string' || typeof seq !== 'number' ||
      !Number.isSafeInteger(seq as number) || (seq as number) < 0) {
      return null;
    }
    const watermark = new NotificationWatermark();
    watermark.epoch = epoch as string;
    watermark.seq = seq as number;
    return watermark;
  }

  saveWatermark(hostId: string, watermark: NotificationWatermark): Promise<void> {
    const record: Record<string, Object> = {};
    record['v'] = 1;
    record['epoch'] = watermark.epoch;
    record['seq'] = watermark.seq;
    return this.kv.putString(this.watermarkKey(hostId), JSON.stringify(record));
  }

  async clearWatermark(hostId: string): Promise<void> {
    try {
      await this.kv.deleteKey(this.watermarkKey(hostId));
    } catch (error) {
      // 移除主机不因 watermark 删除失败回滚。
    }
  }

  async loadDeliveredIds(hostId: string): Promise<number[]> {
    let raw: string | null;
    try {
      raw = await this.kv.getString(this.deliveredKey(hostId));
    } catch (error) {
      return [];
    }
    if (raw === null || raw.length === 0) {
      return [];
    }
    let parsed: Object;
    try {
      parsed = JSON.parse(raw) as Object;
    } catch (error) {
      return [];
    }
    let items: Object[] = [];
    if (Array.isArray(parsed)) {
      items = parsed as Object[];
    } else {
      const record = parsed as Record<string, Object>;
      const values: Object = record['ids'];
      if (!Array.isArray(values)) {
        return [];
      }
      items = values as Object[];
    }
    const ids: number[] = [];
    for (let i = 0; i < items.length; i++) {
      const value: Object = items[i];
      if (typeof value === 'number' && Number.isSafeInteger(value as number) &&
        (value as number) > 0) {
        ids.push(value as number);
      }
    }
    return ids;
  }

  saveDeliveredIds(hostId: string, ids: number[]): Promise<void> {
    const record: Record<string, Object> = {};
    record['v'] = 1;
    record['ids'] = ids;
    return this.kv.putString(this.deliveredKey(hostId), JSON.stringify(record));
  }

  async clearDeliveredIds(hostId: string): Promise<void> {
    try {
      await this.kv.deleteKey(this.deliveredKey(hostId));
    } catch (error) {
      // 移除主机不因映射删除失败回滚。
    }
  }

  private watermarkKey(hostId: string): string {
    return `${NOTIFICATION_WATERMARK_PREFIX}${hostId}`;
  }

  private deliveredKey(hostId: string): string {
    return `${NOTIFICATION_DELIVERED_PREFIX}${hostId}`;
  }
}

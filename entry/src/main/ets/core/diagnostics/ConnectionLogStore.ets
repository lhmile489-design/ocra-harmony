/**
 * M3-05 脱敏连接日志：每主机/应用最多 200 条，落盘前脱敏。
 */
import { common } from '@kit.AbilityKit';
import { PreferencesKeyValueStore } from '../store/PreferencesKeyValueStore';

export type ConnectionLogLevel = 'info' | 'success' | 'warn' | 'error';

export class ConnectionLogEntry {
  id: string = '';
  ts: number = 0;
  level: ConnectionLogLevel = 'info';
  message: string = '';
  detail: string = '';
  code: string = '';
}

const LOG_PREFIX: string = 'orca:connectionLog.v1.';
const APP_LOG_ID: string = 'app';
const MAX_ENTRIES: number = 200;

/** 连接日志脱敏（M3-05 + M4-02A Relay 键）。导出以便本地单测直接验证。 */
export function redactConnectionLogText(value: string): string {
  return value
    .replace(
      /(pendingResumeToken|newResumeTokenHash|expectedCurrentHash|inviteToken|resumeToken|deviceToken|publicKeyB64|authorization|credential|token)(["']?)(\s*[:=]\s*)(["']?)[^"'\s,;}]+/gi,
      '$1$2$3$4[redacted]')
    .replace(/([?&](?:token|credential|resumeToken|deviceToken|inviteToken|pendingResumeToken)=)[^&#\s]+/gi,
      '$1[redacted]')
    .replace(/((?:wss?|https?):\/\/)[^\s/?#]*@/gi, '$1[redacted]@')
    .replace(/(pairingCode|pairCode|配对码)(\s*[:=]\s*)(["']?)[^"'\s,;}]+/gi,
      '$1$2$3[redacted]')
    .replace(/\/(Users|home)\/[^/\s]+/g, '/$1/[user]')
    .replace(/C:\\Users\\[^\\\s]+/gi, 'C:\\Users\\[user]');
}

function keyFor(hostId: string): string {
  return `${LOG_PREFIX}${hostId === APP_LOG_ID ? APP_LOG_ID : encodeURIComponent(hostId)}`;
}

export class ConnectionLogStore {
  private static store: PreferencesKeyValueStore | null = null;

  static async initialize(context: common.Context): Promise<void> {
    if (ConnectionLogStore.store === null) {
      try {
        ConnectionLogStore.store = await PreferencesKeyValueStore.create(context);
      } catch (error) {
        ConnectionLogStore.store = null;
      }
    }
  }

  static record(
    hostId: string,
    level: ConnectionLogLevel,
    message: string,
    detail: string = '',
    code: string = ''
  ): void {
    const entry = new ConnectionLogEntry();
    entry.id = `log-${Date.now()}-${Math.floor(Math.random() * 100000)}`;
    entry.ts = Date.now();
    entry.level = level;
    entry.message = redactConnectionLogText(message).slice(0, 512);
    entry.detail = redactConnectionLogText(detail).slice(0, 2048);
    entry.code = code;
    ConnectionLogStore.append(hostId, entry);
  }

  static async read(hostId: string): Promise<ConnectionLogEntry[]> {
    if (ConnectionLogStore.store === null) {
      return [];
    }
    try {
      const raw = await ConnectionLogStore.store.getString(keyFor(hostId));
      if (raw === null) {
        return [];
      }
      const parsed = JSON.parse(raw) as Object[];
      if (!Array.isArray(parsed)) {
        return [];
      }
      const entries: ConnectionLogEntry[] = [];
      for (const item of parsed) {
        const record = item as Record<string, Object>;
        const entry = new ConnectionLogEntry();
        entry.id = typeof record['id'] === 'string' ? record['id'] as string : '';
        entry.ts = typeof record['ts'] === 'number' ? record['ts'] as number : 0;
        const level = record['level'];
        entry.level = level === 'success' || level === 'warn' || level === 'error'
          ? level as ConnectionLogLevel : 'info';
        entry.message = typeof record['message'] === 'string' ? record['message'] as string : '';
        entry.detail = typeof record['detail'] === 'string' ? record['detail'] as string : '';
        entry.code = typeof record['code'] === 'string' ? record['code'] as string : '';
        entries.push(entry);
      }
      return entries;
    } catch (error) {
      return [];
    }
  }

  static async discard(hostId: string): Promise<void> {
    if (ConnectionLogStore.store === null) {
      return;
    }
    try {
      await ConnectionLogStore.store.deleteKey(keyFor(hostId));
    } catch (error) {
      // 移除主机不因日志删除失败回滚。
    }
  }

  private static async append(hostId: string, entry: ConnectionLogEntry): Promise<void> {
    if (ConnectionLogStore.store === null) {
      return;
    }
    try {
      const current = await ConnectionLogStore.read(hostId);
      current.push(entry);
      while (current.length > MAX_ENTRIES) {
        current.shift();
      }
      await ConnectionLogStore.store.putString(
        keyFor(hostId),
        JSON.stringify(current)
      );
    } catch (error) {
      // 日志失败不影响连接。
    }
  }
}

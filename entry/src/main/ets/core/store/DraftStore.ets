/**
 * 聊天/输入草稿存储（M7-02）。
 * 键：orca:draft.v1.<scope>:<hostId>:<key>；按主机维护索引，移除主机时彻底清理。
 * 非敏感文本，单条软上限 256 KiB；不引入 RDB。
 */
import { KeyValueStore } from './KeyValueStore';

export const DRAFT_PREFIX: string = 'orca:draft.v1.';
export const DRAFT_INDEX_PREFIX: string = 'orca:draft.v1.index.';
export const DRAFT_MAX_CHARS: number = 256 * 1024;

class DraftRecord {
  v: number = 1;
  text: string = '';
  updatedAt: number = 0;
}

function asRecord(value: Object): Record<string, Object> | null {
  if (value === null || typeof value !== 'object' || Array.isArray(value)) {
    return null;
  }
  return value as Record<string, Object>;
}

function indexKey(hostId: string): string {
  return DRAFT_INDEX_PREFIX + encodeURIComponent(hostId);
}

function draftKey(scope: string, hostId: string, key: string): string {
  return DRAFT_PREFIX + scope + ':' + encodeURIComponent(hostId) + ':' + key;
}

function parseIndex(raw: string | null): string[] {
  if (raw === null || raw.length === 0) {
    return [];
  }
  try {
    const parsed: Object = JSON.parse(raw) as Object;
    if (!Array.isArray(parsed)) {
      return [];
    }
    const items: Object[] = parsed as Object[];
    const result: string[] = [];
    for (let i = 0; i < items.length; i++) {
      if (typeof items[i] === 'string' && (items[i] as string).length > 0) {
        result.push(items[i] as string);
      }
    }
    return result;
  } catch (error) {
    return [];
  }
}

export class DraftStore {
  private kv: KeyValueStore;

  constructor(kv: KeyValueStore) {
    this.kv = kv;
  }

  async save(scope: string, hostId: string, key: string, text: string): Promise<void> {
    if (text.length > DRAFT_MAX_CHARS) {
      throw new Error('draft too large');
    }
    const record = new DraftRecord();
    record.text = text;
    record.updatedAt = Date.now();
    const storageKey: string = draftKey(scope, hostId, key);
    await this.kv.putString(storageKey, JSON.stringify(record));
    await this.addIndex(hostId, storageKey);
  }

  async load(scope: string, hostId: string, key: string): Promise<string | null> {
    const raw: string | null = await this.kv.getString(draftKey(scope, hostId, key));
    if (raw === null || raw.length === 0) {
      return null;
    }
    try {
      const parsed: Object = JSON.parse(raw) as Object;
      const record: Record<string, Object> | null = asRecord(parsed);
      if (record === null || record['v'] !== 1) {
        return null;
      }
      const text: Object = record['text'];
      return typeof text === 'string' ? text as string : null;
    } catch (error) {
      return null;
    }
  }

  async delete(scope: string, hostId: string, key: string): Promise<void> {
    const storageKey: string = draftKey(scope, hostId, key);
    await this.kv.deleteKey(storageKey);
    await this.removeIndex(hostId, storageKey);
  }

  async clearHost(hostId: string): Promise<void> {
    const idxKey: string = indexKey(hostId);
    const keys: string[] = parseIndex(await this.kv.getString(idxKey));
    for (let i = 0; i < keys.length; i++) {
      await this.kv.deleteKey(keys[i]);
    }
    await this.kv.deleteKey(idxKey);
  }

  private async addIndex(hostId: string, storageKey: string): Promise<void> {
    const idxKey: string = indexKey(hostId);
    const keys: string[] = parseIndex(await this.kv.getString(idxKey));
    if (keys.indexOf(storageKey) >= 0) {
      return;
    }
    keys.push(storageKey);
    await this.kv.putString(idxKey, JSON.stringify(keys));
  }

  private async removeIndex(hostId: string, storageKey: string): Promise<void> {
    const idxKey: string = indexKey(hostId);
    const keys: string[] = parseIndex(await this.kv.getString(idxKey));
    const remaining: string[] = keys.filter((value: string): boolean => value !== storageKey);
    if (remaining.length === 0) {
      await this.kv.deleteKey(idxKey);
    } else {
      await this.kv.putString(idxKey, JSON.stringify(remaining));
    }
  }
}

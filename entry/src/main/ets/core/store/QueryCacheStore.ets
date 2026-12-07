/**
 * 非敏感查询缓存（M7-02）。
 * 键：orca:cache.v1.<family>:<hostId>:<key>；带版本号、按主机索引、移除主机清理。
 * 禁止写入 token/密钥/授权头等敏感原文；不引入 RDB。
 */
import { KeyValueStore } from './KeyValueStore';

export const CACHE_PREFIX: string = 'orca:cache.v1.';
export const CACHE_INDEX_PREFIX: string = 'orca:cache.v1.index.';
export const CACHE_VERSION: number = 1;
export const CACHE_MAX_CHARS: number = 512 * 1024;

class CacheRecord {
  v: number = CACHE_VERSION;
  value: string = '';
  savedAt: number = 0;
}

function asRecord(value: Object): Record<string, Object> | null {
  if (value === null || typeof value !== 'object' || Array.isArray(value)) {
    return null;
  }
  return value as Record<string, Object>;
}

function indexKey(hostId: string): string {
  return CACHE_INDEX_PREFIX + encodeURIComponent(hostId);
}

function cacheKey(family: string, hostId: string, key: string): string {
  return CACHE_PREFIX + family + ':' + encodeURIComponent(hostId) + ':' + key;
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

export function isSensitiveCacheValue(text: string): boolean {
  const lower: string = text.toLowerCase();
  return lower.indexOf('"token"') >= 0 ||
    lower.indexOf('"password"') >= 0 ||
    lower.indexOf('"authorization"') >= 0 ||
    lower.indexOf('"devicetoken"') >= 0 ||
    lower.indexOf('"invitetoken"') >= 0 ||
    lower.indexOf('"resumetoken"') >= 0 ||
    lower.indexOf('"clientsecret"') >= 0;
}

export class QueryCacheStore {
  private kv: KeyValueStore;

  constructor(kv: KeyValueStore) {
    this.kv = kv;
  }

  async save(family: string, hostId: string, key: string, value: string): Promise<void> {
    if (value.length > CACHE_MAX_CHARS) {
      throw new Error('cache value too large');
    }
    if (isSensitiveCacheValue(value)) {
      throw new Error('cache value contains sensitive fields');
    }
    const record = new CacheRecord();
    record.value = value;
    record.savedAt = Date.now();
    const storageKey: string = cacheKey(family, hostId, key);
    await this.kv.putString(storageKey, JSON.stringify(record));
    await this.addIndex(hostId, storageKey);
  }

  async load(family: string, hostId: string, key: string): Promise<string | null> {
    const raw: string | null = await this.kv.getString(cacheKey(family, hostId, key));
    if (raw === null || raw.length === 0) {
      return null;
    }
    try {
      const parsed: Object = JSON.parse(raw) as Object;
      const record: Record<string, Object> | null = asRecord(parsed);
      if (record === null || record['v'] !== CACHE_VERSION) {
        return null;
      }
      const value: Object = record['value'];
      return typeof value === 'string' ? value as string : null;
    } catch (error) {
      return null;
    }
  }

  async delete(family: string, hostId: string, key: string): Promise<void> {
    const storageKey: string = cacheKey(family, hostId, key);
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

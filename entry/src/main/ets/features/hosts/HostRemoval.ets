/**
 * 移除主机的清理意图与重试（M1-05）。
 * 契约：docs/数据库设计.md §4。先写意图，再删除令牌/记录；失败保留意图，
 * 应用启动时重试。v2 latch 不清理（M0-05 语义）。
 */
import { HostCatalogStore } from '../../core/store/HostCatalogStore';
import { KeyValueStore } from '../../core/store/KeyValueStore';
import { RelayCredentialStore } from '../../core/store/RelayCredentialStore';
import { DraftStore } from '../../core/store/DraftStore';
import { QueryCacheStore } from '../../core/store/QueryCacheStore';

export const PENDING_HOST_CLEANUP_KEY: string = 'orca:pending-host-credential-cleanups';

export async function readPendingHostCleanups(kv: KeyValueStore): Promise<string[]> {
  let raw: string | null;
  try {
    raw = await kv.getString(PENDING_HOST_CLEANUP_KEY);
  } catch (error) {
    return [];
  }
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

async function writePending(kv: KeyValueStore, hostIds: string[]): Promise<void> {
  await kv.putString(PENDING_HOST_CLEANUP_KEY, JSON.stringify(hostIds));
}

export async function removeHostWithIntent(
  kv: KeyValueStore,
  hosts: HostCatalogStore,
  hostId: string,
  relay: RelayCredentialStore | null = null
): Promise<void> {
  const pending: string[] = await readPendingHostCleanups(kv);
  if (pending.indexOf(hostId) < 0) {
    pending.push(hostId);
    await writePending(kv, pending);
  }
  // Relay 清理先于主机记录/设备令牌；失败保留意图与主机，由重试兜底。
  if (relay !== null) {
    await relay.removeHostRelayData(hostId);
  }
  await new DraftStore(kv).clearHost(hostId);
  await new QueryCacheStore(kv).clearHost(hostId);
  await hosts.removeHost(hostId);
  const remaining: string[] = pending.filter((id: string): boolean => id !== hostId);
  await writePending(kv, remaining);
}

/** 启动时尽力重试；失败保留意图，不阻断应用。 */
export async function retryPendingHostCleanups(
  kv: KeyValueStore,
  hosts: HostCatalogStore,
  relay: RelayCredentialStore | null = null
): Promise<void> {
  const pending: string[] = await readPendingHostCleanups(kv);
  if (pending.length === 0) {
    return;
  }
  const remaining: string[] = [];
  for (let i = 0; i < pending.length; i++) {
    try {
      if (relay !== null) {
        await relay.removeHostRelayData(pending[i]);
      }
      await new DraftStore(kv).clearHost(pending[i]);
      await new QueryCacheStore(kv).clearHost(pending[i]);
      await hosts.removeHost(pending[i]);
    } catch (error) {
      remaining.push(pending[i]);
    }
  }
  try {
    await writePending(kv, remaining);
  } catch (error) {
    // 写回失败保留旧意图，下次继续重试。
  }
}

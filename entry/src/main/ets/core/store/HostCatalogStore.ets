/**
 * 主机目录存储：orca:hosts 的读-改-写、结构版本、移除主机时的凭据级联删除。
 * Ported from: mobile/src/host-catalog/host-store.ts、host-metadata-store.ts @ 2026-12-01
 * 改动说明：AsyncStorage/SecureStore 改为 KeyValueStore/DeviceTokenStore 注入；
 * M0 只实现基础封装与直接级联，清理意图/失败重试/写版本竞态保护由 M1-05 接入。
 */
import { DeviceTokenStore } from './DeviceTokenStore';
import { KeyValueStore } from './KeyValueStore';
import {
  HostListParseResult,
  SaveHostMergeResult,
  StoredHostProfile,
  mergeHostForSave,
  parseHostList,
  serializeHostList,
  validateHostProfile
} from './HostProfile';

export const HOSTS_KEY: string = 'orca:hosts';
export const SCHEMA_VERSION_KEY: string = 'orca.schema.version';
export const CURRENT_SCHEMA_VERSION: number = 1;

export class HostCatalogStore {
  private kv: KeyValueStore;
  private tokens: DeviceTokenStore;
  private mutationChain: Promise<void> = Promise.resolve();

  constructor(kv: KeyValueStore, tokens: DeviceTokenStore) {
    this.kv = kv;
    this.tokens = tokens;
  }

  /** 首次初始化写入结构版本；已有更高版本时保留，不回退。 */
  ensureSchemaVersion(): Promise<void> {
    return this.runMutation(async (): Promise<void> => {
      const current: number = await this.kv.getNumber(SCHEMA_VERSION_KEY, 0);
      if (current === 0) {
        await this.kv.putNumber(SCHEMA_VERSION_KEY, CURRENT_SCHEMA_VERSION);
      }
    });
  }

  readSchemaVersion(): Promise<number> {
    return this.kv.getNumber(SCHEMA_VERSION_KEY, 0);
  }

  /**
   * 读取主机列表。null = 存储不可读/内容损坏（fail-closed）；空数组 = 确定无主机。
   * 等待已排队的写操作结束，避免读到半写状态。
   */
  async loadHosts(): Promise<StoredHostProfile[] | null> {
    await this.mutationChain;
    return this.readHostsUnsafe();
  }

  private async readHostsUnsafe(): Promise<StoredHostProfile[] | null> {
    let raw: string | null;
    try {
      raw = await this.kv.getString(HOSTS_KEY);
    } catch (error) {
      return null;
    }
    const parsed: HostListParseResult = parseHostList(raw);
    return parsed.ok ? parsed.hosts : null;
  }

  private async readForMutation(): Promise<StoredHostProfile[]> {
    const hosts: StoredHostProfile[] | null = await this.readHostsUnsafe();
    if (hosts === null) {
      throw new Error('host list storage unreadable');
    }
    return hosts;
  }

  /**
   * 保存主机：按 id 原位替换、按 publicKeyB64 去重；被去重主机的设备令牌做尽力删除。
   * 存储不可读时失败，绝不把空列表写回（fail-closed）。
   */
  saveHost(host: StoredHostProfile): Promise<void> {
    return this.runMutation(async (): Promise<void> => {
      validateHostProfile(host);
      const current: StoredHostProfile[] = await this.readForMutation();
      const merged: SaveHostMergeResult = mergeHostForSave(current, host);
      await this.kv.putString(HOSTS_KEY, serializeHostList(merged.hosts));
      for (let i = 0; i < merged.removedHostIds.length; i++) {
        try {
          await this.tokens.deleteToken(merged.removedHostIds[i]);
        } catch (error) {
          // 元数据已去重；残留令牌由 M1 的清理意图/重试兜底。
        }
      }
    });
  }

  /**
   * 移除主机：先删除设备令牌，再删除主机记录；令牌删除失败则中止（记录保持）。
   * v2 锁定集合不清理（与 Android 一致，按 128 上限滑动淘汰）。
   */
  removeHost(hostId: string): Promise<void> {
    return this.runMutation(async (): Promise<void> => {
      const current: StoredHostProfile[] = await this.readForMutation();
      await this.tokens.deleteToken(hostId);
      const next: StoredHostProfile[] =
        current.filter((host: StoredHostProfile): boolean => host.id !== hostId);
      if (next.length === current.length) {
        return;
      }
      await this.kv.putString(HOSTS_KEY, serializeHostList(next));
    });
  }

  readToken(hostId: string): Promise<string | null> {
    return this.tokens.readToken(hostId);
  }

  writeToken(hostId: string, token: string): Promise<void> {
    return this.tokens.writeToken(hostId, token);
  }

  private runMutation<T>(operation: () => Promise<T>): Promise<T> {
    const result: Promise<T> = this.mutationChain.then((): Promise<T> => operation());
    this.mutationChain = result.then((): void => {}, (): void => {});
    return result;
  }
}

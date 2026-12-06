/**
 * E2EE v2 主机锁定集合。
 * Ported from: mobile/src/transport/encryption/e2ee-v2-host-latch.ts @ 2026-12-01
 * 改动说明：AsyncStorage 改为 KeyValueStore 注入；保留三态语义（未知 null = 按已锁定处理）、
 * 128 上限（持久化保留最近 128 条）、只在 v2 鉴权成功后写入、移除主机不清理。
 */
import { KeyValueStore } from './KeyValueStore';

export const E2EE_V2_HOSTS_KEY: string = 'orca:e2ee-v2-hosts';
export const MAX_LATCHED_HOSTS: number = 128;

/**
 * 解析持久化的锁定集合。
 * - null/空串 → 空数组；
 * - JSON 坏 / 非数组 → 空数组（Android 语义：损坏按空集合处理，与“读失败”不同）；
 * - 数组内只保留非空字符串。
 */
export function parseLatchedHosts(raw: string | null): string[] {
  if (raw === null || raw.length === 0) {
    return [];
  }
  let parsed: Object;
  try {
    parsed = JSON.parse(raw) as Object;
  } catch (error) {
    return [];
  }
  if (!Array.isArray(parsed)) {
    return [];
  }
  const items: Object[] = parsed as Object[];
  const result: string[] = [];
  for (let i = 0; i < items.length; i++) {
    const item: Object = items[i];
    if (typeof item === 'string' && (item as string).length > 0) {
      result.push(item as string);
    }
  }
  return result;
}

export class V2HostLatch {
  private store: KeyValueStore;
  private latched: Set<string> | null = null;
  private pendingLatches: Set<string> = new Set<string>();
  private hydration: Promise<void> | null = null;
  private writeChain: Promise<void> = Promise.resolve();

  constructor(store: KeyValueStore) {
    this.store = store;
  }

  /**
   * 注水持久化状态。读失败时保持未知并清空 hydration，允许下次重试；
   * 不清空为“空集合”（读不到 ≠ 未锁定）。
   */
  hydrate(): Promise<void> {
    if (this.hydration !== null) {
      return this.hydration;
    }
    this.hydration = this.doHydrate();
    return this.hydration;
  }

  private async doHydrate(): Promise<void> {
    let raw: string | null;
    try {
      raw = await this.store.getString(E2EE_V2_HOSTS_KEY);
    } catch (error) {
      this.hydration = null;
      return;
    }
    const stored: string[] = parseLatchedHosts(raw);
    const next: Set<string> = new Set<string>();
    for (let i = 0; i < stored.length; i++) {
      next.add(stored[i]);
    }
    const hadPending: boolean = this.pendingLatches.size > 0;
    this.pendingLatches.forEach((key: string): void => {
      next.add(key);
    });
    this.pendingLatches.clear();
    this.latched = next;
    if (hadPending) {
      this.persist();
    }
  }

  /** true=已锁定；false=确定未锁定；null=状态未知（调用方必须按已锁定处理）。 */
  isLatched(hostPublicKeyB64: string): boolean | null {
    if (this.pendingLatches.has(hostPublicKeyB64)) {
      return true;
    }
    const current: Set<string> | null = this.latched;
    if (current === null) {
      return null;
    }
    return current.has(hostPublicKeyB64);
  }

  /** 仅当明确“未锁定”时才允许 legacy 降级；未知（null）一律拒绝。 */
  isLegacyDowngradeAllowed(hostPublicKeyB64: string): boolean {
    return this.isLatched(hostPublicKeyB64) === false;
  }

  /** v2 鉴权成功后调用。未注水时先记入 pending，注水后合并并持久化。 */
  latch(hostPublicKeyB64: string): void {
    if (hostPublicKeyB64.length === 0) {
      return;
    }
    const current: Set<string> | null = this.latched;
    if (current === null) {
      this.pendingLatches.add(hostPublicKeyB64);
      this.hydrate().catch((): void => {});
      return;
    }
    if (current.has(hostPublicKeyB64)) {
      return;
    }
    current.add(hostPublicKeyB64);
    this.persist();
  }

  /** 等待已排队的持久化写入结束（测试与设备自检用）。 */
  settle(): Promise<void> {
    return this.writeChain;
  }

  private persist(): void {
    const current: Set<string> | null = this.latched;
    if (current === null) {
      return;
    }
    const snapshot: string[] = [];
    current.forEach((key: string): void => {
      snapshot.push(key);
    });
    const capped: string[] = snapshot.slice(-MAX_LATCHED_HOSTS);
    const json: string = JSON.stringify(capped);
    this.writeChain = this.writeChain.then(async (): Promise<void> => {
      await this.store.putString(E2EE_V2_HOSTS_KEY, json);
    }).catch((): void => {
      // 写盘失败时内存态仍生效（Android 语义）。
    });
  }
}

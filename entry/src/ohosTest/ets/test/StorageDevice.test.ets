import { describe, it, expect } from '@ohos/hypium';
import { abilityDelegatorRegistry } from '@kit.TestKit';
import { common } from '@kit.AbilityKit';
import { asset } from '@kit.AssetStoreKit';
import { AssetDeviceTokenStore } from '../../../main/ets/core/store/AssetDeviceTokenStore';
import { HostCatalogStore } from '../../../main/ets/core/store/HostCatalogStore';
import { StoredHostProfile } from '../../../main/ets/core/store/HostProfile';
import { KeyValueStore } from '../../../main/ets/core/store/KeyValueStore';
import { PreferencesKeyValueStore } from '../../../main/ets/core/store/PreferencesKeyValueStore';
import { E2EE_V2_HOSTS_KEY, V2HostLatch } from '../../../main/ets/core/store/V2HostLatch';

/**
 * M0-05 设备测试（hypium / ohosTest）。
 * 需要 signed 测试 HAP（hvigorw onDeviceTest）；签名就绪前执行被阻塞（见 PLAN-M0 第 10 节）。
 * 覆盖：Preferences 往返、结构版本、Asset 双档位与删除、主机保存/级联删除、latch 持久化与读失败语义。
 * 日志只输出长度/错误码，不输出令牌值。
 */

const MOCK_TEST_TOKEN = 'mock-device-token';

class FailingKeyValueStore implements KeyValueStore {
  async getString(key: string): Promise<string | null> {
    throw new Error('simulated read failure');
  }

  async putString(key: string, value: string): Promise<void> {
    throw new Error('simulated write failure');
  }

  async getNumber(key: string, defValue: number): Promise<number> {
    throw new Error('simulated read failure');
  }

  async putNumber(key: string, value: number): Promise<void> {
    throw new Error('simulated write failure');
  }

  async deleteKey(key: string): Promise<void> {
    throw new Error('simulated delete failure');
  }

  async flush(): Promise<void> {
  }
}

function makeHost(id: string, publicKeyB64: string): StoredHostProfile {
  const host = new StoredHostProfile();
  host.id = id;
  host.name = `Device Test ${id}`;
  host.endpoint = 'ws://10.0.2.2:6769';
  host.publicKeyB64 = publicKeyB64;
  host.lastConnected = Date.now();
  return host;
}

async function getContext(): Promise<common.Context> {
  const ability = await abilityDelegatorRegistry.getAbilityDelegator().getCurrentTopAbility();
  const ctx: common.Context = ability.context as common.Context;
  console.info(`[device-test] context type=${typeof ctx} filesDir=${ctx?.filesDir}`);
  return ctx;
}

export default function storageDeviceTest() {
  describe('storageDevice', () => {
    it('preferences-roundtrip', 0, async () => {
      const kv: PreferencesKeyValueStore = await PreferencesKeyValueStore.create(await getContext(), 'orca_store_test');
      const key: string = 'orca.test.kv';
      await kv.putString(key, 'device-存储');
      const text: string | null = await kv.getString(key);
      expect(text === null ? '' : text).assertEqual('device-存储');
      await kv.putNumber(key, 7);
      expect(await kv.getNumber(key, 0)).assertEqual(7);
      await kv.deleteKey(key);
      expect(await kv.getString(key) === null).assertTrue();
    });

    it('schema-version-initializes', 0, async () => {
      const kv: PreferencesKeyValueStore = await PreferencesKeyValueStore.create(await getContext(), 'orca_store_test');
      const tokens = new AssetDeviceTokenStore(asset.Accessibility.DEVICE_UNLOCKED);
      const store = new HostCatalogStore(kv, tokens);
      await store.ensureSchemaVersion();
      expect(await store.readSchemaVersion()).assertEqual(1);
    });

    it('asset-roundtrip-both-accessibilities', 0, async () => {
      const levels: asset.Accessibility[] = [
        asset.Accessibility.DEVICE_UNLOCKED,
        asset.Accessibility.DEVICE_FIRST_UNLOCKED
      ];
      const labels: string[] = ['deviceUnlocked', 'deviceFirstUnlocked'];
      for (let i = 0; i < levels.length; i++) {
        const store = new AssetDeviceTokenStore(levels[i]);
        const hostId: string = `device-test-asset-${labels[i]}`;
        await store.writeToken(hostId, MOCK_TEST_TOKEN);
        const read: string | null = await store.readToken(hostId);
        expect(read === MOCK_TEST_TOKEN).assertTrue();
        await store.deleteToken(hostId);
        expect(await store.readToken(hostId) === null).assertTrue();
      }
    });

    it('asset-value-size-boundary', 0, async () => {
      const store = new AssetDeviceTokenStore(asset.Accessibility.DEVICE_UNLOCKED);
      const sizes: number[] = [512, 1024, 1536, 2048, 4096, 8192];
      for (let i = 0; i < sizes.length; i++) {
        const size: number = sizes[i];
        const hostId: string = `device-test-size-${size}`;
        let token: string = '';
        for (let j = 0; j < size; j++) {
          token += 'x';
        }
        try {
          await store.writeToken(hostId, token);
          const read: string | null = await store.readToken(hostId);
          console.info(`[storageDevice] ASSET_SIZE n=${size} ok readLen=${read === null ? -1 : read.length}`);
          await store.deleteToken(hostId);
        } catch (error) {
          console.info(`[storageDevice] ASSET_SIZE n=${size} fail: ${(error as Error).message}`);
        }
      }
      // 小令牌必须可用；更大尺寸的记录用于确定边界，不作为失败条件。
      const smallHost: string = 'device-test-size-small';
      await store.writeToken(smallHost, MOCK_TEST_TOKEN);
      expect(await store.readToken(smallHost) === MOCK_TEST_TOKEN).assertTrue();
      await store.deleteToken(smallHost);
    });

    it('host-save-and-cascade-delete', 0, async () => {
      const kv: PreferencesKeyValueStore = await PreferencesKeyValueStore.create(await getContext(), 'orca_store_test');
      const tokens = new AssetDeviceTokenStore(asset.Accessibility.DEVICE_UNLOCKED);
      const store = new HostCatalogStore(kv, tokens);
      const hostId: string = 'device-test-host';
      const publicKey: string = 'device-test-host-pk';

      await store.saveHost(makeHost(hostId, publicKey));
      await store.writeToken(hostId, MOCK_TEST_TOKEN);
      const hosts: StoredHostProfile[] | null = await store.loadHosts();
      let found: boolean = false;
      if (hosts !== null) {
        for (let i = 0; i < hosts.length; i++) {
          if (hosts[i].id === hostId) {
            found = true;
          }
        }
      }
      expect(found).assertTrue();
      expect(await store.readToken(hostId) === MOCK_TEST_TOKEN).assertTrue();

      await store.removeHost(hostId);
      const afterRemove: StoredHostProfile[] | null = await store.loadHosts();
      let stillPresent: boolean = false;
      if (afterRemove !== null) {
        for (let i = 0; i < afterRemove.length; i++) {
          if (afterRemove[i].id === hostId) {
            stillPresent = true;
          }
        }
      }
      expect(stillPresent).assertEqual(false);
      expect(await store.readToken(hostId) === null).assertTrue();
    });

    it('latch-persists-and-keeps-last-128', 0, async () => {
      const kv: PreferencesKeyValueStore = await PreferencesKeyValueStore.create(await getContext(), 'orca_store_test');
      const rawBefore: string | null = await kv.getString(E2EE_V2_HOSTS_KEY);
      const latch = new V2HostLatch(kv);
      await latch.hydrate();
      for (let i = 0; i < 130; i++) {
        latch.latch(`device-test-latch-${i}`);
      }
      await latch.settle();
      const restarted = new V2HostLatch(kv);
      await restarted.hydrate();
      const raw: string | null = await kv.getString(E2EE_V2_HOSTS_KEY);
      const stored: string[] = raw === null ? [] : JSON.parse(raw) as string[];
      expect(stored.length).assertEqual(128);
      expect(restarted.isLatched('device-test-latch-129')).assertEqual(true);
      expect(restarted.isLatched('device-test-latch-0')).assertEqual(false);

      if (rawBefore === null) {
        await kv.deleteKey(E2EE_V2_HOSTS_KEY);
      } else {
        await kv.putString(E2EE_V2_HOSTS_KEY, rawBefore);
      }
    });

    it('unreadable-storage-is-unknown', 0, async () => {
      const latch = new V2HostLatch(new FailingKeyValueStore());
      await latch.hydrate();
      expect(latch.isLatched('any-pk') === null).assertTrue();
      expect(latch.isLegacyDowngradeAllowed('any-pk')).assertFalse();
    });
  });
}

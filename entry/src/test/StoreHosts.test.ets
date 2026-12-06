import { describe, it, expect } from '@ohos/hypium';
import {
  HOSTS_KEY,
  HostCatalogStore,
  SCHEMA_VERSION_KEY
} from '../main/ets/core/store/HostCatalogStore';
import {
  HostMachine,
  StoredHostProfile,
  mergeHostForSave,
  parseHostList,
  serializeHostList,
  sortHostsForDisplay
} from '../main/ets/core/store/HostProfile';
import { E2EE_V2_HOSTS_KEY, V2HostLatch } from '../main/ets/core/store/V2HostLatch';
import { MemoryKeyValueStore, MemoryTokenStore } from './StoreTestFakes';

// M0-05 本地单测：主机记录、fail-closed、级联删除、锁存三态与上限。
// 本地运行时不提供 Preferences/Asset 系统 API，系统封装用内存替身验证语义；
// 真实 API 行为在 ohosTest 与 StorageProbe 设备自检页验证。

const MOCK_TEST_TOKEN = 'mock-device-token';

function makeHost(id: string, publicKeyB64: string, lastConnected: number): StoredHostProfile {
  const host = new StoredHostProfile();
  host.id = id;
  host.name = `Host ${id}`;
  host.endpoint = `ws://10.0.2.2:6769/${id}`;
  host.publicKeyB64 = publicKeyB64;
  host.lastConnected = lastConnected;
  return host;
}

export default function storeHostsTest() {
  describe('storeHosts', () => {
    it('parse-host-list-salvages-and-drops', 0, () => {
      const raw = '[{"id":"h1","name":"Host 1","endpoint":"ws://a","publicKeyB64":"pk1",' +
        '"lastConnected":10,"personalName":"Personal","lastKnownHostPlatform":"darwin",' +
        '"lastKnownHostMachine":{"kind":"laptop","model":" MacBook Pro "},' +
        '"directEndpointOrigin":"host","unknown":"x"},' +
        '{"id":"h2","name":"Host 2","endpoint":"ws://b","publicKeyB64":"pk2",' +
        '"lastConnected":5,"deviceToken":"secret-token"},' +
        '{"id":"","name":"bad","endpoint":"ws://c","publicKeyB64":"pk3","lastConnected":1},' +
        '{"id":"h4","name":"Host 4","endpoint":"ws://d","publicKeyB64":"pk4","lastConnected":1,' +
        '"lastKnownHostPlatform":"plan9","lastKnownHostMachine":{"kind":"toaster","model":"x"},' +
        '"directEndpointOrigin":"other"}]';
      const parsed = parseHostList(raw);
      expect(parsed.ok).assertEqual(true);
      expect(parsed.hosts.length).assertEqual(2);
      expect(parsed.legacyTokenRows).assertEqual(1);
      expect(parsed.invalidRows).assertEqual(1);
      expect(parsed.hosts[0].personalName).assertEqual('Personal');
      expect(parsed.hosts[0].lastKnownHostPlatform).assertEqual('darwin');
      const machine: HostMachine | undefined = parsed.hosts[0].lastKnownHostMachine;
      expect(machine === undefined ? '' : machine.kind).assertEqual('laptop');
      expect(machine === undefined || machine.model === null ? '' : machine.model).assertEqual('MacBook Pro');
      expect(parsed.hosts[0].directEndpointOrigin).assertEqual('host');
      expect(parsed.hosts[1].lastKnownHostPlatform === undefined).assertEqual(true);
      expect(parsed.hosts[1].lastKnownHostMachine === undefined).assertEqual(true);
      expect(parsed.hosts[1].directEndpointOrigin === undefined).assertEqual(true);
    });

    it('parse-host-list-fail-closed-and-empty', 0, () => {
      const empty = parseHostList(null);
      expect(empty.ok).assertEqual(true);
      expect(empty.hosts.length).assertEqual(0);
      expect(parseHostList('').ok).assertEqual(true);
      expect(parseHostList('not json').ok).assertEqual(false);
      expect(parseHostList('{"id":"h1"}').ok).assertEqual(false);
      expect(parseHostList('[]').ok).assertEqual(true);
      expect(parseHostList('[]').hosts.length).assertEqual(0);
    });

    it('serialize-roundtrip-keeps-fields-and-omits-undefined', 0, () => {
      const host = makeHost('h1', 'pk1', 1);
      host.personalName = 'Mine';
      const raw = serializeHostList([host]);
      const parsed = parseHostList(raw);
      expect(parsed.ok).assertEqual(true);
      expect(parsed.hosts.length).assertEqual(1);
      expect(parsed.hosts[0].id).assertEqual('h1');
      expect(parsed.hosts[0].personalName).assertEqual('Mine');
      expect(raw.indexOf('deviceToken') === -1).assertEqual(true);
    });

    it('merge-host-for-save-dedupes-by-public-key', 0, () => {
      const hosts: StoredHostProfile[] = [
        makeHost('h1', 'pk1', 1),
        makeHost('h2', 'pk2', 2)
      ];
      const incoming = makeHost('h3', 'pk2', 3);
      const merged = mergeHostForSave(hosts, incoming);
      expect(merged.hosts.length).assertEqual(2);
      expect(merged.hosts[0].id).assertEqual('h1');
      expect(merged.hosts[1].id).assertEqual('h3');
      expect(merged.removedHostIds.length).assertEqual(1);
      expect(merged.removedHostIds[0]).assertEqual('h2');
    });

    it('merge-host-for-save-replaces-by-id-in-place', 0, () => {
      const hosts: StoredHostProfile[] = [
        makeHost('h1', 'pk1', 1),
        makeHost('h2', 'pk2', 2)
      ];
      const updated = makeHost('h2', 'pk2', 9);
      updated.name = 'Renamed';
      const merged = mergeHostForSave(hosts, updated);
      expect(merged.hosts.length).assertEqual(2);
      expect(merged.hosts[1].name).assertEqual('Renamed');
      expect(merged.hosts[1].lastConnected).assertEqual(9);
      expect(merged.removedHostIds.length).assertEqual(0);
    });

    it('save-host-persists-and-deletes-duplicate-credential', 0, async () => {
      const kv = new MemoryKeyValueStore();
      const tokens = new MemoryTokenStore();
      const store = new HostCatalogStore(kv, tokens);
      await store.saveHost(makeHost('h1', 'pk1', 1));
      await store.saveHost(makeHost('h2', 'pk2', 2));
      await tokens.writeToken('h2', MOCK_TEST_TOKEN);
      await store.saveHost(makeHost('h3', 'pk2', 3));
      const hosts = await store.loadHosts();
      expect(hosts === null ? -1 : hosts.length).assertEqual(2);
      expect(hosts === null ? '' : hosts[1].id).assertEqual('h3');
      expect(await tokens.readToken('h2') === null).assertEqual(true);
      expect(tokens.deleteCount).assertEqual(1);
    });

    it('mutations-fail-closed-when-storage-unreadable', 0, async () => {
      const kv = new MemoryKeyValueStore();
      const tokens = new MemoryTokenStore();
      const store = new HostCatalogStore(kv, tokens);
      await store.saveHost(makeHost('h1', 'pk1', 1));
      const before: string = kv.strings.get(HOSTS_KEY) as string;

      kv.failReads = true;
      let rejected = false;
      try {
        await store.saveHost(makeHost('h2', 'pk2', 2));
      } catch (error) {
        rejected = true;
      }
      expect(rejected).assertEqual(true);
      kv.failReads = false;
      expect(kv.strings.get(HOSTS_KEY)).assertEqual(before);

      kv.strings.set(HOSTS_KEY, 'corrupt');
      rejected = false;
      try {
        await store.removeHost('h1');
      } catch (error) {
        rejected = true;
      }
      expect(rejected).assertEqual(true);
      expect(kv.strings.get(HOSTS_KEY)).assertEqual('corrupt');
    });

    it('persists-hosts-across-store-instances', 0, async () => {
      const kv = new MemoryKeyValueStore();
      const first = new HostCatalogStore(kv, new MemoryTokenStore());
      await first.saveHost(makeHost('h1', 'pk1', 1));
      const second = new HostCatalogStore(kv, new MemoryTokenStore());
      const hosts = await second.loadHosts();
      expect(hosts === null).assertEqual(false);
      const list: StoredHostProfile[] = hosts === null ? [] : hosts;
      expect(list.length).assertEqual(1);
      expect(list[0].id).assertEqual('h1');
      expect(list[0].publicKeyB64).assertEqual('pk1');
    });

    it('remove-host-deletes-credential-and-keeps-latch', 0, async () => {
      const kv = new MemoryKeyValueStore();
      const tokens = new MemoryTokenStore();
      const store = new HostCatalogStore(kv, tokens);
      await store.saveHost(makeHost('h1', 'pk1', 1));
      await tokens.writeToken('h1', MOCK_TEST_TOKEN);
      const latch = new V2HostLatch(kv);
      await latch.hydrate();
      latch.latch('pk1');
      await latch.settle();

      await store.removeHost('h1');
      expect(await tokens.readToken('h1') === null).assertEqual(true);
      const hosts = await store.loadHosts();
      expect(hosts === null ? -1 : hosts.length).assertEqual(0);

      const restarted = new V2HostLatch(kv);
      await restarted.hydrate();
      expect(restarted.isLatched('pk1')).assertEqual(true);
    });

    it('remove-host-aborts-before-metadata-when-credential-delete-fails', 0, async () => {
      const kv = new MemoryKeyValueStore();
      const tokens = new MemoryTokenStore();
      const store = new HostCatalogStore(kv, tokens);
      await store.saveHost(makeHost('h1', 'pk1', 1));
      await tokens.writeToken('h1', MOCK_TEST_TOKEN);
      tokens.failWrites = true;
      let rejected = false;
      try {
        await store.removeHost('h1');
      } catch (error) {
        rejected = true;
      }
      expect(rejected).assertEqual(true);
      tokens.failWrites = false;
      const hosts = await store.loadHosts();
      expect(hosts === null ? -1 : hosts.length).assertEqual(1);
      expect(await tokens.readToken('h1')).assertEqual(MOCK_TEST_TOKEN);
    });

    it('schema-version-initializes-and-preserves-newer', 0, async () => {
      const kv = new MemoryKeyValueStore();
      const store = new HostCatalogStore(kv, new MemoryTokenStore());
      await store.ensureSchemaVersion();
      expect(await kv.getNumber(SCHEMA_VERSION_KEY, 0)).assertEqual(1);
      kv.numbers.set(SCHEMA_VERSION_KEY, 2);
      await store.ensureSchemaVersion();
      expect(await kv.getNumber(SCHEMA_VERSION_KEY, 0)).assertEqual(2);
    });

    it('sorts-hosts-by-last-connected-desc', 0, () => {
      const sorted = sortHostsForDisplay([
        makeHost('h1', 'pk1', 5),
        makeHost('h2', 'pk2', 20),
        makeHost('h3', 'pk3', 10)
      ]);
      expect(sorted[0].id).assertEqual('h2');
      expect(sorted[1].id).assertEqual('h3');
      expect(sorted[2].id).assertEqual('h1');
    });

    it('latch-hydrates-and-reports-tri-state', 0, async () => {
      const kv = new MemoryKeyValueStore();
      kv.strings.set(E2EE_V2_HOSTS_KEY, '["pk1","pk2"]');
      const latch = new V2HostLatch(kv);
      await latch.hydrate();
      expect(latch.isLatched('pk1')).assertEqual(true);
      expect(latch.isLatched('pk3')).assertEqual(false);
      expect(latch.isLegacyDowngradeAllowed('pk3')).assertEqual(true);
    });

    it('unreadable-storage-is-unknown-not-unlatched', 0, async () => {
      const kv = new MemoryKeyValueStore();
      kv.failReads = true;
      const latch = new V2HostLatch(kv);
      await latch.hydrate();
      expect(latch.isLatched('pk1') === null).assertEqual(true);
      expect(latch.isLegacyDowngradeAllowed('pk1')).assertEqual(false);

      kv.failReads = false;
      kv.strings.set(E2EE_V2_HOSTS_KEY, '["pk1"]');
      await latch.hydrate();
      expect(latch.isLatched('pk1')).assertEqual(true);
    });

    it('corrupt-json-is-empty-set-not-unknown', 0, async () => {
      const kv = new MemoryKeyValueStore();
      kv.strings.set(E2EE_V2_HOSTS_KEY, 'not-json');
      const latch = new V2HostLatch(kv);
      await latch.hydrate();
      expect(latch.isLatched('pk1')).assertEqual(false);
      expect(latch.isLegacyDowngradeAllowed('pk1')).assertEqual(true);
    });

    it('latch-cap-128-keeps-most-recent', 0, async () => {
      const kv = new MemoryKeyValueStore();
      const latch = new V2HostLatch(kv);
      await latch.hydrate();
      for (let i = 0; i < 130; i++) {
        latch.latch(`pk-${i}`);
      }
      await latch.settle();
      const list = JSON.parse(kv.strings.get(E2EE_V2_HOSTS_KEY) as string) as string[];
      expect(list.length).assertEqual(128);
      expect(list[0]).assertEqual('pk-2');
      expect(list[127]).assertEqual('pk-129');
      expect(latch.isLatched('pk-0')).assertEqual(true);
      const restarted = new V2HostLatch(kv);
      await restarted.hydrate();
      expect(restarted.isLatched('pk-0')).assertEqual(false);
      expect(restarted.isLatched('pk-129')).assertEqual(true);
    });

    it('latch-before-hydration-is-pending-and-persisted', 0, async () => {
      const kv = new MemoryKeyValueStore();
      kv.strings.set(E2EE_V2_HOSTS_KEY, '["pk-old"]');
      const latch = new V2HostLatch(kv);
      latch.latch('pk-new');
      expect(latch.isLatched('pk-new')).assertEqual(true);
      await latch.hydrate();
      await latch.settle();
      expect(latch.isLatched('pk-old')).assertEqual(true);
      const list = JSON.parse(kv.strings.get(E2EE_V2_HOSTS_KEY) as string) as string[];
      expect(list.indexOf('pk-old') >= 0).assertEqual(true);
      expect(list.indexOf('pk-new') >= 0).assertEqual(true);
    });

    it('persist-failure-keeps-in-memory-latch', 0, async () => {
      const kv = new MemoryKeyValueStore();
      const latch = new V2HostLatch(kv);
      await latch.hydrate();
      kv.failWrites = true;
      latch.latch('pk1');
      await latch.settle();
      expect(latch.isLatched('pk1')).assertEqual(true);
    });
  });
}

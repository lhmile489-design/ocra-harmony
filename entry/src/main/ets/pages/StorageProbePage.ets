import { hilog } from '@kit.PerformanceAnalysisKit';
import { common } from '@kit.AbilityKit';
import { asset } from '@kit.AssetStoreKit';
import { AssetDeviceTokenStore } from '../core/store/AssetDeviceTokenStore';
import { HostCatalogStore } from '../core/store/HostCatalogStore';
import { StoredHostProfile } from '../core/store/HostProfile';
import { KeyValueStore } from '../core/store/KeyValueStore';
import { PreferencesKeyValueStore } from '../core/store/PreferencesKeyValueStore';
import { E2EE_V2_HOSTS_KEY, V2HostLatch } from '../core/store/V2HostLatch';

const DOMAIN = 0x0003;
const TAG = 'StorageProbe';
const MOCK_TEST_TOKEN = 'mock-device-token';
const RESTART_MARKER_KEY = 'orca.probe.storage.restart';
const RESTART_HOST_ID = 'probe-restart-host';
const RESTART_HOST_PK = 'probe-restart-pk';
const CASCADE_HOST_ID = 'probe-cascade-host';
const CASCADE_HOST_PK = 'probe-cascade-pk';
const LATCH_PROBE_PK = 'probe-e2ee-pk';
const KV_PROBE_KEY = 'orca.probe.kv';

// 每个进程不同：用于区分“同进程重跑”和“真正重启后重跑”。
const PROCESS_NONCE: string = `${Date.now()}-${Math.floor(Math.random() * 1000000000)}`;

class ReadFailingKeyValueStore implements KeyValueStore {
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

function makeProbeHost(id: string, publicKeyB64: string): StoredHostProfile {
  const host = new StoredHostProfile();
  host.id = id;
  host.name = `Probe ${id}`;
  host.endpoint = 'ws://10.0.2.2:6769';
  host.publicKeyB64 = publicKeyB64;
  host.lastConnected = Date.now();
  return host;
}

function containsHost(hosts: StoredHostProfile[], hostId: string): boolean {
  for (let i = 0; i < hosts.length; i++) {
    if (hosts[i].id === hostId) {
      return true;
    }
  }
  return false;
}

/**
 * M0-05 设备自检页（工程脚手架，非设计稿页面）：
 * 在模拟器上验证真实 Preferences/Asset 行为、双 ACCESSIBILITY 档位、Asset Value 边界、
 * 移除主机级联删除，以及跨进程重启后的持久化。
 * 日志只输出 id/长度/错误码，绝不输出令牌值。
 */
@ComponentV2
export struct StorageProbeContent {
  @Local results: string = '';
  @Local passed: number = 0;
  @Local failed: number = 0;
  @Local running: boolean = false;

  private log(line: string): void {
    this.results = this.results + line + '\n';
    hilog.info(DOMAIN, TAG, '%{public}s', line);
  }

  private check(name: string, ok: boolean, detail: string): void {
    if (ok) {
      this.passed = this.passed + 1;
      this.log(`PASS ${name}`);
    } else {
      this.failed = this.failed + 1;
      this.log(`FAIL ${name}: ${detail}`);
    }
  }

  private async checkAssetRoundtrip(
    label: string,
    store: AssetDeviceTokenStore,
    hostId: string
  ): Promise<void> {
    try {
      await store.writeToken(hostId, MOCK_TEST_TOKEN);
      const read: string | null = await store.readToken(hostId);
      this.check(`asset.${label}.roundtrip`, read === MOCK_TEST_TOKEN,
        read === null ? 'null' : `len=${read.length}`);
      await store.deleteToken(hostId);
      const after: string | null = await store.readToken(hostId);
      this.check(`asset.${label}.delete`, after === null, 'still present');
    } catch (error) {
      this.failed = this.failed + 1;
      this.log(`FAIL asset.${label}: ${(error as Error).message}`);
    }
  }

  private async probeAssetSizes(store: AssetDeviceTokenStore): Promise<void> {
    const sizes: number[] = [512, 1024, 1536, 2048, 4096, 8192];
    for (let i = 0; i < sizes.length; i++) {
      const size: number = sizes[i];
      const hostId: string = `probe-asset-size-${size}`;
      let token: string = '';
      for (let j = 0; j < size; j++) {
        token += 'x';
      }
      try {
        await store.writeToken(hostId, token);
        const read: string | null = await store.readToken(hostId);
        this.log(`ASSET_SIZE n=${size} ok readLen=${read === null ? -1 : read.length}`);
        await store.deleteToken(hostId);
        if (size === 512) {
          this.check('asset.size.512', read !== null && read.length === size, 'short read');
        }
      } catch (error) {
        this.log(`ASSET_SIZE n=${size} fail: ${(error as Error).message}`);
        if (size === 512) {
          this.failed = this.failed + 1;
          this.log('FAIL asset.size.512');
        }
      }
    }
  }

  private async probeRestart(
    kv: PreferencesKeyValueStore,
    hostStore: HostCatalogStore
  ): Promise<void> {
    // 卸载重装后 Preferences 会被清除；若 Asset 令牌仍在（present=yes），说明 IS_PERSISTENT 语义不符。
    const leftover: string | null = await hostStore.readToken(RESTART_HOST_ID);
    this.log(`RESTART_LEFTOVER present=${leftover === null ? 'no' : 'yes'}`);
    const marker: string | null = await kv.getString(RESTART_MARKER_KEY);
    const pendingPrefix: string = 'pending:';
    if (marker !== null && marker.startsWith(pendingPrefix)) {
      const recordedNonce: string = marker.substring(pendingPrefix.length);
      if (recordedNonce === PROCESS_NONCE) {
        this.log('RESTART pending in this process: force-stop app, relaunch, run probe again');
        return;
      }
      const hosts: StoredHostProfile[] | null = await hostStore.loadHosts();
      const hostPresent: boolean = hosts !== null && containsHost(hosts, RESTART_HOST_ID);
      this.check('restart.preferences', hostPresent, hosts === null ? 'unreadable' : 'host missing');
      const token: string | null = await hostStore.readToken(RESTART_HOST_ID);
      this.check('restart.asset', token === MOCK_TEST_TOKEN,
        token === null ? 'null' : `len=${token.length}`);
      await hostStore.removeHost(RESTART_HOST_ID);
      await kv.putString(RESTART_MARKER_KEY, 'done');
      this.log('RESTART verified after relaunch');
      return;
    }
    if (marker === 'done') {
      this.log('RESTART already verified (marker=done)');
      return;
    }
    await hostStore.saveHost(makeProbeHost(RESTART_HOST_ID, RESTART_HOST_PK));
    await hostStore.writeToken(RESTART_HOST_ID, MOCK_TEST_TOKEN);
    await kv.putString(RESTART_MARKER_KEY, `${pendingPrefix}${PROCESS_NONCE}`);
    this.log('RESTART staged: force-stop app, relaunch, run probe again');
  }

  async run(): Promise<void> {
    this.results = '';
    this.passed = 0;
    this.failed = 0;
    this.running = true;
    this.log('M0-05 storage probe');

    try {
      const hostContext: common.Context | undefined = this.getUIContext().getHostContext();
      if (hostContext === undefined) {
        this.failed = this.failed + 1;
        this.log('FAIL context unavailable');
        this.running = false;
        return;
      }
      const kv: PreferencesKeyValueStore = await PreferencesKeyValueStore.create(hostContext);
      const tokens: AssetDeviceTokenStore =
        new AssetDeviceTokenStore(asset.Accessibility.DEVICE_UNLOCKED);
      const tokensFirstUnlocked: AssetDeviceTokenStore =
        new AssetDeviceTokenStore(asset.Accessibility.DEVICE_FIRST_UNLOCKED);
      const hostStore: HostCatalogStore = new HostCatalogStore(kv, tokens);

      // 1) 结构版本与 Preferences 往返
      await hostStore.ensureSchemaVersion();
      const version: number = await hostStore.readSchemaVersion();
      this.check('schema.version', version === 1, `${version}`);
      await kv.putString(KV_PROBE_KEY, 'hello-存储');
      const kvRead: string | null = await kv.getString(KV_PROBE_KEY);
      this.check('preferences.roundtrip', kvRead === 'hello-存储',
        kvRead === null ? 'null' : 'mismatch');
      await kv.deleteKey(KV_PROBE_KEY);

      // 2) Asset 双 ACCESSIBILITY 档位
      await this.checkAssetRoundtrip('deviceUnlocked', tokens, 'probe-asset-unlocked');
      await this.checkAssetRoundtrip('deviceFirstUnlocked', tokensFirstUnlocked,
        'probe-asset-first-unlocked');

      // 3) Asset Value 大小边界（信息性）
      await this.probeAssetSizes(tokens);

      // 4) 主机保存/读取 + 移除级联（latch 不清理）
      const latchRawBefore: string | null = await kv.getString(E2EE_V2_HOSTS_KEY);
      const latchForHost: V2HostLatch = new V2HostLatch(kv);
      await latchForHost.hydrate();
      latchForHost.latch(CASCADE_HOST_PK);
      await latchForHost.settle();

      await hostStore.saveHost(makeProbeHost(CASCADE_HOST_ID, CASCADE_HOST_PK));
      await hostStore.writeToken(CASCADE_HOST_ID, MOCK_TEST_TOKEN);
      const savedHosts: StoredHostProfile[] | null = await hostStore.loadHosts();
      this.check('host.saveAndLoad',
        savedHosts !== null && containsHost(savedHosts, CASCADE_HOST_ID),
        savedHosts === null ? 'unreadable' : 'missing');
      const savedToken: string | null = await hostStore.readToken(CASCADE_HOST_ID);
      this.check('host.tokenRoundtrip', savedToken === MOCK_TEST_TOKEN,
        savedToken === null ? 'null' : `len=${savedToken.length}`);

      await hostStore.removeHost(CASCADE_HOST_ID);
      const afterRemove: StoredHostProfile[] | null = await hostStore.loadHosts();
      this.check('host.cascade.hostRemoved',
        afterRemove !== null && !containsHost(afterRemove, CASCADE_HOST_ID),
        afterRemove === null ? 'unreadable' : 'still present');
      const tokenAfterRemove: string | null = await hostStore.readToken(CASCADE_HOST_ID);
      this.check('host.cascade.tokenRemoved', tokenAfterRemove === null, 'still present');

      const restartedLatch: V2HostLatch = new V2HostLatch(kv);
      await restartedLatch.hydrate();
      this.check('latch.survivesHostRemoval', restartedLatch.isLatched(CASCADE_HOST_PK) === true,
        'latch removed');

      // 5) latch 持久化 + “读不到 ≠ 未锁定”
      const latch: V2HostLatch = new V2HostLatch(kv);
      await latch.hydrate();
      latch.latch(LATCH_PROBE_PK);
      await latch.settle();
      const latchRestarted: V2HostLatch = new V2HostLatch(kv);
      await latchRestarted.hydrate();
      this.check('latch.persisted', latchRestarted.isLatched(LATCH_PROBE_PK) === true, 'missing');

      const capLatch: V2HostLatch = new V2HostLatch(kv);
      await capLatch.hydrate();
      for (let i = 0; i < 130; i++) {
        capLatch.latch(`probe-cap-${i}`);
      }
      await capLatch.settle();
      const capRaw: string | null = await kv.getString(E2EE_V2_HOSTS_KEY);
      let capList: string[] = [];
      if (capRaw !== null) {
        capList = JSON.parse(capRaw) as string[];
      }
      this.check('latch.cap128',
        capList.length === 128 && capList[127] === 'probe-cap-129',
        `len=${capList.length}`);

      const failingLatch: V2HostLatch = new V2HostLatch(new ReadFailingKeyValueStore());
      await failingLatch.hydrate();
      this.check('latch.unreadableIsUnknown',
        failingLatch.isLatched('any-key') === null &&
        failingLatch.isLegacyDowngradeAllowed('any-key') === false,
        'treated as unlatched');

      if (latchRawBefore === null) {
        await kv.deleteKey(E2EE_V2_HOSTS_KEY);
      } else {
        await kv.putString(E2EE_V2_HOSTS_KEY, latchRawBefore);
      }

      // 6) 跨进程重启持久化（先 staged，重启后再 run）
      await this.probeRestart(kv, hostStore);

      this.log(`SUMMARY passed=${this.passed} failed=${this.failed}`);
    } catch (error) {
      this.failed = this.failed + 1;
      const err: Error = error as Error;
      this.log('FAIL probe threw: ' + err.message);
    }
    this.running = false;
  }

  build() {
    NavDestination() {
      Column({ space: 8 }) {
        Row({ space: 8 }) {
          Button(this.running ? 'Running...' : 'Run storage probe')
            .height($r('app.float.touch_min'))
            .enabled(!this.running)
            .onClick(() => {
              this.run();
            })
          Text(`passed=${this.passed} failed=${this.failed}`)
            .fontSize($r('app.float.text_body_small_size'))
            .fontColor(this.failed > 0 ? $r('app.color.status_red') : $r('app.color.status_green'))
        }
        .padding({ left: 12, right: 12, top: 8 })

        Scroll() {
          Text(this.results)
            .fontSize(12)
            .fontFamily('monospace')
            .width('100%')
            .padding(8)
            .textAlign(TextAlign.Start)
        }
        .layoutWeight(1)
        .width('100%')
        .backgroundColor($r('app.color.bg_panel'))
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.bg_base'))
    }
    .title('存储自检（M0-05）')
  }
}

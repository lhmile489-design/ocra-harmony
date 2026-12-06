import { hilog } from '@kit.PerformanceAnalysisKit';
import { common } from '@kit.AbilityKit';
import {
  DirectRpcClient,
  DirectRpcClientOptions,
  TransportConnectionState
} from '../core/transport/direct-rpc-client';
import { HandshakeFraming } from '../core/transport/handshake-types';
import { CallbackLatchGate } from '../core/transport/latch-gate-adapter';
import { CompatVerdictKind } from '../core/transport/protocol-version';
import { RpcResponse } from '../core/transport/rpc-envelope';
import {
  MOCK_DEVICE_TOKEN,
  MOCK_SERVER_ENDPOINT,
  MOCK_SERVER_PUBLIC_KEY_B64
} from '../core/transport/testing/MockServerFixture';
import { runV2HandshakeSelfTest } from '../core/transport/testing/V2HandshakeSelfTest';
import { PreferencesKeyValueStore } from '../core/store/PreferencesKeyValueStore';
import { V2HostLatch } from '../core/store/V2HostLatch';

const DOMAIN = 0x0004;
const TAG = 'TransportProbe';

/**
 * M0-06 设备自检页（工程脚手架，非设计稿页面）：
 * 连 ws://10.0.2.2:6769 Mock Server，验证 v2→4001→legacy 回退、鉴权、status.get、worktree.ps。
 * 只输出状态/错误码，不输出设备令牌。
 */
@ComponentV2
export struct TransportProbeContent {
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

  async run(): Promise<void> {
    this.results = '';
    this.passed = 0;
    this.failed = 0;
    this.running = true;
    this.log('M0-06 transport probe');

    let client: DirectRpcClient | null = null;
    try {
      const hostContext: common.Context | undefined = this.getUIContext().getHostContext();
      if (hostContext === undefined) {
        this.failed = this.failed + 1;
        this.log('FAIL context unavailable');
        this.running = false;
        return;
      }
      const kv: PreferencesKeyValueStore = await PreferencesKeyValueStore.create(hostContext);
      const latch: V2HostLatch = new V2HostLatch(kv);
      await latch.hydrate();
      this.check('latch.known-unlatched', latch.isLatched(MOCK_SERVER_PUBLIC_KEY_B64) === false,
        `${latch.isLatched(MOCK_SERVER_PUBLIC_KEY_B64)}`);

      const options = new DirectRpcClientOptions();
      options.endpoint = MOCK_SERVER_ENDPOINT;
      options.deviceToken = MOCK_DEVICE_TOKEN;
      options.serverPublicKeyB64 = MOCK_SERVER_PUBLIC_KEY_B64;
      const latchGate = new CallbackLatchGate(
        (): Promise<void> => latch.hydrate(),
        (key: string): boolean | null => latch.isLatched(key),
        (key: string): void => latch.latch(key)
      );
      client = new DirectRpcClient(options, latchGate);

      await client.connect();
      this.check('connection.state', client.getState() === TransportConnectionState.CONNECTED,
        client.getState());
      this.check('connection.legacy-fallback', client.getFraming() === HandshakeFraming.LEGACY,
        client.getFraming());
      this.check('latch.still-unlatched', latch.isLatched(MOCK_SERVER_PUBLIC_KEY_B64) === false,
        `${latch.isLatched(MOCK_SERVER_PUBLIC_KEY_B64)}`);

      const gate = await client.readVersionGate();
      this.check('version.status-readable', gate.statusReadable, 'status.get unreadable');
      this.check('version.compatible', gate.verdict.kind === CompatVerdictKind.OK,
        gate.verdict.kind);

      const status: RpcResponse = await client.request('status.get', undefined, 5_000);
      this.check('rpc.status.get', status.ok, status.error === undefined ? 'unknown' : status.error.code);

      const worktrees: RpcResponse = await client.request('worktree.ps', undefined, 5_000);
      this.check('rpc.worktree.ps', worktrees.ok,
        worktrees.error === undefined ? 'unknown' : worktrees.error.code);

      const v2 = await runV2HandshakeSelfTest(MOCK_DEVICE_TOKEN);
      this.check('v2.readyAccepted', v2.readyAccepted, v2.detail);
      this.check('v2.authFrameValid', v2.authFrameValid, v2.detail);
      this.check('v2.authReplyAccepted', v2.authReplyAccepted, v2.detail);
      this.check('v2.dataSealRoundtrip', v2.dataRoundtrip, v2.detail);
      this.check('v2.wrongReadyRejected', v2.wrongReadyRejected, v2.detail);
      this.check('v2.wrongTranscriptRejected', v2.wrongTranscriptRejected, v2.detail);

      this.log(`SUMMARY passed=${this.passed} failed=${this.failed}`);
    } catch (error) {
      this.failed = this.failed + 1;
      this.log('FAIL probe threw: ' + (error as Error).message);
    } finally {
      if (client !== null) {
        client.close();
      }
      this.running = false;
    }
  }

  build() {
    NavDestination() {
      Column({ space: 8 }) {
        Row({ space: 8 }) {
          Button(this.running ? 'Running...' : 'Run transport probe')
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
    .title('传输自检（M0-06）')
  }
}

import { common } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { getPairingRuntime, PairingRuntime } from '../features/pairing/PairingRuntime';
import {
  RelayHostConnectionArgs,
  probeHostViaRelay
} from '../features/hosts/RelayHostConnection';
import { StoredHostProfile } from '../core/store/HostProfile';
import { RelayCredentialState } from '../core/store/RelayCredentialStore';

const DOMAIN = 0x0004;
const TAG = 'RelayProbe';

class RelayProbeHost {
  id: string = '';
  name: string = '';
  credentialState: string = '';
  version: number = 0;
}

/**
 * M4-02B 设备自检页（工程脚手架，非设计稿页面）：
 * 对已有 Relay 凭据的主机执行 Director resolve + relay resume 连接 + status.get。
 * 只输出状态/版本/关闭码，不输出 token。
 */
@ComponentV2
export struct RelayProbeContent {
  @Local results: string = '';
  @Local running: boolean = false;
  @Local hosts: RelayProbeHost[] = [];

  private log(line: string): void {
    this.results = this.results + line + '\n';
    hilog.info(DOMAIN, TAG, '%{public}s', line);
  }

  aboutToAppear(): void {
    this.refreshHosts();
  }

  private async refreshHosts(): Promise<void> {
    try {
      const context = this.getUIContext().getHostContext() as common.Context;
      const runtime: PairingRuntime = await getPairingRuntime(context);
      const stored: StoredHostProfile[] | null = await runtime.hosts.loadHosts();
      const next: RelayProbeHost[] = [];
      if (stored !== null) {
        for (let i = 0; i < stored.length; i++) {
          const credential = await runtime.relay.readCredential(stored[i].id);
          if (credential.state === RelayCredentialState.OK && credential.credential !== null) {
            const item = new RelayProbeHost();
            item.id = stored[i].id;
            item.name = stored[i].name;
            item.credentialState = credential.state;
            item.version = credential.credential.current.version;
            next.push(item);
          }
        }
      }
      this.hosts = next;
      this.log(next.length === 0
        ? '没有带 Relay 凭据的主机。'
        : `找到 ${next.length} 台可测试主机。`);
    } catch (error) {
      this.log(`读取主机失败: ${(error as Error).message}`);
    }
  }

  private async probe(hostId: string): Promise<void> {
    if (this.running) {
      return;
    }
    this.running = true;
    this.log(`--- ${hostId} ---`);
    try {
      const context = this.getUIContext().getHostContext() as common.Context;
      const runtime: PairingRuntime = await getPairingRuntime(context);
      const args = new RelayHostConnectionArgs();
      args.hostId = hostId;
      args.hosts = runtime.hosts;
      args.relayStore = runtime.relay;
      args.socketFactory = runtime.relaySocketFactory;
      args.cryptoFactory = runtime.relayCryptoFactory;
      args.http = runtime.relayHttp;
      const result = await probeHostViaRelay(args);
      this.log(`PASS relay connected; cell=${result.endpoint.cellUrl}; ` +
        `credential=v${result.credentialVersion} ${result.acceptedAs}; ` +
        `lease=${result.hello === null ? 0 : result.hello.leaseExpiresAt}`);
    } catch (error) {
      this.log(`FAIL ${(error as Error).message}`);
    } finally {
      this.running = false;
    }
  }

  build() {
    NavDestination() {
      Scroll() {
        Column({ space: 12 }) {
          Text('Relay 自检（调试页）')
            .fontSize(18)
            .fontWeight(FontWeight.Medium)
            .width('100%')

          Button(this.running ? '运行中…' : '刷新主机')
            .width('100%')
            .height(44)
            .enabled(!this.running)
            .onClick(() => {
              this.results = '';
              this.refreshHosts();
            })

          ForEach(this.hosts, (host: RelayProbeHost) => {
            Column({ space: 6 }) {
              Text(`${host.name} (${host.id})`)
                .fontSize(14)
                .width('100%')
              Text(`Relay 凭据 v${host.version}`)
                .fontSize(12)
                .fontColor($r('app.color.text_secondary'))
                .width('100%')
              Button('Resume 连接 + status.get')
                .width('100%')
                .height(40)
                .enabled(!this.running)
                .onClick(() => {
                  this.probe(host.id);
                })
            }
            .width('100%')
            .padding(12)
            .borderRadius(8)
            .backgroundColor($r('app.color.surface_bright'))
          }, (host: RelayProbeHost) => host.id)

          Text(this.results)
            .fontSize(12)
            .fontFamily('monospace')
            .width('100%')
        }
        .width('100%')
        .padding(16)
      }
      .width('100%')
      .height('100%')
    }
  }
}

/**
 * M3-05 故障排查（B1-19）与连接日志入口。
 */
import { common } from '@kit.AbilityKit';
import { connection, webSocket } from '@kit.NetworkKit';
import { promptAction } from '@kit.ArkUI';
import { AppI18n } from '../../core/i18n/AppI18n';
import { StoredHostProfile } from '../../core/store/HostProfile';
import { getPairingRuntime } from '../pairing/PairingRuntime';

class CheckRow {
  label: string = '';
  status: string = 'pass';
  detail: string = '';
}

class IssueRow {
  id: string = '';
  title: string = '';
  steps: string[] = [];
}

const ISSUE_IDS: string[] = ['wifi', 'firewall', 'desktop', 'timeout', 'tailscale', 'vpn', 'notifications'];

function issueTitle(id: string): string {
  return AppI18n.text(`troubleshoot_issue_${id}`);
}

@ComponentV2
export struct TroubleshootContent {
  @Param pathStack: NavPathStack = new NavPathStack();
  @Local checks: CheckRow[] = [];
  @Local running: boolean = false;
  @Local issue: string = '';
  private hosts: StoredHostProfile[] = [];

  aboutToAppear(): void {
    this.loadHosts();
  }

  private async loadHosts(): Promise<void> {
    try {
      const runtime = await getPairingRuntime(getContext(this) as common.Context);
      const hosts = await runtime.hosts.loadHosts();
      this.hosts = hosts === null ? [] : hosts;
    } catch (error) {
      this.hosts = [];
    }
  }

  private toast(message: string): void {
    try {
      promptAction.showToast({ message: message, duration: 1500 });
    } catch (error) {
      // Toast 失败不阻断排障。
    }
  }

  private async checkNetwork(): Promise<boolean> {
    try {
      const net = await connection.getDefaultNet();
      return net !== undefined && net.netId !== 0;
    } catch (error) {
      return false;
    }
  }

  private checkHost(endpoint: string): Promise<boolean> {
    return new Promise<boolean>((resolve: (value: boolean) => void): void => {
      const ws = webSocket.createWebSocket();
      let settled = false;
      const timer = setTimeout((): void => {
        if (!settled) {
          settled = true;
          try { ws.close(); } catch (error) {}
          resolve(false);
        }
      }, 4000);
      const finish = (value: boolean): void => {
        if (settled) {
          return;
        }
        settled = true;
        clearTimeout(timer);
        try { ws.close(); } catch (error) {}
        resolve(value);
      };
      ws.on('open', (): void => finish(true));
      ws.on('error', (): void => finish(false));
      ws.connect(endpoint, (error): void => {
        if (error) {
          finish(false);
        }
      });
    });
  }

  private async runChecks(): Promise<void> {
    if (this.running) {
      return;
    }
    this.running = true;
    this.checks = [];
    const paired = new CheckRow();
    paired.label = AppI18n.text('troubleshoot_paired');
    paired.status = this.hosts.length > 0 ? 'pass' : 'fail';
    paired.detail = this.hosts.length > 0
      ? AppI18n.text('troubleshoot_paired_count', this.hosts.length)
      : AppI18n.text('troubleshoot_no_hosts');
    this.checks.push(paired);

    const network = new CheckRow();
    network.label = AppI18n.text('troubleshoot_network');
    network.status = (await this.checkNetwork()) ? 'pass' : 'fail';
    network.detail = network.status === 'pass'
      ? AppI18n.text('troubleshoot_connected')
      : AppI18n.text('troubleshoot_no_connection');
    this.checks.push(network);

    for (const host of this.hosts) {
      const reachable = await this.checkHost(host.endpoint);
      const row = new CheckRow();
      row.label = host.name;
      row.status = reachable ? 'pass' : 'fail';
      row.detail = reachable
        ? AppI18n.text('troubleshoot_host_reachable')
        : AppI18n.text('troubleshoot_host_unreachable');
      this.checks.push(row);
    }
    this.running = false;
  }

  private issueSteps(id: string): string[] {
    const steps: string[] = [];
    if (id === 'wifi') {
      steps.push(AppI18n.text('troubleshoot_wifi_step1'));
      steps.push(AppI18n.text('troubleshoot_wifi_step2'));
    } else if (id === 'firewall') {
      steps.push(AppI18n.text('troubleshoot_firewall_step1'));
      steps.push(AppI18n.text('troubleshoot_firewall_step2'));
    } else if (id === 'desktop') {
      steps.push(AppI18n.text('troubleshoot_desktop_step1'));
      steps.push(AppI18n.text('troubleshoot_desktop_step2'));
    } else if (id === 'timeout') {
      steps.push(AppI18n.text('troubleshoot_timeout_step1'));
      steps.push(AppI18n.text('troubleshoot_timeout_step2'));
    } else if (id === 'tailscale') {
      steps.push(AppI18n.text('troubleshoot_tailscale_step1'));
      steps.push(AppI18n.text('troubleshoot_tailscale_step2'));
    } else if (id === 'vpn') {
      steps.push(AppI18n.text('troubleshoot_vpn_step1'));
    } else {
      steps.push(AppI18n.text('troubleshoot_notifications_step1'));
    }
    return steps;
  }

  private statusColor(status: string): Resource {
    return status === 'pass' ? $r('app.color.status_green')
      : $r('app.color.status_red');
  }

  build() {
    NavDestination() {
      Scroll() {
        Column({ space: 16 }) {
          Column() {
            Row() {
              Text(AppI18n.text('troubleshoot_run'))
                .fontSize($r('app.float.text_body_size'))
                .fontColor($r('app.color.accent_blue'))
              Blank()
              if (this.running) {
                LoadingProgress().width(20).height(20).color($r('app.color.text_secondary'))
              }
            }
            .width('100%')
            .height(56)
            .padding({ left: 16, right: 16 })
            .onClick(() => {
              this.runChecks();
            })
            ForEach(this.checks, (check: CheckRow) => {
              Divider().strokeWidth(0.5).color($r('app.color.border_subtle')).margin({ left: 16 })
              Row({ space: 12 }) {
                Column()
                  .width(8)
                  .height(8)
                  .borderRadius(4)
                  .backgroundColor(this.statusColor(check.status))
                Column({ space: 2 }) {
                  Text(check.label)
                    .fontSize($r('app.float.text_body_size'))
                    .fontColor($r('app.color.text_primary'))
                  Text(check.detail)
                    .fontSize($r('app.float.text_body_small_size'))
                    .fontColor($r('app.color.text_muted'))
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)
              }
              .width('100%')
              .padding({ left: 16, right: 16, top: 10, bottom: 10 })
            }, (check: CheckRow) => `${check.label}-${check.status}-${check.detail}`)
          }
          .width('100%')
          .backgroundColor($r('app.color.bg_panel'))
          .borderRadius($r('app.float.radius_surface'))

          Column() {
            Row() {
              Text(AppI18n.text('troubleshoot_connection_log'))
                .fontSize($r('app.float.text_body_size'))
                .fontColor($r('app.color.text_primary'))
                .layoutWeight(1)
              SymbolGlyph($r('sys.symbol.chevron_right'))
                .fontSize(16)
                .fontColor([$r('app.color.text_muted')])
            }
            .width('100%')
            .height(52)
            .padding({ left: 16, right: 16 })
            .onClick(() => {
              this.pathStack.pushPath({ name: 'ConnectionLog' });
            })
          }
          .width('100%')
          .backgroundColor($r('app.color.bg_panel'))
          .borderRadius($r('app.float.radius_surface'))

          Column() {
            Text(AppI18n.text('troubleshoot_common'))
              .fontSize($r('app.float.text_body_small_size'))
              .fontColor($r('app.color.text_secondary'))
              .width('100%')
              .padding({ left: 16, right: 16, top: 12, bottom: 4 })
            ForEach(ISSUE_IDS, (id: string) => {
              Row() {
                Text(issueTitle(id))
                  .fontSize($r('app.float.text_body_size'))
                  .fontColor($r('app.color.text_primary'))
                  .layoutWeight(1)
                SymbolGlyph($r('sys.symbol.chevron_right'))
                  .fontSize(16)
                  .fontColor([$r('app.color.text_muted')])
              }
              .width('100%')
              .height(52)
              .padding({ left: 16, right: 16 })
              .onClick(() => {
                this.issue = id;
              })
            }, (id: string) => id)
          }
          .width('100%')
          .backgroundColor($r('app.color.bg_panel'))
          .borderRadius($r('app.float.radius_surface'))
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 16, bottom: 32 })
      }
      .width('100%')
      .height('100%')
      .scrollBar(BarState.Off)
      .backgroundColor($r('app.color.bg_base'))

      if (this.issue.length > 0) {
        Stack() {
          Column()
            .width('100%')
            .height('100%')
            .backgroundColor('#66000000')
            .onClick(() => {
              this.issue = '';
            })
          Column({ space: 12 }) {
            Text(issueTitle(this.issue))
              .fontSize($r('app.float.text_title_size'))
              .fontWeight(600)
              .fontColor($r('app.color.text_primary'))
            ForEach(this.issueSteps(this.issue), (step: string) => {
              Text(step)
                .fontSize($r('app.float.text_body_size'))
                .fontColor($r('app.color.text_secondary'))
                .width('100%')
            }, (step: string) => step)
            Button(AppI18n.text('troubleshoot_close'))
              .width('100%')
              .height(44)
              .backgroundColor($r('app.color.bg_raised'))
              .fontColor($r('app.color.text_primary'))
              .onClick(() => {
                this.issue = '';
              })
          }
          .width('86%')
          .padding(20)
          .backgroundColor($r('app.color.sheet_surface'))
          .borderRadius($r('app.float.radius_floating'))
          .alignItems(HorizontalAlign.Start)
        }
        .width('100%')
        .height('100%')
      }
    }
    .title(AppI18n.text('settings_troubleshoot'))
    .backgroundColor($r('app.color.bg_base'))
  }
}

/**
 * M3-05 连接日志（B1-21）：脱敏事件、复制报告。
 */
import { common } from '@kit.AbilityKit';
import { pasteboard } from '@kit.BasicServicesKit';
import { promptAction } from '@kit.ArkUI';
import { AppI18n } from '../../core/i18n/AppI18n';
import { ConnectionLogEntry, ConnectionLogStore } from '../../core/diagnostics/ConnectionLogStore';
import { StoredHostProfile } from '../../core/store/HostProfile';
import { getPairingRuntime } from '../pairing/PairingRuntime';
import { connectionPathLabel } from '../hosts/ConnectionPathLabel';

@ComponentV2
export struct ConnectionLogContent {
  @Param pathStack: NavPathStack = new NavPathStack();
  @Local hosts: StoredHostProfile[] = [];
  @Local selectedIndex: number = 0;
  @Local entries: ConnectionLogEntry[] = [];
  @Local loading: boolean = true;
  @Local status: string = '';
  @Local selectedPath: string = '';

  aboutToAppear(): void {
    this.load();
  }

  private async load(): Promise<void> {
    const context = getContext(this) as common.Context;
    try {
      const runtime = await getPairingRuntime(context);
      const hosts = await runtime.hosts.loadHosts();
      this.hosts = hosts === null ? [] : hosts;
      if (this.hosts.length > 0) {
        const snapshot = runtime.connections.getSnapshot(this.hosts[0].id);
        this.selectedPath = snapshot === null ? '' : snapshot.path;
        this.status = this.selectedPath.length > 0
          ? connectionPathLabel(this.selectedPath)
          : AppI18n.text('connection_status_unknown');
        this.entries = await ConnectionLogStore.read(this.hosts[0].id);
      } else {
        this.selectedPath = '';
        this.status = AppI18n.text('connection_no_hosts');
        this.entries = await ConnectionLogStore.read('app');
      }
    } catch (error) {
      this.entries = [];
    }
    this.loading = false;
  }

  private async selectHost(): Promise<void> {
    if (this.hosts.length < 2) {
      return;
    }
    this.selectedIndex = (this.selectedIndex + 1) % this.hosts.length;
    this.entries = await ConnectionLogStore.read(this.hosts[this.selectedIndex].id);
    const runtime = await getPairingRuntime(getContext(this) as common.Context);
    const snapshot = runtime.connections.getSnapshot(this.hosts[this.selectedIndex].id);
    this.selectedPath = snapshot === null ? '' : snapshot.path;
    this.status = this.selectedPath.length > 0
      ? connectionPathLabel(this.selectedPath)
      : AppI18n.text('connection_status_unknown');
  }

  private formatTime(ts: number): string {
    const date = new Date(ts);
    return `${date.getHours().toString().padStart(2, '0')}:${date.getMinutes().toString().padStart(2, '0')}:${date.getSeconds().toString().padStart(2, '0')}`;
  }

  private report(): string {
    const lines: string[] = [];
    const hostName = this.hosts.length > 0 ? this.hosts[this.selectedIndex].name : 'app';
    const hostLine = this.selectedPath.length > 0
      ? `${hostName} (${connectionPathLabel(this.selectedPath)})`
      : hostName;
    lines.push('Orca Harmony connection diagnostics');
    lines.push(`Host: ${hostLine}`);
    lines.push(`Generated: ${new Date().toISOString()}`);
    lines.push('');
    if (this.entries.length === 0) {
      lines.push('No connection events recorded.');
    }
    for (const entry of this.entries) {
      lines.push(`${this.formatTime(entry.ts)} [${entry.level}] ${entry.code} ${entry.message} ${entry.detail}`);
    }
    return lines.join('\n');
  }

  private async copyReport(): Promise<void> {
    try {
      const data = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, this.report());
      await pasteboard.getSystemPasteboard().setData(data);
      promptAction.showToast({ message: AppI18n.text('connection_copied'), duration: 1500 });
    } catch (error) {
      promptAction.showToast({ message: AppI18n.text('connection_copy_failed'), duration: 1500 });
    }
  }

  private levelColor(level: string): Resource {
    if (level === 'success') {
      return $r('app.color.status_green');
    }
    if (level === 'warn') {
      return $r('app.color.status_amber');
    }
    if (level === 'error') {
      return $r('app.color.status_red');
    }
    return $r('app.color.text_secondary');
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Text(this.hosts.length > 0 ? this.hosts[this.selectedIndex].name : AppI18n.text('connection_app'))
            .fontSize($r('app.float.text_body_size'))
            .fontWeight(600)
            .fontColor($r('app.color.text_primary'))
          if (this.hosts.length > 1) {
            SymbolGlyph($r('sys.symbol.chevron_down'))
              .fontSize(14)
              .fontColor([$r('app.color.text_secondary')])
              .margin({ left: 4 })
          }
          Blank()
          Text(this.status)
            .fontSize($r('app.float.text_body_small_size'))
            .fontColor($r('app.color.text_secondary'))
        }
        .width('100%')
        .height(48)
        .padding({ left: 16, right: 16 })
        .onClick(() => this.selectHost())

        if (this.loading) {
          Column() {
            LoadingProgress().width(28).height(28).color($r('app.color.text_secondary'))
          }
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center)
        } else {
          Scroll() {
            Column({ space: 6 }) {
              if (this.entries.length === 0) {
                Text(AppI18n.text('connection_empty'))
                  .fontSize($r('app.float.text_body_small_size'))
                  .fontColor($r('app.color.text_muted'))
                  .width('100%')
                  .padding(16)
              }
              ForEach(this.entries, (entry: ConnectionLogEntry) => {
                Row({ space: 8 }) {
                  Text(this.formatTime(entry.ts))
                    .fontSize(12)
                    .fontColor($r('app.color.text_muted'))
                  Text(entry.code.length > 0 ? entry.code : entry.message)
                    .fontSize(12)
                    .fontColor(this.levelColor(entry.level))
                    .layoutWeight(1)
                }
                .width('100%')
                .padding({ left: 16, right: 16, top: 6, bottom: 6 })
                if (entry.detail.length > 0) {
                  Text(entry.detail)
                    .fontSize(11)
                    .fontColor($r('app.color.text_secondary'))
                    .width('100%')
                    .padding({ left: 16, right: 16, bottom: 6 })
                }
              }, (entry: ConnectionLogEntry) => entry.id)
            }
            .width('100%')
            .padding({ top: 8, bottom: 16 })
          }
          .layoutWeight(1)
          .scrollBar(BarState.Off)
        }

        Column({ space: 8 }) {
          Button(AppI18n.text('connection_copy_report'))
            .width('100%')
            .height(44)
            .backgroundColor($r('app.color.bg_raised'))
            .fontColor($r('app.color.text_primary'))
            .borderRadius($r('app.float.radius_control'))
            .onClick(() => this.copyReport())
          Text(AppI18n.text('connection_redacted'))
            .fontSize(11)
            .fontColor($r('app.color.text_muted'))
            .width('100%')
        }
        .width('100%')
        .padding(16)
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.bg_base'))
    }
    .title(AppI18n.text('troubleshoot_connection_log'))
    .backgroundColor($r('app.color.bg_base'))
  }
}

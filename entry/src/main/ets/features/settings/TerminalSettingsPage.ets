/**
 * M3-04 终端设置（B1-17）与终端按键（B1-18）。
 */
import { common } from '@kit.AbilityKit';
import { promptAction } from '@kit.ArkUI';
import { AppI18n } from '../../core/i18n/AppI18n';
import {
  DEFAULT_TEXT_SCALE,
  TERMINAL_MAX_FONT_PX,
  TERMINAL_MIN_FONT_PX,
  TerminalCustomKey,
  TerminalFontId,
  TerminalFontStyle,
  TerminalKeyDef,
  TerminalPreferences,
  TERMINAL_BUILT_IN_KEYS
} from '../../core/settings/TerminalPreferences';
import { LogicalRpcClient } from '../../core/transport/logical-rpc-client';
import { RpcResponse } from '../../core/transport/rpc-envelope';
import { StoredHostProfile } from '../../core/store/HostProfile';
import { getPairingRuntime } from '../pairing/PairingRuntime';

class AutoRestoreParams {
  ms: number | null = null;
}

class RestoreOption {
  label: string = '';
  ms: number | null = null;
}

const RESTORE_OPTIONS: RestoreOption[] = [
  { label: 'auto_restore_phone', ms: null },
  { label: 'auto_restore_1m', ms: 60_000 },
  { label: 'auto_restore_5m', ms: 300_000 },
  { label: 'auto_restore_30m', ms: 1_800_000 }
];

function fontLabel(font: TerminalFontId): string {
  switch (font) {
    case 'courier-new': return 'Courier New';
    case 'jetbrains-mono': return 'JetBrains Mono';
    case 'fira-code': return 'Fira Code';
    case 'geist-mono': return 'Geist Mono';
    default: return AppI18n.text('terminal_font_system');
  }
}

function restoreLabel(ms: number | null): string {
  for (const option of RESTORE_OPTIONS) {
    if (option.ms === ms) {
      return AppI18n.text(option.label);
    }
  }
  return AppI18n.text('auto_restore_phone');
}

@ComponentV2
export struct TerminalSettingsContent {
  @Param pathStack: NavPathStack = new NavPathStack();
  @Local textScale: number = DEFAULT_TEXT_SCALE;
  @Local fontStyle: TerminalFontStyle = new TerminalFontStyle();
  @Local hosts: StoredHostProfile[] = [];
  @Local restoreByHost: Map<string, number | null> = new Map<string, number | null>();
  @Local onlineHostIds: Set<string> = new Set<string>();
  @Local loading: boolean = true;
  private clients: Map<string, LogicalRpcClient> = new Map<string, LogicalRpcClient>();

  aboutToAppear(): void {
    this.load();
  }

  private toast(message: string): void {
    try {
      promptAction.showToast({ message: message, duration: 1500 });
    } catch (error) {
      // Toast 失败不阻断设置。
    }
  }

  private async load(): Promise<void> {
    const context = getContext(this) as common.Context;
    this.textScale = await TerminalPreferences.textScale(context);
    this.fontStyle = await TerminalPreferences.fontStyle(context);
    try {
      const runtime = await getPairingRuntime(context);
      const hosts = await runtime.hosts.loadHosts();
      this.hosts = hosts === null ? [] : hosts;
      for (const host of this.hosts) {
        const client = runtime.connections.getClient(host.id);
        if (client !== null) {
          this.clients.set(host.id, client);
          this.onlineHostIds.add(host.id);
          try {
            const response: RpcResponse = await client.request('terminal.getAutoRestoreFit', undefined, 4000);
            const record = response.result as Record<string, Object> | undefined;
            const ms = record === undefined ? undefined : record['ms'];
            this.restoreByHost.set(host.id, typeof ms === 'number' ? ms as number : null);
          } catch (error) {
            // 主机不支持时按手机尺寸显示。
          }
        }
      }
    } catch (error) {
      this.toast(AppI18n.text('terminal_load_failed'));
    }
    this.loading = false;
  }

  private previewPx(): number {
    return Math.min(TERMINAL_MAX_FONT_PX, Math.max(TERMINAL_MIN_FONT_PX, Math.round(13 * this.textScale)));
  }

  private previewColumns(): number {
    return Math.max(10, Math.round(46 * 13 / this.previewPx()));
  }

  private async chooseFont(font: TerminalFontId): Promise<void> {
    this.fontStyle.font = font;
    await TerminalPreferences.saveFontStyle(getContext(this) as common.Context, this.fontStyle);
  }

  private async chooseLineHeight(value: number): Promise<void> {
    this.fontStyle.lineHeight = value;
    await TerminalPreferences.saveFontStyle(getContext(this) as common.Context, this.fontStyle);
  }

  private async chooseWeight(value: number): Promise<void> {
    this.fontStyle.weight = value;
    await TerminalPreferences.saveFontStyle(getContext(this) as common.Context, this.fontStyle);
  }

  private async commitScale(value: number): Promise<void> {
    const scale = Math.min(TERMINAL_MAX_FONT_PX, Math.max(TERMINAL_MIN_FONT_PX, value)) / 13;
    this.textScale = scale;
    await TerminalPreferences.saveTextScale(getContext(this) as common.Context, scale);
  }

  private async cycleRestore(host: StoredHostProfile): Promise<void> {
    const client = this.clients.get(host.id);
    if (client === undefined) {
      return;
    }
    const current = this.restoreByHost.get(host.id);
    let index = 0;
    for (let i = 0; i < RESTORE_OPTIONS.length; i++) {
      if (RESTORE_OPTIONS[i].ms === current) {
        index = i;
        break;
      }
    }
    const next = RESTORE_OPTIONS[(index + 1) % RESTORE_OPTIONS.length];
    this.restoreByHost.set(host.id, next.ms);
    const params = new AutoRestoreParams();
    params.ms = next.ms;
    try {
      const response = await client.request('terminal.setAutoRestoreFit', params, 5000);
      if (!response.ok) {
        this.restoreByHost.set(host.id, current ?? null);
        this.toast(AppI18n.text('terminal_save_failed'));
      }
    } catch (error) {
      this.restoreByHost.set(host.id, current ?? null);
      this.toast(AppI18n.text('terminal_save_failed'));
    }
  }

  @Builder
  menuItem(label: string, action: () => void) {
    Row() {
      Text(label)
        .fontSize($r('app.float.text_body_size'))
        .fontColor($r('app.color.text_primary'))
      Blank()
    }
    .width('100%')
    .height(44)
    .padding({ left: 12, right: 12 })
    .onClick(action)
  }

  @Builder
  fontMenu() {
    Column() {
      this.menuItem('System mono', () => this.chooseFont('system'))
      this.menuItem('Courier New', () => this.chooseFont('courier-new'))
      this.menuItem('JetBrains Mono', () => this.chooseFont('jetbrains-mono'))
      this.menuItem('Fira Code', () => this.chooseFont('fira-code'))
      this.menuItem('Geist Mono', () => this.chooseFont('geist-mono'))
    }
    .width(220)
    .padding(8)
    .backgroundColor($r('app.color.sheet_surface'))
    .borderRadius($r('app.float.radius_surface'))
  }

  @Builder
  segment(label: string, selected: boolean, action: () => void) {
    Text(label)
      .fontSize($r('app.float.text_body_small_size'))
      .fontWeight(selected ? 600 : 400)
      .fontColor($r('app.color.text_primary'))
      .height(34)
      .layoutWeight(1)
      .textAlign(TextAlign.Center)
      .borderRadius($r('app.float.radius_control'))
      .backgroundColor(selected ? $r('app.color.bg_raised') : Color.Transparent)
      .onClick(action)
  }

  @Builder
  row(label: string, value: string, action: () => void, enabled: boolean = true) {
    Row({ space: 12 }) {
      Text(label)
        .fontSize($r('app.float.text_body_size'))
        .fontColor(enabled ? $r('app.color.text_primary') : $r('app.color.text_muted'))
        .layoutWeight(1)
      Text(value)
        .fontSize($r('app.float.text_body_small_size'))
        .fontColor($r('app.color.text_muted'))
      SymbolGlyph($r('sys.symbol.chevron_right'))
        .fontSize(16)
        .fontColor([$r('app.color.text_muted')])
    }
    .width('100%')
    .height(52)
    .padding({ left: 16, right: 16 })
    .onClick(() => {
      if (enabled) {
        action();
      }
    })
  }

  build() {
    NavDestination() {
      Scroll() {
        Column({ space: 16 }) {
          Column({ space: 4 }) {
            Text('$ claude --resume')
              .fontSize(13)
              .fontColor('#c0caf5')
              .width('100%')
            Text(`[ok] ${this.previewColumns()} ${AppI18n.text('terminal_columns')} · ${AppI18n.text('terminal_preview')}`)
              .fontSize(12)
              .fontColor('#9ece6a')
              .width('100%')
            Text('~/orca/worktrees/manta-1')
              .fontSize(11)
              .fontColor('#a9b1d6')
              .width('100%')
          }
          .width('100%')
          .padding(12)
          .backgroundColor('#1a1b26')
          .borderRadius($r('app.float.radius_surface'))

          Column() {
            Row({ space: 12 }) {
              Text(AppI18n.text('terminal_font'))
                .fontSize($r('app.float.text_body_size'))
                .fontColor($r('app.color.text_primary'))
                .layoutWeight(1)
              Text(fontLabel(this.fontStyle.font))
                .fontSize($r('app.float.text_body_small_size'))
                .fontColor($r('app.color.text_muted'))
              SymbolGlyph($r('sys.symbol.chevron_right'))
                .fontSize(16)
                .fontColor([$r('app.color.text_muted')])
            }
            .width('100%')
            .height(52)
            .padding({ left: 16, right: 16 })
            .bindMenu(this.fontMenu)

            Divider().strokeWidth(0.5).color($r('app.color.border_subtle')).margin({ left: 16 })
            Column({ space: 8 }) {
              Row() {
                Text(AppI18n.text('terminal_size'))
                  .fontSize($r('app.float.text_body_size'))
                  .fontColor($r('app.color.text_primary'))
                Blank()
                Text(`${this.previewPx()} ${AppI18n.text('terminal_pt')}`)
                  .fontSize($r('app.float.text_body_small_size'))
                  .fontColor($r('app.color.text_muted'))
              }
              .width('100%')
              Slider({
                value: this.previewPx(),
                min: TERMINAL_MIN_FONT_PX,
                max: TERMINAL_MAX_FONT_PX,
                step: 1,
                style: SliderStyle.OutSet
              })
                .width('100%')
                .selectedColor($r('app.color.accent_blue'))
                .trackColor($r('app.color.bg_raised'))
                .blockColor(Color.White)
                .onChange((value: number, mode: SliderChangeMode) => {
                  this.textScale = value / 13;
                  if (mode === SliderChangeMode.End) {
                    this.commitScale(value);
                  }
                })
            }
            .width('100%')
            .padding({ left: 16, right: 16, top: 4, bottom: 8 })

            Divider().strokeWidth(0.5).color($r('app.color.border_subtle')).margin({ left: 16 })
            Column({ space: 8 }) {
              Text(AppI18n.text('terminal_line_spacing'))
                .fontSize($r('app.float.text_body_size'))
                .fontColor($r('app.color.text_primary'))
                .width('100%')
              Row({ space: 4 }) {
                ForEach([1, 1.15, 1.3], (value: number) => {
                  this.segment(
                    value === 1 ? AppI18n.text('terminal_tight')
                      : value === 1.15 ? AppI18n.text('terminal_normal')
                        : AppI18n.text('terminal_roomy'),
                    this.fontStyle.lineHeight === value,
                    () => this.chooseLineHeight(value)
                  )
                }, (value: number) => `lh-${value}-${this.fontStyle.lineHeight}`)
              }
              .width('100%')
              .padding(4)
              .backgroundColor($r('app.color.bg_panel'))
              .borderRadius($r('app.float.radius_control'))
            }
            .width('100%')
            .padding({ left: 16, right: 16, top: 8, bottom: 8 })

            Divider().strokeWidth(0.5).color($r('app.color.border_subtle')).margin({ left: 16 })
            Column({ space: 8 }) {
              Text(AppI18n.text('terminal_weight'))
                .fontSize($r('app.float.text_body_size'))
                .fontColor($r('app.color.text_primary'))
                .width('100%')
              Row({ space: 4 }) {
                ForEach([300, 400, 500], (value: number) => {
                  this.segment(
                    value === 300 ? AppI18n.text('terminal_weight_light')
                      : value === 400 ? AppI18n.text('terminal_weight_regular')
                        : AppI18n.text('terminal_weight_medium'),
                    this.fontStyle.weight === value,
                    () => this.chooseWeight(value)
                  )
                }, (value: number) => `w-${value}-${this.fontStyle.weight}`)
              }
              .width('100%')
              .padding(4)
              .backgroundColor($r('app.color.bg_panel'))
              .borderRadius($r('app.float.radius_control'))
            }
            .width('100%')
            .padding({ left: 16, right: 16, top: 8, bottom: 12 })

            Divider().strokeWidth(0.5).color($r('app.color.border_subtle')).margin({ left: 16 })
            this.row(AppI18n.text('terminal_keys'), '', () => {
              this.pathStack.pushPath({ name: 'TerminalKeys' });
            })
          }
          .width('100%')
          .backgroundColor($r('app.color.bg_panel'))
          .borderRadius($r('app.float.radius_surface'))

          Column({ space: 8 }) {
            Text(AppI18n.text('terminal_restore_heading'))
              .fontSize($r('app.float.text_body_small_size'))
              .fontColor($r('app.color.text_secondary'))
              .width('100%')
            if (this.loading) {
              LoadingProgress().width(24).height(24).color($r('app.color.text_secondary'))
            } else if (this.hosts.length === 0) {
              Text(AppI18n.text('terminal_no_hosts'))
                .fontSize($r('app.float.text_body_small_size'))
                .fontColor($r('app.color.text_muted'))
            } else {
              ForEach(this.hosts, (host: StoredHostProfile) => {
                this.row(
                  host.name,
                  this.clients.has(host.id)
                    ? restoreLabel(this.restoreByHost.get(host.id) ?? null)
                    : AppI18n.text('terminal_offline'),
                  () => this.cycleRestore(host),
                  this.clients.has(host.id)
                )
              }, (host: StoredHostProfile) => `${host.id}-${this.clients.has(host.id)}-${this.restoreByHost.get(host.id)}`)
            }
            Text(AppI18n.text('terminal_restore_hint'))
              .fontSize($r('app.float.text_body_small_size'))
              .fontColor($r('app.color.text_muted'))
              .width('100%')
          }
          .width('100%')
          .padding(16)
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
    }
    .title(AppI18n.text('settings_terminal'))
    .backgroundColor($r('app.color.bg_base'))
  }
}

@ComponentV2
export struct TerminalKeysContent {
  @Param pathStack: NavPathStack = new NavPathStack();
  @Local layoutKeys: TerminalKeyDef[] = TERMINAL_BUILT_IN_KEYS.slice();
  @Local visibleIds: string[] = [];
  @Local customKeys: TerminalCustomKey[] = [];
  @Local addVisible: boolean = false;
  @Local newLabel: string = '';
  @Local newBytes: string = '';
  @Local newEnter: boolean = false;

  aboutToAppear(): void {
    this.load();
  }

  private toast(message: string): void {
    try {
      promptAction.showToast({ message: message, duration: 1500 });
    } catch (error) {
      // Toast 失败不阻断设置。
    }
  }

  private async load(): Promise<void> {
    const context = getContext(this) as common.Context;
    const layout = await TerminalPreferences.layout(context);
    const byId = new Map<string, TerminalKeyDef>();
    for (const key of TERMINAL_BUILT_IN_KEYS) {
      byId.set(key.id, key);
    }
    const ordered: TerminalKeyDef[] = [];
    for (const id of layout.orderedBuiltInIds) {
      const key = byId.get(id);
      if (key !== undefined) {
        ordered.push(key);
      }
    }
    this.layoutKeys = ordered;
    this.visibleIds = layout.visibleBuiltInIds.slice();
    this.customKeys = await TerminalPreferences.customKeys(context);
  }

  private async persistLayout(): Promise<void> {
    const context = getContext(this) as common.Context;
    const layout = await TerminalPreferences.layout(context);
    layout.orderedBuiltInIds = this.layoutKeys.map((key: TerminalKeyDef): string => key.id);
    layout.visibleBuiltInIds = this.visibleIds.slice();
    await TerminalPreferences.saveLayout(context, layout);
  }

  private toggleBuiltIn(id: string): void {
    const index = this.visibleIds.indexOf(id);
    if (index >= 0) {
      this.visibleIds.splice(index, 1);
    } else {
      this.visibleIds.push(id);
    }
    this.persistLayout();
  }

  private move(index: number, delta: number): void {
    const target = index + delta;
    if (target < 0 || target >= this.layoutKeys.length) {
      return;
    }
    const item = this.layoutKeys[index];
    this.layoutKeys.splice(index, 1);
    this.layoutKeys.splice(target, 0, item);
    this.persistLayout();
  }

  private async addCustomKey(): Promise<void> {
    if (this.newLabel.trim().length === 0) {
      this.toast(AppI18n.text('terminal_key_name_required'));
      return;
    }
    const key = new TerminalCustomKey();
    key.id = `custom-${Date.now()}`;
    key.label = this.newLabel.trim();
    key.bytes = this.newBytes;
    key.enter = this.newEnter;
    key.visible = true;
    this.customKeys.push(key);
    await TerminalPreferences.saveCustomKeys(getContext(this) as common.Context, this.customKeys);
    this.addVisible = false;
    this.newLabel = '';
    this.newBytes = '';
    this.newEnter = false;
  }

  private async removeCustomKey(id: string): Promise<void> {
    this.customKeys = this.customKeys.filter((key: TerminalCustomKey): boolean => key.id !== id);
    await TerminalPreferences.saveCustomKeys(getContext(this) as common.Context, this.customKeys);
  }

  @Builder
  keyRow(key: TerminalKeyDef, index: number) {
    Row({ space: 8 }) {
      Text(key.label)
        .fontSize($r('app.float.text_body_size'))
        .fontColor($r('app.color.text_primary'))
        .layoutWeight(1)
      Button('↑')
        .width(28)
        .height(32)
        .fontSize(14)
        .backgroundColor(Color.Transparent)
        .fontColor($r('app.color.text_secondary'))
        .onClick(() => this.move(index, -1))
      Button('↓')
        .width(28)
        .height(32)
        .fontSize(14)
        .backgroundColor(Color.Transparent)
        .fontColor($r('app.color.text_secondary'))
        .onClick(() => this.move(index, 1))
      Toggle({ type: ToggleType.Switch, isOn: this.visibleIds.indexOf(key.id) >= 0 })
        .onChange((): void => {
          this.toggleBuiltIn(key.id);
        })
    }
    .width('100%')
    .height(52)
    .padding({ left: 16, right: 12 })
  }

  @Builder
  addDialog() {
    Stack() {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor('#66000000')
        .onClick(() => {
          this.addVisible = false;
        })
      Column({ space: 12 }) {
        Text(AppI18n.text('terminal_add_key'))
          .fontSize($r('app.float.text_title_size'))
          .fontWeight(600)
          .fontColor($r('app.color.text_primary'))
        TextInput({ text: this.newLabel, placeholder: AppI18n.text('terminal_key_label') })
          .height(44)
          .onChange((value: string) => {
            this.newLabel = value;
          })
        TextInput({ text: this.newBytes, placeholder: AppI18n.text('terminal_key_bytes') })
          .height(44)
          .onChange((value: string) => {
            this.newBytes = value;
          })
        Row({ space: 8 }) {
          Text(AppI18n.text('terminal_key_enter'))
            .fontSize($r('app.float.text_body_size'))
            .fontColor($r('app.color.text_primary'))
          Toggle({ type: ToggleType.Switch, isOn: this.newEnter })
            .onChange((value: boolean) => {
              this.newEnter = value;
            })
        }
        Row({ space: 8 }) {
          Button(AppI18n.text('terminal_cancel'))
            .layoutWeight(1)
            .height(44)
            .backgroundColor($r('app.color.bg_raised'))
            .fontColor($r('app.color.text_primary'))
            .onClick(() => {
              this.addVisible = false;
            })
          Button(AppI18n.text('terminal_save'))
            .layoutWeight(1)
            .height(44)
            .backgroundColor($r('app.color.surface_bright'))
            .fontColor($r('app.color.bg_base'))
            .onClick(() => {
              this.addCustomKey();
            })
        }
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

  build() {
    NavDestination() {
      Stack() {
        Scroll() {
          Column({ space: 16 }) {
            Column() {
              ForEach(this.layoutKeys, (key: TerminalKeyDef, index: number) => {
                this.keyRow(key, index)
                if (index < this.layoutKeys.length - 1) {
                  Divider().strokeWidth(0.5).color($r('app.color.border_subtle')).margin({ left: 16 })
                }
              }, (key: TerminalKeyDef, index: number) => `${key.id}-${index}-${this.visibleIds.indexOf(key.id)}`)
            }
            .width('100%')
            .backgroundColor($r('app.color.bg_panel'))
            .borderRadius($r('app.float.radius_surface'))

            Column() {
              ForEach(this.customKeys, (key: TerminalCustomKey) => {
                Row({ space: 8 }) {
                  Text(key.label)
                    .fontSize($r('app.float.text_body_size'))
                    .fontColor($r('app.color.text_primary'))
                    .layoutWeight(1)
                  Text(key.enter ? 'Enter' : '')
                    .fontSize($r('app.float.text_body_small_size'))
                    .fontColor($r('app.color.text_muted'))
                  Button(AppI18n.text('terminal_remove'))
                    .height(32)
                    .fontSize(12)
                    .backgroundColor(Color.Transparent)
                    .fontColor($r('app.color.status_red'))
                    .onClick(() => this.removeCustomKey(key.id))
                }
                .width('100%')
                .height(52)
                .padding({ left: 16, right: 12 })
              }, (key: TerminalCustomKey) => key.id)
              Row() {
                Text(AppI18n.text('terminal_add_key'))
                  .fontSize($r('app.float.text_body_size'))
                  .fontColor($r('app.color.accent_blue'))
                  .layoutWeight(1)
                SymbolGlyph($r('sys.symbol.plus'))
                  .fontSize(16)
                  .fontColor([$r('app.color.accent_blue')])
              }
              .width('100%')
              .height(52)
              .padding({ left: 16, right: 16 })
              .onClick(() => {
                this.addVisible = true;
              })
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

        if (this.addVisible) {
          this.addDialog()
        }
      }
      .width('100%')
      .height('100%')
    }
    .title(AppI18n.text('terminal_keys'))
    .backgroundColor($r('app.color.bg_base'))
  }
}

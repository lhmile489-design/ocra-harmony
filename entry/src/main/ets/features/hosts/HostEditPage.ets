/**
 * B1-09 编辑主机 / 移除确认（M1-05）。
 * 名称与地址保存到 orca:hosts；地址规范化后刷新连接客户端；移除先确认。
 */
import { AppI18n } from '../../core/i18n/AppI18n';
import { common } from '@kit.AbilityKit';
import { promptAction } from '@kit.ArkUI';
import {
  HdsNavDestination,
  HdsNavigationMenuContentOptions,
  HdsNavDestinationTitleMode,
  ScrollEffectType,
  hdsMaterial
} from '@kit.UIDesignKit';
import { StoredHostProfile } from '../../core/store/HostProfile';
import { HostConnectionState } from './HostConnectionManager';
import { removeHostWithIntent } from './HostRemoval';
import { getPairingRuntime } from '../pairing/PairingRuntime';
import { pairingIntake } from '../pairing/PairingIntake';
import {
  displayHostEndpoint,
  endpointScheme,
  normalizeHostEndpoint,
  EndpointNormalizeResult
} from './HostEndpoint';

@ComponentV2
export struct HostEditContent {
  @Param hostId: string = '';
  @Param pathStack: NavPathStack = new NavPathStack();
  @Local loading: boolean = true;
  @Local missing: boolean = false;
  @Local name: string = '';
  @Local address: string = '';
  @Local error: string = '';
  @Local saving: boolean = false;
  @Local removeVisible: boolean = false;
  @Local appVersion: string = '';
  @Local connected: boolean = false;
  private host: StoredHostProfile | null = null;

  aboutToAppear(): void {
    this.loadHost();
  }

  private async loadHost(): Promise<void> {
    try {
      const runtime = await getPairingRuntime(getContext(this) as common.Context);
      const hosts: StoredHostProfile[] | null = await runtime.hosts.loadHosts();
      if (hosts === null) {
        this.missing = true;
        this.loading = false;
        return;
      }
      let found: StoredHostProfile | null = null;
      for (let i = 0; i < hosts.length; i++) {
        if (hosts[i].id === this.hostId) {
          found = hosts[i];
          break;
        }
      }
      if (found === null) {
        this.missing = true;
        this.loading = false;
        return;
      }
      this.host = found;
      this.name = found.name;
      this.address = displayHostEndpoint(found.endpoint);
      const snapshot = runtime.connections.getSnapshot(found.id);
      this.connected = snapshot !== null &&
        snapshot.state === HostConnectionState.ONLINE;
      this.appVersion = snapshot !== null && snapshot.appVersion !== undefined
        ? snapshot.appVersion
        : '';
      this.loading = false;
    } catch (error) {
      this.missing = true;
      this.loading = false;
    }
  }

  private previewEndpoint(): string {
    const host: StoredHostProfile | null = this.host;
    if (host === null) {
      return '';
    }
    const scheme: string = endpointScheme(host.endpoint);
    const fallbackPort: string = scheme === 'wss' ? '443' : '6768';
    const normalized: EndpointNormalizeResult =
      normalizeHostEndpoint(this.address, fallbackPort, scheme);
    return normalized.ok ? normalized.endpoint : host.endpoint;
  }

  private menuOptions(): HdsNavigationMenuContentOptions {
    return {
      value: [
        {
          content: {
            icon: $r('sys.symbol.checkmark'),
            action: () => {
              this.save();
            }
          }
        }
      ]
    };
  }

  private async save(): Promise<void> {
    if (this.saving) {
      return;
    }
    const host: StoredHostProfile | null = this.host;
    if (host === null) {
      return;
    }
    const scheme: string = endpointScheme(host.endpoint);
    const fallbackPort: string = scheme === 'wss' ? '443' : '6768';
    const normalized: EndpointNormalizeResult =
      normalizeHostEndpoint(this.address, fallbackPort, scheme);
    if (!normalized.ok) {
      this.error = normalized.error;
      return;
    }
    this.error = '';
    this.saving = true;
    try {
      const runtime = await getPairingRuntime(getContext(this) as common.Context);
      const trimmedName: string = this.name.trim();
      if (trimmedName.length > 0) {
        host.name = trimmedName;
        host.personalName = trimmedName;
      } else if (host.lastKnownMachineName !== undefined) {
        host.name = host.lastKnownMachineName;
      }
      if (normalized.endpoint !== host.endpoint) {
        host.endpoint = normalized.endpoint;
        host.directEndpointOrigin = 'manual';
      }
      await runtime.hosts.saveHost(host);
      runtime.connections.updateHost(host);
      pairingIntake.notifyPaired(host.id);
      this.saving = false;
      this.pathStack.pop();
    } catch (error) {
      this.saving = false;
      this.error = AppI18n.text('m3_036');
    }
  }

  private async removeHost(): Promise<void> {
    const host: StoredHostProfile | null = this.host;
    if (host === null) {
      return;
    }
    try {
      const runtime = await getPairingRuntime(getContext(this) as common.Context);
      runtime.connections.remove(host.id);
      await removeHostWithIntent(runtime.kv, runtime.hosts, host.id, runtime.relay);
      await runtime.notifications.onHostRemoved(host.id);
      pairingIntake.notifyPaired(host.id);
      this.removeVisible = false;
      this.pathStack.clear();
    } catch (error) {
      this.removeVisible = false;
      try {
        promptAction.showToast({ message: AppI18n.text('m3_016'), duration: 2000 });
      } catch (toastError) {
        // Toast 失败不阻断。
      }
    }
  }

  @Builder
  formRow(label: string, value: string, onChange: (value: string) => void) {
    Row() {
      Text(label)
        .width(72)
        .fontSize($r('app.float.text_body_large_size'))
        .fontColor($r('app.color.text_primary'))
      TextInput({ text: value })
        .layoutWeight(1)
        .height(48)
        .padding(0)
        .fontSize($r('app.float.text_body_large_size'))
        .fontColor($r('app.color.text_primary'))
        .backgroundColor(Color.Transparent)
        .onChange((text: string) => {
          onChange(text);
        })
    }
    .width('100%')
    .height(56)
    .padding({ left: 16, right: 16 })
  }

  @Builder
  editForm() {
    Scroll() {
      Column() {
        Column() {
          this.formRow(AppI18n.text('m3_037'), this.name, (value: string) => {
            this.name = value;
            this.error = '';
          })
          Divider().strokeWidth(1).color($r('app.color.border_subtle')).margin({ left: 16, right: 16 })
          this.formRow(AppI18n.text('m3_038'), this.address, (value: string) => {
            this.address = value;
            this.error = '';
          })
        }
        .width('100%')
        .backgroundColor($r('app.color.sheet_group'))
        .borderRadius($r('app.float.radius_surface'))
        .border({ width: 1, color: $r('app.color.border_subtle') })
        .clip(true)

        Text(AppI18n.text('m3d_connect_to', this.previewEndpoint()))
          .width('100%')
          .fontSize($r('app.float.text_body_small_size'))
          .fontColor($r('app.color.text_muted'))
          .margin({ top: 8 })

        if (this.error.length > 0) {
          Text(this.error)
            .width('100%')
            .fontSize($r('app.float.text_body_small_size'))
            .fontColor($r('app.color.status_red'))
            .margin({ top: 8 })
        }

        Column() {
          Row() {
            Text(AppI18n.text('m3_039'))
              .fontSize($r('app.float.text_body_large_size'))
              .fontColor($r('app.color.text_primary'))
            Blank()
            Text(this.appVersion.length > 0 ? this.appVersion : '—')
              .fontSize($r('app.float.text_body_size'))
              .fontColor($r('app.color.text_secondary'))
          }
          .width('100%')
          .height(56)
          .padding({ left: 16, right: 16 })
        }
        .width('100%')
        .margin({ top: 24 })
        .backgroundColor($r('app.color.sheet_group'))
        .borderRadius($r('app.float.radius_surface'))
        .border({ width: 1, color: $r('app.color.border_subtle') })

        Text(this.appVersion.length > 0
          ? AppI18n.text('m3_040')
          : (this.connected ? AppI18n.text('m3_041') : AppI18n.text('m3_042')))
          .width('100%')
          .fontSize($r('app.float.text_body_small_size'))
          .fontColor($r('app.color.text_muted'))
          .margin({ top: 8 })

        Row() {
          Text(AppI18n.text('m3_043'))
            .fontSize($r('app.float.text_body_large_size'))
            .fontWeight(500)
            .fontColor($r('app.color.status_red'))
          Blank()
        }
        .width('100%')
        .height(56)
        .padding({ left: 16, right: 16 })
        .margin({ top: 24 })
        .backgroundColor($r('app.color.sheet_group'))
        .borderRadius($r('app.float.radius_surface'))
        .border({ width: 1, color: $r('app.color.border_subtle') })
        .onClick(() => {
          this.removeVisible = true;
        })

        Blank().height(24)
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 72 })
    }
    .width('100%')
    .height('100%')
    .align(Alignment.Top)
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.None)
    .backgroundColor($r('app.color.grouped_page'))
  }

  @Builder
  missingView() {
    Column({ space: 12 }) {
      Text(AppI18n.text('m3_044'))
        .fontSize($r('app.float.text_title_size'))
        .fontWeight(600)
        .fontColor($r('app.color.text_primary'))
      Text(AppI18n.text('m3_045'))
        .fontSize($r('app.float.text_body_size'))
        .fontColor($r('app.color.text_secondary'))
      Button(AppI18n.text('m3_046'))
        .height(44)
        .padding({ left: 20, right: 20 })
        .fontSize($r('app.float.text_body_size'))
        .fontWeight(600)
        .fontColor($r('app.color.text_primary'))
        .backgroundColor($r('app.color.bg_raised'))
        .borderRadius($r('app.float.radius_control'))
        .onClick(() => {
          this.pathStack.clear();
        })
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .backgroundColor($r('app.color.bg_base'))
  }

  @Builder
  removeDialog() {
    Stack() {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor('#66000000')
        .onClick(() => {
          this.removeVisible = false;
        })

      Column({ space: 12 }) {
        Text(AppI18n.text('m3_023'))
          .fontSize($r('app.float.text_title_size'))
          .fontWeight(600)
          .fontColor($r('app.color.text_primary'))
        Text(AppI18n.text('m3_047'))
          .fontSize($r('app.float.text_body_size'))
          .fontColor($r('app.color.text_secondary'))
        Row({ space: 8 }) {
          Button(AppI18n.text('m3_024'))
            .layoutWeight(1)
            .height(44)
            .fontSize($r('app.float.text_body_size'))
            .fontWeight(600)
            .fontColor($r('app.color.text_primary'))
            .backgroundColor($r('app.color.bg_raised'))
            .borderRadius($r('app.float.radius_control'))
            .onClick(() => {
              this.removeVisible = false;
            })
          Button(AppI18n.text('m3_022'))
            .layoutWeight(1)
            .height(44)
            .fontSize($r('app.float.text_body_size'))
            .fontWeight(600)
            .fontColor($r('app.color.on_status_red'))
            .backgroundColor($r('app.color.status_red'))
            .borderRadius($r('app.float.radius_control'))
            .onClick(() => {
              this.removeHost();
            })
        }
        .margin({ top: 8 })
      }
      .width('84%')
      .padding(20)
      .backgroundColor($r('app.color.sheet_surface'))
      .borderRadius($r('app.float.radius_floating'))
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .height('100%')
  }

  build() {
    Stack() {
      HdsNavDestination() {
        if (this.loading) {
          Column() {
            LoadingProgress().width(32).height(32).color($r('app.color.text_secondary'))
          }
          .width('100%')
          .height('100%')
          .justifyContent(FlexAlign.Center)
          .backgroundColor($r('app.color.bg_base'))
        } else if (this.missing) {
          this.missingView()
        } else {
          this.editForm()
        }
      }
      .titleBar({
        content: {
          title: { mainTitle: AppI18n.text('m3_021') },
          menu: this.menuOptions()
        },
        style: {
          scrollEffectOpts: {
            enableScrollEffect: false,
            scrollEffectType: ScrollEffectType.GRADIENT_BLUR
          },
          systemMaterialEffect: {
            materialType: hdsMaterial.MaterialType.IMMERSIVE,
            materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE
          }
        },
        avoidLayoutSafeArea: false,
        enableComponentSafeArea: false
      })
      .titleMode(HdsNavDestinationTitleMode.MINI)
      .hideTitleBar(false)
      .backgroundColor($r('app.color.grouped_page'))

      if (this.removeVisible) {
        this.removeDialog()
      }
    }
    .width('100%')
    .height('100%')
  }
}

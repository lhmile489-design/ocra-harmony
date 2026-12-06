/**
 * B1-22 协议不兼容拦截页（M1-05）。
 * 手机过旧：左对齐卡片 + 前往更新 / 返回主机列表；
 * 桌面过旧：居中提示 + 返回主机列表。无返回栏，避免绕过。
 */
import { AppI18n } from '../../core/i18n/AppI18n';
import { common } from '@kit.AbilityKit';
import { promptAction } from '@kit.ArkUI';
import { getPairingRuntime } from '../pairing/PairingRuntime';
import { StoredHostProfile } from '../../core/store/HostProfile';

@ComponentV2
export struct ProtocolBlockContent {
  @Param hostId: string = '';
  @Param blockKind: string = 'mobile-too-old';
  @Param pathStack: NavPathStack = new NavPathStack();
  @Local hostName: string = AppI18n.text('m3_014');

  aboutToAppear(): void {
    this.loadHost();
  }

  private async loadHost(): Promise<void> {
    try {
      const runtime = await getPairingRuntime(getContext(this) as common.Context);
      const hosts: StoredHostProfile[] | null = await runtime.hosts.loadHosts();
      if (hosts !== null) {
        for (let i = 0; i < hosts.length; i++) {
          if (hosts[i].id === this.hostId) {
            this.hostName = hosts[i].name;
            break;
          }
        }
      }
    } catch (error) {
      // 保留默认名称。
    }
  }

  private backToList(): void {
    this.pathStack.clear();
  }

  private showUpdate(): void {
    try {
      promptAction.showToast({ message: AppI18n.text('m3_059'), duration: 2000 });
    } catch (error) {
      // Toast 失败不影响页面。
    }
  }

  @Builder
  mobileCard() {
    Column({ space: 12 }) {
      Text(AppI18n.text('m3_060'))
        .fontSize($r('app.float.text_title_size'))
        .fontWeight(600)
        .fontColor($r('app.color.text_primary'))

      Text(AppI18n.text('m3_061'))
        .fontSize($r('app.float.text_body_size'))
        .fontColor($r('app.color.text_secondary'))

      Button(AppI18n.text('m3_062'))
        .width('100%')
        .height(44)
        .fontSize($r('app.float.text_body_size'))
        .fontWeight(600)
        .fontColor($r('app.color.bg_base'))
        .backgroundColor($r('app.color.surface_bright'))
        .borderRadius($r('app.float.radius_control'))
        .margin({ top: 4 })
        .onClick(() => {
          this.showUpdate();
        })

      Button(AppI18n.text('m3_046'))
        .width('100%')
        .height(44)
        .fontSize($r('app.float.text_body_size'))
        .fontWeight(600)
        .fontColor($r('app.color.text_primary'))
        .backgroundColor($r('app.color.bg_raised'))
        .borderRadius($r('app.float.radius_control'))
        .onClick(() => {
          this.backToList();
        })

      Text(AppI18n.text('m3_063'))
        .fontSize($r('app.float.text_body_small_size'))
        .fontColor($r('app.color.text_muted'))
    }
    .width('100%')
    .padding($r('app.float.space_lg'))
    .backgroundColor($r('app.color.bg_panel'))
    .borderRadius($r('app.float.radius_surface'))
    .border({ width: 1, color: $r('app.color.border_subtle') })
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  desktopBlock() {
    Column({ space: 8 }) {
      Image($r('app.media.ic_laptop'))
        .width(24)
        .height(24)
        .objectFit(ImageFit.Contain)
      Text(AppI18n.text('m3d_update_first', this.hostName))
        .fontSize($r('app.float.text_title_size'))
        .fontWeight(600)
        .fontColor($r('app.color.text_primary'))
        .margin({ top: 8 })
      Text(AppI18n.text('m3_064'))
        .fontSize($r('app.float.text_body_size'))
        .fontColor($r('app.color.text_secondary'))
        .textAlign(TextAlign.Center)
        .constraintSize({ maxWidth: 280 })
      Button(AppI18n.text('m3_046'))
        .height(44)
        .padding({ left: 20, right: 20 })
        .fontSize($r('app.float.text_body_size'))
        .fontWeight(600)
        .fontColor($r('app.color.text_primary'))
        .backgroundColor($r('app.color.bg_raised'))
        .borderRadius($r('app.float.radius_control'))
        .margin({ top: 12 })
        .onClick(() => {
          this.backToList();
        })
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
  }

  build() {
    NavDestination() {
      Column() {
        if (this.blockKind === 'desktop-too-old') {
          this.desktopBlock()
        } else {
          Column() {
            this.mobileCard()
          }
          .width('100%')
          .height('100%')
          .justifyContent(FlexAlign.Center)
          .padding({ left: 16, right: 16 })
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.bg_base'))
    }
    .hideTitleBar(true)
    .onBackPressed(() => true)
    .backgroundColor($r('app.color.bg_base'))
  }
}

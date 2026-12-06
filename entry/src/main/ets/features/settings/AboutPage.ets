/**
 * M3-05 关于（B1-20）：版本、外部链接、打开失败。
 */
import { bundleManager, common } from '@kit.AbilityKit';
import { promptAction } from '@kit.ArkUI';
import { AppI18n } from '../../core/i18n/AppI18n';

@ComponentV2
export struct AboutContent {
  @Param pathStack: NavPathStack = new NavPathStack();
  @Local version: string = 'v?.?.?';
  @Local error: boolean = false;

  aboutToAppear(): void {
    this.loadVersion();
  }

  private async loadVersion(): Promise<void> {
    try {
      const info: bundleManager.BundleInfo = await bundleManager.getBundleInfoForSelf(
        bundleManager.BundleFlag.GET_BUNDLE_INFO_DEFAULT
      );
      this.version = `v${info.versionName} (${info.versionCode})`;
    } catch (error) {
      this.version = 'v?.?.?';
    }
  }

  private openLink(url: string): void {
    this.error = false;
    const context = getContext(this) as common.UIAbilityContext;
    context.openLink(url).catch((): void => {
      this.error = true;
      try {
        promptAction.showToast({ message: AppI18n.text('settings_link_failed'), duration: 1500 });
      } catch (error) {
        // Toast 失败不阻断关于页。
      }
    });
  }

  @Builder
  linkRow(icon: Resource, title: string, url: string) {
    Row({ space: 12 }) {
      Image(icon)
        .width(20)
        .height(20)
        .objectFit(ImageFit.Contain)
      Text(title)
        .fontSize($r('app.float.text_body_size'))
        .fontColor($r('app.color.text_primary'))
        .layoutWeight(1)
      SymbolGlyph($r('sys.symbol.arrow_up_right'))
        .fontSize(16)
        .fontColor([$r('app.color.text_muted')])
    }
    .width('100%')
    .height(52)
    .padding({ left: 16, right: 16 })
    .onClick(() => this.openLink(url))
  }

  build() {
    NavDestination() {
      Scroll() {
        Column({ space: 16 }) {
          Column({ space: 8 }) {
            Image($r('app.media.orca_logo'))
              .width(64)
              .height(64)
              .objectFit(ImageFit.Contain)
            Text('Orca')
              .fontSize(24)
              .fontWeight(700)
              .fontColor($r('app.color.text_primary'))
            Text(AppI18n.text('about_tagline'))
              .fontSize($r('app.float.text_body_small_size'))
              .fontColor($r('app.color.text_muted'))
              .textAlign(TextAlign.Center)
          }
          .width('100%')
          .padding({ top: 24, bottom: 12 })
          .alignItems(HorizontalAlign.Center)

          Column() {
            this.linkRow($r('app.media.ic_wifi'), 'orca.dev', 'https://orca.dev')
            Divider().strokeWidth(0.5).color($r('app.color.border_subtle')).margin({ left: 16 })
            this.linkRow($r('app.media.ic_alert_circle'), 'stablyai/orca', 'https://github.com/stablyai/orca')
            Divider().strokeWidth(0.5).color($r('app.color.border_subtle')).margin({ left: 16 })
            this.linkRow($r('app.media.ic_message'), '@orca_build', 'https://x.com/orca_build')
          }
          .width('100%')
          .backgroundColor($r('app.color.bg_panel'))
          .borderRadius($r('app.float.radius_surface'))

          Text(this.version)
            .fontSize($r('app.float.text_body_small_size'))
            .fontColor($r('app.color.text_muted'))
            .width('100%')
            .textAlign(TextAlign.Center)
          if (this.error) {
            Text(AppI18n.text('settings_link_failed'))
              .fontSize($r('app.float.text_body_small_size'))
              .fontColor($r('app.color.status_red'))
              .width('100%')
              .textAlign(TextAlign.Center)
          }
        }
        .width('100%')
        .padding({ left: 16, right: 16, bottom: 32 })
      }
      .width('100%')
      .height('100%')
      .scrollBar(BarState.Off)
      .backgroundColor($r('app.color.bg_base'))
    }
    .title(AppI18n.text('settings_about'))
    .backgroundColor($r('app.color.bg_base'))
  }
}

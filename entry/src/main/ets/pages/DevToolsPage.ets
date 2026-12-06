import { common } from '@kit.AbilityKit';
import { AppI18n } from '../core/i18n/AppI18n';


/**
 * 开发自检入口（M0 工程脚手架；非设计稿页面）。
 * B1-06 的齿轮在 M3 接设置页之前临时进入此页，保留 M0 设备自检的可达性。
 */
@ComponentV2
export struct DevToolsContent {
  @Param pathStack: NavPathStack = new NavPathStack();
  @Local currentLanguage: string = 'system';

  aboutToAppear(): void {
    this.currentLanguage = AppI18n.resolvedLanguage();
  }

  private setLanguage(language: 'system' | 'zh_CN' | 'en_US'): void {
    AppI18n.setLanguage(getContext(this) as common.Context, language).then((): void => {
      this.currentLanguage = AppI18n.resolvedLanguage();
    }).catch((): void => {});
  }

  build() {
    NavDestination() {
      Column({ space: 12 }) {
        Text(AppI18n.text('devtools_title'))
          .fontSize($r('app.float.text_body_size'))
          .fontColor($r('app.color.text_secondary'))
          .width('100%')

        Button(AppI18n.text('devtools_crypto'))
          .width('100%')
          .height($r('app.float.touch_min'))
          .backgroundColor($r('app.color.surface_bright'))
          .fontColor($r('app.color.bg_base'))
          .borderRadius($r('app.float.radius_control'))
          .onClick(() => {
            this.pathStack.pushPath({ name: 'CryptoProbe' });
          })

        Button(AppI18n.text('devtools_storage'))
          .width('100%')
          .height($r('app.float.touch_min'))
          .backgroundColor($r('app.color.surface_bright'))
          .fontColor($r('app.color.bg_base'))
          .borderRadius($r('app.float.radius_control'))
          .onClick(() => {
            this.pathStack.pushPath({ name: 'StorageProbe' });
          })

        Button(AppI18n.text('devtools_transport'))
          .width('100%')
          .height($r('app.float.touch_min'))
          .backgroundColor($r('app.color.surface_bright'))
          .fontColor($r('app.color.bg_base'))
          .borderRadius($r('app.float.radius_control'))
          .onClick(() => {
            this.pathStack.pushPath({ name: 'TransportProbe' });
          })

        Button(AppI18n.text('devtools_probe'))
          .width('100%')
          .height($r('app.float.touch_min'))
          .backgroundColor($r('app.color.surface_bright'))
          .fontColor($r('app.color.bg_base'))
          .borderRadius($r('app.float.radius_control'))
          .onClick(() => {
            this.pathStack.pushPath({ name: 'ProbePage' });
          })

        Button(AppI18n.text('devtools_terminal'))
          .width('100%')
          .height($r('app.float.touch_min'))
          .backgroundColor($r('app.color.surface_bright'))
          .fontColor($r('app.color.bg_base'))
          .borderRadius($r('app.float.radius_control'))
          .onClick(() => {
            this.pathStack.pushPath({ name: 'TerminalProbe' });
          })

        Button('Relay 自检')
          .width('100%')
          .height($r('app.float.touch_min'))
          .backgroundColor($r('app.color.surface_bright'))
          .fontColor($r('app.color.bg_base'))
          .borderRadius($r('app.float.radius_control'))
          .onClick(() => {
            this.pathStack.pushPath({ name: 'RelayProbe' });
          })

        Text(`${AppI18n.text('devtools_language')} · ${this.currentLanguage}`)
          .fontSize($r('app.float.text_body_small_size'))
          .fontColor($r('app.color.text_secondary'))
          .width('100%')

        Row({ space: 8 }) {
          Button(AppI18n.text('devtools_language_system'))
            .layoutWeight(1)
            .height(36)
            .fontSize(12)
            .backgroundColor($r('app.color.bg_raised'))
            .fontColor($r('app.color.text_primary'))
            .onClick(() => {
              this.setLanguage('system');
            })
          Button(AppI18n.text('devtools_language_zh'))
            .layoutWeight(1)
            .height(36)
            .fontSize(12)
            .backgroundColor($r('app.color.bg_raised'))
            .fontColor($r('app.color.text_primary'))
            .onClick(() => {
              this.setLanguage('zh_CN');
            })
          Button(AppI18n.text('devtools_language_en'))
            .layoutWeight(1)
            .height(36)
            .fontSize(12)
            .backgroundColor($r('app.color.bg_raised'))
            .fontColor($r('app.color.text_primary'))
            .onClick(() => {
              this.setLanguage('en_US');
            })
        }
        .width('100%')
      }
      .width('100%')
      .height('100%')
      .padding($r('app.float.space_lg'))
      .backgroundColor($r('app.color.bg_base'))
    }
    .title(AppI18n.text('devtools_page_title'))
  }
}

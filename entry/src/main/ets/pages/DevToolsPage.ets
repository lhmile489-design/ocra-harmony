import { common } from '@kit.AbilityKit';
import { AppI18n } from '../core/i18n/AppI18n';
import { getPairingRuntime } from '../features/pairing/PairingRuntime';
import { StoredHostProfile } from '../core/store/HostProfile';
import { HostEditParam, ProtocolBlockParam } from '../features/hosts/HostRoutes';
import { SessionParam } from '../features/terminal/SessionPage';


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

  private async openHostEdit(): Promise<void> {
    try {
      const runtime = await getPairingRuntime(getContext(this) as common.Context);
      const hosts: StoredHostProfile[] | null = await runtime.hosts.loadHosts();
      if (hosts !== null && hosts.length > 0) {
        this.pathStack.pushPath({ name: 'HostEdit', param: new HostEditParam(hosts[0].id) });
      }
    } catch (error) {
      // DevTools 专用。
    }
  }

  private async openSessionTextSize(): Promise<void> {
    try {
      const runtime = await getPairingRuntime(getContext(this) as common.Context);
      const hosts: StoredHostProfile[] | null = await runtime.hosts.loadHosts();
      if (hosts !== null && hosts.length > 0) {
        this.pathStack.pushPath({
          name: 'Session',
          param: new SessionParam(hosts[0].id, 'manta-1', 'manta-1', true)
        });
      }
    } catch (error) {
      // DevTools 专用。
    }
  }

  private pushProtocol(blockKind: string): void {
    this.pathStack.pushPath({
      name: 'ProtocolBlock',
      param: new ProtocolBlockParam('debug-host', blockKind)
    });
  }

  private pushOnboarding(): void {
    this.pathStack.pushPath({ name: 'Onboarding' });
  }

  build() {
    NavDestination() {
      Column({ space: 12 }) {
        Text(AppI18n.text('devtools_title'))
          .fontSize($r('app.float.text_body_size'))
          .fontColor($r('app.color.text_secondary'))
          .width('100%')

        Button('Debug: Host edit')
          .width('100%')
          .height($r('app.float.touch_min'))
          .backgroundColor($r('app.color.bg_raised'))
          .fontColor($r('app.color.text_primary'))
          .borderRadius($r('app.float.radius_control'))
          .onClick(() => {
            this.openHostEdit();
          })

        Button('Debug: Session text size')
          .width('100%')
          .height($r('app.float.touch_min'))
          .backgroundColor($r('app.color.bg_raised'))
          .fontColor($r('app.color.text_primary'))
          .borderRadius($r('app.float.radius_control'))
          .onClick(() => {
            this.openSessionTextSize();
          })

        Button('Debug: Protocol mobile too old')
          .width('100%')
          .height($r('app.float.touch_min'))
          .backgroundColor($r('app.color.bg_raised'))
          .fontColor($r('app.color.text_primary'))
          .borderRadius($r('app.float.radius_control'))
          .onClick(() => {
            this.pushProtocol('mobile-too-old');
          })

        Button('Debug: Protocol desktop too old')
          .width('100%')
          .height($r('app.float.touch_min'))
          .backgroundColor($r('app.color.bg_raised'))
          .fontColor($r('app.color.text_primary'))
          .borderRadius($r('app.float.radius_control'))
          .onClick(() => {
            this.pushProtocol('desktop-too-old');
          })

        Button('Debug: Onboarding')
          .width('100%')
          .height($r('app.float.touch_min'))
          .backgroundColor($r('app.color.bg_raised'))
          .fontColor($r('app.color.text_primary'))
          .borderRadius($r('app.float.radius_control'))
          .onClick(() => {
            this.pushOnboarding();
          })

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

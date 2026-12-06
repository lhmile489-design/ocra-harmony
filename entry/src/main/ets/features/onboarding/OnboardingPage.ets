/**
 * B1-02 首次引导（M1-03）。
 * 步骤 1 会话打开方式写入 orca:defaultSessionView；步骤 2 请求系统通知授权并写入
 * orca:pushNotificationsEnabled（M5-02）。
 * 设计依据：docs/design/B1-02-onboarding-*-spec.png。
 */
import { AppI18n } from '../../core/i18n/AppI18n';
import { common } from '@kit.AbilityKit';
import { getPairingRuntime } from '../pairing/PairingRuntime';
import { MobileSessionView, SessionViewPreference } from './SessionViewPreference';
import { NotificationConsent, NotificationPreferences } from '../../core/notifications/NotificationPreferences';
import { requestNotificationPermission } from '../../core/notifications/LocalNotifications';

const BUSY_CHAT: string = 'chat';
const BUSY_TERMINAL: string = 'terminal';
const BUSY_ENABLE: string = 'enable';
const BUSY_SKIP: string = 'skip';

@ComponentV2
export struct OnboardingContent {
  @Param pathStack: NavPathStack = new NavPathStack();
  @Local step: number = 0;
  @Local busyChoice: string = '';
  @Local error: string = '';

  private busy(): boolean {
    return this.busyChoice.length > 0;
  }

  private async chooseSession(view: MobileSessionView): Promise<void> {
    if (this.busy()) {
      return;
    }
    this.busyChoice = view === MobileSessionView.CHAT ? BUSY_CHAT : BUSY_TERMINAL;
    this.error = '';
    try {
      const runtime = await getPairingRuntime(getContext(this) as common.Context);
      const preference = new SessionViewPreference(runtime.kv);
      await preference.save(view);
      this.busyChoice = '';
      this.step = 1;
    } catch (error) {
      this.busyChoice = '';
      this.error = AppI18n.text('m3_036');
    }
  }

  private async chooseNotification(choice: string): Promise<void> {
    if (this.busy()) {
      return;
    }
    this.busyChoice = choice;
    this.error = '';
    try {
      const context = getContext(this) as common.UIAbilityContext;
      const runtime = await getPairingRuntime(context);
      const prefs = new NotificationPreferences(runtime.kv);
      if (choice === BUSY_ENABLE) {
        const granted: boolean = await requestNotificationPermission(context);
        await prefs.saveConsent(
          granted ? NotificationConsent.ENABLED : NotificationConsent.DISABLED);
      } else {
        await prefs.saveConsent(NotificationConsent.DISABLED);
      }
      runtime.notifications.refreshPreferences().catch((): void => {});
      this.busyChoice = '';
      this.finish();
    } catch (error) {
      this.busyChoice = '';
      this.error = AppI18n.text('notif_save_failed');
    }
  }

  private finish(): void {
    this.pathStack.clear();
  }

  @Builder
  progressDots() {
    Row({ space: 6 }) {
      ForEach([0, 1], (index: number) => {
        Row()
          .width(index === this.step ? 18 : 6)
          .height(6)
          .borderRadius($r('app.float.radius_pill'))
          .backgroundColor(index === this.step
            ? $r('app.color.text_primary')
            : $r('app.color.border_subtle'))
      }, (index: number) => `${index}`)
    }
  }

  @Builder
  topBar() {
    Row() {
      Image($r('app.media.orca_logo'))
        .height(22)
        .width(34.6)
        .objectFit(ImageFit.Contain)
      Text('Orca')
        .fontSize($r('app.float.text_display_size'))
        .fontWeight(600)
        .fontColor($r('app.color.text_primary'))
        .margin({ left: 8 })
      Blank()
      this.progressDots()
    }
    .width('100%')
    .height(32)
  }

  @Builder
  sessionStep() {
    Column() {
      Stack({ alignContent: Alignment.Center }) {
        Image($r('app.media.ic_message'))
          .width(28)
          .height(28)
          .objectFit(ImageFit.Contain)
      }
      .width(64)
      .height(64)
      .backgroundColor($r('app.color.bg_raised'))
      .borderRadius($r('app.float.radius_tile'))

      Text(AppI18n.text('m3_065'))
        .fontSize($r('app.float.text_display_size'))
        .fontWeight(700)
        .fontColor($r('app.color.text_primary'))
        .textAlign(TextAlign.Center)
        .margin({ top: 24 })

      Text(AppI18n.text('m3_066'))
        .fontSize($r('app.float.text_body_size'))
        .fontColor($r('app.color.text_secondary'))
        .textAlign(TextAlign.Center)
        .margin({ top: 10 })
    }
    .width('100%')
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  notificationCard(title: string, line: string) {
    Row({ space: 12 }) {
      Stack({ alignContent: Alignment.Center }) {
        Image($r('app.media.orca_logo'))
          .height(14)
          .width(22)
          .objectFit(ImageFit.Contain)
      }
      .width(40)
      .height(40)
      .backgroundColor($r('app.color.bg_raised'))
      .borderRadius($r('app.float.radius_tile'))

      Column({ space: 2 }) {
        Row() {
          Text('Orca')
            .fontSize($r('app.float.text_meta_size'))
            .fontWeight(600)
            .fontColor($r('app.color.text_secondary'))
          Blank()
          Text(AppI18n.text('m3_067'))
            .fontSize($r('app.float.text_meta_size'))
            .fontColor($r('app.color.text_muted'))
        }
        .width('100%')
        Text(title)
          .fontSize($r('app.float.text_body_large_size'))
          .fontWeight(600)
          .fontColor($r('app.color.text_primary'))
        Text(line)
          .fontSize($r('app.float.text_body_small_size'))
          .fontColor($r('app.color.text_secondary'))
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .height(76)
    .padding({ left: 12, right: 12 })
    .backgroundColor($r('app.color.bg_panel'))
    .borderRadius($r('app.float.radius_surface'))
    .border({ width: 1, color: $r('app.color.border_subtle') })
  }

  @Builder
  notificationStep() {
    Column() {
      Column({ space: 8 }) {
        this.notificationCard(AppI18n.text('m3_068'), AppI18n.text('m3_069'))
        this.notificationCard(AppI18n.text('m3_070'), AppI18n.text('m3_071'))
      }
      .width('100%')

      Text(AppI18n.text('m3_072'))
        .fontSize($r('app.float.text_display_size'))
        .fontWeight(700)
        .fontColor($r('app.color.text_primary'))
        .textAlign(TextAlign.Center)
        .margin({ top: 28 })

      Text(AppI18n.text('m3_073'))
        .fontSize($r('app.float.text_body_size'))
        .fontColor($r('app.color.text_secondary'))
        .textAlign(TextAlign.Center)
        .constraintSize({ maxWidth: 320 })
        .margin({ top: 10 })
    }
    .width('100%')
  }

  @Builder
  primaryButton(label: string, choice: string, onTap: () => void) {
    Button() {
      Row({ space: 8 }) {
        if (this.busyChoice === choice) {
          LoadingProgress()
            .width(18)
            .height(18)
            .color($r('app.color.bg_base'))
        }
        Text(label)
          .fontSize($r('app.float.text_body_large_size'))
          .fontWeight(600)
          .fontColor($r('app.color.bg_base'))
      }
    }
    .width('100%')
    .height(48)
    .backgroundColor($r('app.color.surface_bright'))
    .borderRadius($r('app.float.radius_control'))
    .opacity(this.busy() && this.busyChoice !== choice ? 0.4 : 1)
    .onClick(onTap)
  }

  @Builder
  secondaryButton(label: string, choice: string, onTap: () => void) {
    Button() {
      Text(label)
        .fontSize($r('app.float.text_body_large_size'))
        .fontWeight(500)
        .fontColor($r('app.color.text_secondary'))
    }
    .width('100%')
    .height(44)
    .backgroundColor(Color.Transparent)
    .opacity(this.busy() && this.busyChoice !== choice ? 0.4 : 1)
    .onClick(onTap)
  }

  build() {
    NavDestination() {
      Column() {
        this.topBar()

        Column() {
          if (this.step === 0) {
            this.sessionStep()
          } else {
            this.notificationStep()
          }
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(this.step === 0 ? FlexAlign.Center : FlexAlign.Start)
        .alignItems(HorizontalAlign.Center)
        .padding({ top: this.step === 0 ? 0 : 48 })

        if (this.error.length > 0) {
          Text(this.error)
            .width('100%')
            .fontSize($r('app.float.text_body_small_size'))
            .fontColor($r('app.color.status_red'))
            .textAlign(TextAlign.Center)
            .margin({ bottom: 12 })
        }

        if (this.step === 0) {
          this.primaryButton(AppI18n.text('m3_074'), BUSY_CHAT, () => {
            this.chooseSession(MobileSessionView.CHAT);
          })
          this.secondaryButton(AppI18n.text('m3_075'), BUSY_TERMINAL, () => {
            this.chooseSession(MobileSessionView.TERMINAL);
          })
        } else {
          this.primaryButton(AppI18n.text('m3_076'), BUSY_ENABLE, () => {
            this.chooseNotification(BUSY_ENABLE);
          })
          this.secondaryButton(AppI18n.text('m3_077'), BUSY_SKIP, () => {
            this.chooseNotification(BUSY_SKIP);
          })
        }
      }
      .width('100%')
      .height('100%')
      .padding({ left: 24, right: 24, top: 24, bottom: 80 })
      .backgroundColor($r('app.color.bg_base'))
    }
    .hideTitleBar(true)
    .onBackPressed(() => true)
    .backgroundColor($r('app.color.bg_base'))
  }
}

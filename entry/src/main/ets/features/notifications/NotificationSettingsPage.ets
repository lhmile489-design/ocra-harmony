/**
 * B1-14 通知开启引导 / 通知设置（M5-02）。
 * 状态：normal / optin / loading / empty / submitting / error；R-05 降级为本地通知。
 */
import { common } from '@kit.AbilityKit';
import { promptAction } from '@kit.ArkUI';
import { AppI18n } from '../../core/i18n/AppI18n';
import {
  NotificationDeliveryPreferences
} from '../../core/notifications/NotificationPolicy';
import {
  NotificationConsent,
  NotificationPreferences
} from '../../core/notifications/NotificationPreferences';
import {
  isNotificationEnabled,
  openNotificationSettings,
  requestNotificationPermission
} from '../../core/notifications/LocalNotifications';
import { getPairingRuntime, PairingRuntime } from '../pairing/PairingRuntime';

@ComponentV2
export struct NotificationSettingsContent {
  @Param pathStack: NavPathStack = new NavPathStack();
  @Local loading: boolean = true;
  @Local consent: string = NotificationConsent.UNSET;
  @Local permissionGranted: boolean = false;
  @Local systemDisabled: boolean = false;
  @Local saving: boolean = false;
  @Local testing: boolean = false;
  @Local error: string = '';
  @Local onlyWhenDesktopAway: boolean = true;
  @Local onlyWhenAgentNeedsInput: boolean = false;
  @Local sound: boolean = true;
  @Local suppressWhileViewing: boolean = true;
  @Local supportsDesktopAway: boolean = false;
  private runtime: PairingRuntime | null = null;

  aboutToAppear(): void {
    this.load();
  }

  private async load(): Promise<void> {
    this.loading = true;
    this.error = '';
    try {
      const context = getContext(this) as common.UIAbilityContext;
      const runtime = await getPairingRuntime(context);
      this.runtime = runtime;
      const prefs = new NotificationPreferences(runtime.kv);
      this.consent = await prefs.loadConsent();
      const delivery: NotificationDeliveryPreferences = await prefs.loadDelivery();
      this.onlyWhenDesktopAway = delivery.onlyWhenDesktopAway;
      this.onlyWhenAgentNeedsInput = delivery.onlyWhenAgentNeedsInput;
      this.sound = delivery.sound;
      this.suppressWhileViewing = delivery.suppressWhileViewing;
      this.permissionGranted = await isNotificationEnabled();
      this.systemDisabled = !this.permissionGranted;
      this.supportsDesktopAway = runtime.notifications.supportsDesktopAway();
    } catch (error) {
      this.error = AppI18n.text('notif_load_failed');
    }
    this.loading = false;
  }

  private toast(message: string): void {
    try {
      promptAction.showToast({ message: message, duration: 1500 });
    } catch (error) {
      // Toast 失败不阻断设置。
    }
  }

  private async enable(): Promise<void> {
    if (this.saving) {
      return;
    }
    this.saving = true;
    this.error = '';
    try {
      const context = getContext(this) as common.UIAbilityContext;
      const runtime = await getPairingRuntime(context);
      const prefs = new NotificationPreferences(runtime.kv);
      const granted: boolean = await requestNotificationPermission(context);
      await prefs.saveConsent(
        granted ? NotificationConsent.ENABLED : NotificationConsent.DISABLED);
      this.consent = granted ? NotificationConsent.ENABLED : NotificationConsent.DISABLED;
      this.permissionGranted = granted;
      this.systemDisabled = !granted;
      await runtime.notifications.refreshPreferences();
      this.supportsDesktopAway = runtime.notifications.supportsDesktopAway();
      if (!granted) {
        this.error = AppI18n.text('notif_permission_denied');
      }
    } catch (error) {
      this.error = AppI18n.text('notif_save_failed');
    }
    this.saving = false;
  }

  private async disable(): Promise<void> {
    if (this.saving) {
      return;
    }
    this.saving = true;
    this.error = '';
    try {
      const runtime = await getPairingRuntime(getContext(this) as common.Context);
      const prefs = new NotificationPreferences(runtime.kv);
      await prefs.saveConsent(NotificationConsent.DISABLED);
      this.consent = NotificationConsent.DISABLED;
      await runtime.notifications.refreshPreferences();
    } catch (error) {
      this.error = AppI18n.text('notif_save_failed');
    }
    this.saving = false;
  }

  private async saveDelivery(): Promise<void> {
    if (this.saving) {
      return;
    }
    this.saving = true;
    this.error = '';
    try {
      const runtime = await getPairingRuntime(getContext(this) as common.Context);
      const prefs = new NotificationPreferences(runtime.kv);
      const delivery = new NotificationDeliveryPreferences();
      delivery.onlyWhenDesktopAway = this.onlyWhenDesktopAway;
      delivery.onlyWhenAgentNeedsInput = this.onlyWhenAgentNeedsInput;
      delivery.sound = this.sound;
      delivery.suppressWhileViewing = this.suppressWhileViewing;
      await prefs.saveDelivery(delivery);
      await runtime.notifications.refreshPreferences();
    } catch (error) {
      this.error = AppI18n.text('notif_save_failed');
      await this.load();
    }
    this.saving = false;
  }

  private async sendTest(): Promise<void> {
    if (this.testing) {
      return;
    }
    this.testing = true;
    this.error = '';
    try {
      const runtime = await getPairingRuntime(getContext(this) as common.Context);
      await runtime.notifications.publishTestNotification();
      this.toast(AppI18n.text('notif_test_title'));
    } catch (error) {
      this.error = AppI18n.text('notif_test_failed');
    }
    this.testing = false;
  }

  private async openSettings(): Promise<void> {
    try {
      const context = getContext(this) as common.UIAbilityContext;
      await openNotificationSettings(context);
    } catch (error) {
      this.error = AppI18n.text('notif_open_settings_failed');
    }
  }

  private masterEnabled(): boolean {
    return this.consent === NotificationConsent.ENABLED && this.permissionGranted;
  }

  @Builder
  settingRow(label: string, hint: string, value: boolean, enabled: boolean, onChange: (value: boolean) => void) {
    Row({ space: 12 }) {
      Column({ space: 2 }) {
        Text(label)
          .fontSize($r('app.float.text_body_size'))
          .fontColor(enabled ? $r('app.color.text_primary') : $r('app.color.text_muted'))
          .width('100%')
        if (hint.length > 0) {
          Text(hint)
            .fontSize($r('app.float.text_body_small_size'))
            .fontColor($r('app.color.text_muted'))
            .width('100%')
        }
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
      Toggle({ type: ToggleType.Switch, isOn: value })
        .enabled(enabled && !this.saving)
        .onChange((isOn: boolean) => onChange(isOn))
    }
    .width('100%')
    .constraintSize({ minHeight: 48 })
    .padding({ left: 16, right: 16, top: 8, bottom: 8 })
  }

  @Builder
  sectionCard() {
    Column() {
      this.settingRow(
        AppI18n.text('notif_master'), this.systemDisabled
          ? AppI18n.text('notif_system_disabled')
          : (this.masterEnabled()
            ? AppI18n.text('notif_enabled_hint')
            : AppI18n.text('notif_disabled_hint')),
        this.masterEnabled(), !this.systemDisabled && !this.saving,
        (value: boolean) => {
          if (value) {
            this.enable();
          } else {
            this.disable();
          }
        })
      if (this.systemDisabled) {
        Row() {
          Text(AppI18n.text('notif_system_disabled'))
            .fontSize($r('app.float.text_body_small_size'))
            .fontColor($r('app.color.status_red'))
            .layoutWeight(1)
          Button(AppI18n.text('notif_open_settings'))
            .fontSize($r('app.float.text_body_small_size'))
            .height(36)
            .backgroundColor($r('app.color.bg_raised'))
            .fontColor($r('app.color.text_primary'))
            .borderRadius($r('app.float.radius_control'))
            .onClick(() => {
              this.openSettings();
            })
        }
        .width('100%')
        .padding({ left: 16, right: 16, bottom: 12 })
      }
      if (this.masterEnabled()) {
        Divider().strokeWidth(0.5).color($r('app.color.border_subtle')).margin({ left: 16, right: 16 })
        this.settingRow(
          AppI18n.text('notif_away'), this.supportsDesktopAway
            ? AppI18n.text('notif_away_hint')
            : AppI18n.text('notif_away_unsupported'),
          this.onlyWhenDesktopAway, this.supportsDesktopAway && !this.saving,
          (value: boolean) => {
            this.onlyWhenDesktopAway = value;
            this.saveDelivery();
          })
        this.settingRow(
          AppI18n.text('notif_needs_input'), AppI18n.text('notif_needs_input_hint'),
          this.onlyWhenAgentNeedsInput, !this.saving,
          (value: boolean) => {
            this.onlyWhenAgentNeedsInput = value;
            this.saveDelivery();
          })
        this.settingRow(
          AppI18n.text('notif_sound'), '', this.sound, !this.saving,
          (value: boolean) => {
            this.sound = value;
            this.saveDelivery();
          })
        this.settingRow(
          AppI18n.text('notif_suppress_viewing'), '', this.suppressWhileViewing, !this.saving,
          (value: boolean) => {
            this.suppressWhileViewing = value;
            this.saveDelivery();
          })
        Divider().strokeWidth(0.5).color($r('app.color.border_subtle')).margin({ left: 16, right: 16 })
        Row() {
          Button(this.testing ? AppI18n.text('notif_testing') : AppI18n.text('notif_test'))
            .width('100%')
            .height(44)
            .enabled(!this.testing && !this.saving)
            .backgroundColor($r('app.color.bg_raised'))
            .fontColor($r('app.color.text_primary'))
            .borderRadius($r('app.float.radius_control'))
            .onClick(() => {
              this.sendTest();
            })
        }
        .width('100%')
        .padding(16)
      }
    }
    .width('100%')
    .backgroundColor($r('app.color.bg_panel'))
    .borderRadius($r('app.float.radius_surface'))
  }

  @Builder
  optInCard() {
    Column({ space: 12 }) {
      Text(AppI18n.text('notif_enable'))
        .fontSize($r('app.float.text_body_large_size'))
        .fontWeight(600)
        .fontColor($r('app.color.text_primary'))
        .width('100%')
      Text(AppI18n.text('notif_enable_description'))
        .fontSize($r('app.float.text_body_size'))
        .fontColor($r('app.color.text_secondary'))
        .width('100%')
      Button(this.saving ? AppI18n.text('notif_saving') : AppI18n.text('notif_enable'))
        .width('100%')
        .height(48)
        .enabled(!this.saving)
        .backgroundColor($r('app.color.surface_bright'))
        .fontColor($r('app.color.bg_base'))
        .borderRadius($r('app.float.radius_control'))
        .onClick(() => {
          this.enable();
        })
      Button(AppI18n.text('notif_not_now'))
        .width('100%')
        .height(44)
        .enabled(!this.saving)
        .backgroundColor(Color.Transparent)
        .fontColor($r('app.color.text_secondary'))
        .onClick(() => {
          this.disable();
        })
    }
    .width('100%')
    .padding(16)
    .backgroundColor($r('app.color.bg_panel'))
    .borderRadius($r('app.float.radius_surface'))
  }

  build() {
    NavDestination() {
      Scroll() {
        Column({ space: 12 }) {
          if (this.error.length > 0) {
            Text(this.error)
              .width('100%')
              .fontSize($r('app.float.text_body_small_size'))
              .fontColor($r('app.color.status_red'))
          }
          if (this.loading) {
            Column() {
              LoadingProgress().width(28).height(28).color($r('app.color.text_secondary'))
            }
            .width('100%')
            .height(160)
            .justifyContent(FlexAlign.Center)
          } else if (this.consent === NotificationConsent.UNSET) {
            this.optInCard()
          } else {
            this.sectionCard()
          }
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 16, bottom: 32 })
      }
      .width('100%')
      .height('100%')
      .scrollBar(BarState.Off)
      .backgroundColor($r('app.color.bg_base'))
    }
    .title(AppI18n.text('notif_settings_title'))
    .backgroundColor($r('app.color.bg_base'))
    .onShown(() => {
      this.load();
    })
  }
}

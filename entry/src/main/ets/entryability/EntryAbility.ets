import { AbilityConstant, Configuration, ConfigurationConstant, UIAbility, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';
import { pairingIntake } from '../features/pairing/PairingIntake';
import { AppI18n } from '../core/i18n/AppI18n';
import { AppAppearance } from '../core/settings/AppAppearance';
import { ConnectionLogStore } from '../core/diagnostics/ConnectionLogStore';
import { getPairingRuntime } from '../features/pairing/PairingRuntime';
import { NotificationRouter } from '../core/notifications/NotificationRouter';
import { NotificationRoute, parseNotificationRoute } from '../core/notifications/NotificationPolicy';

const DOMAIN = 0x0000;

export default class EntryAbility extends UIAbility {
  private mainWindow: window.Window | null = null;

  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onCreate');
    this.capturePairingLink(want);
    this.captureNotificationRoute(want);
  }

  onNewWant(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    this.capturePairingLink(want);
    this.captureNotificationRoute(want);
  }

  private captureNotificationRoute(want: Want): void {
    const parameters: Record<string, Object> | undefined =
      want.parameters as Record<string, Object> | undefined;
    if (parameters === undefined || parameters === null) {
      return;
    }
    const route: NotificationRoute | null = parseNotificationRoute(parameters);
    if (route !== null) {
      NotificationRouter.deliver(route);
    }
  }

  private capturePairingLink(want: Want): void {
    const uri: string | undefined = want.uri;
    if (uri === undefined || uri.length === 0) {
      return;
    }
    if (/^orca:\/\/pair([/?#]|$)/i.test(uri)) {
      pairingIntake.push(uri);
    }
  }

  onDestroy(): void {
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onDestroy');
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    // Main window is created, set main page for this ability
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onWindowStageCreate');
    // M3-02A：先设置 resourceManager，再加载页面；语言偏好异步读取，冷启动后生效。
    AppI18n.initialize(this.context).catch((): void => {});
    AppAppearance.initialize(this.context).catch((): void => {});
    ConnectionLogStore.initialize(this.context).catch((): void => {});

    let mainWindow: window.Window | null = null;
    try {
      mainWindow = windowStage.getMainWindowSync();
      this.mainWindow = mainWindow;
      // B1-01 启动窗口为 #111111，先用浅色状态栏内容，避免黑字叠黑底。
      mainWindow.setWindowSystemBarProperties({ statusBarContentColor: '#FFFFFF' }).catch(() => {});
    } catch (err) {
      hilog.error(DOMAIN, 'testTag', 'Failed to get main window. Cause: %{public}s', JSON.stringify(err));
    }

    windowStage.loadContent('pages/Index', (err) => {
      if (err.code) {
        hilog.error(DOMAIN, 'testTag', 'Failed to load the content. Cause: %{public}s', JSON.stringify(err));
        return;
      }
      hilog.info(DOMAIN, 'testTag', 'Succeeded in loading the content.');
      if (mainWindow !== null) {
        this.applySystemBarForColorMode(mainWindow);
      }
    });

    try {
      this.context.getApplicationContext().setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET);
    } catch (err) {
      hilog.error(DOMAIN, 'testTag', 'Failed to set colorMode. Cause: %{public}s', JSON.stringify(err));
    }
  }

  onConfigurationUpdate(newConfig: Configuration): void {
    this.applySystemBarForColorMode(this.mainWindow);
  }

  private applySystemBarForColorMode(mainWindow: window.Window | null): void {
    if (mainWindow === null) {
      return;
    }
    const isDark: boolean =
      this.context.config.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
    mainWindow.setWindowSystemBarProperties({
      statusBarContentColor: isDark ? '#FFFFFF' : '#000000'
    }).catch(() => {});
  }

  onWindowStageDestroy(): void {
    // Main window is destroyed, release UI related resources
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onWindowStageDestroy');
  }

  onForeground(): void {
    // Ability has brought to foreground
    ConnectionLogStore.record('app', 'info', 'App returned to foreground', '', 'app-foreground');
    getPairingRuntime(this.context).then((runtime): void => {
      runtime.connections.onAppForeground();
      runtime.notifications.refreshPreferences().catch((): void => {});
    }).catch((): void => {});
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onForeground');
  }

  onBackground(): void {
    // Ability has back to background
    ConnectionLogStore.record('app', 'info', 'App went to background', '', 'app-backgrounded');
    getPairingRuntime(this.context).then((runtime): void => {
      runtime.connections.onAppBackground();
    }).catch((): void => {});
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onBackground');
  }
}
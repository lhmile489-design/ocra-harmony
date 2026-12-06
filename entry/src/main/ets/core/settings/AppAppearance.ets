/**
 * M3-03 外观与用量显示偏好。
 * 键：orca:appearance（system/light/dark）、orca:usagePercentageDisplay（used/remaining）。
 */
import { common, ConfigurationConstant } from '@kit.AbilityKit';
import { PreferencesKeyValueStore } from '../store/PreferencesKeyValueStore';

export type AppTheme = 'system' | 'light' | 'dark';
export type UsagePercentageDisplay = 'used' | 'remaining';

const THEME_KEY: string = 'orca:appearance';
const USAGE_KEY: string = 'orca:usagePercentageDisplay';

function normalizeTheme(value: string | null): AppTheme {
  return value === 'light' || value === 'dark' ? value : 'system';
}

function normalizeUsage(value: string | null): UsagePercentageDisplay {
  return value === 'remaining' ? 'remaining' : 'used';
}

export class AppAppearance {
  private static store: PreferencesKeyValueStore | null = null;
  private static theme: AppTheme = 'system';
  private static usage: UsagePercentageDisplay = 'used';
  private static listeners: Array<() => void> = [];

  static async initialize(context: common.Context): Promise<void> {
    try {
      AppAppearance.store = await PreferencesKeyValueStore.create(context);
      AppAppearance.theme = normalizeTheme(await AppAppearance.store.getString(THEME_KEY));
      AppAppearance.usage = normalizeUsage(await AppAppearance.store.getString(USAGE_KEY));
    } catch (error) {
      AppAppearance.theme = 'system';
      AppAppearance.usage = 'used';
    }
    AppAppearance.applyTheme(context);
  }

  static getTheme(): AppTheme {
    return AppAppearance.theme;
  }

  static getUsage(): UsagePercentageDisplay {
    return AppAppearance.usage;
  }

  static subscribe(listener: () => void): () => void {
    AppAppearance.listeners.push(listener);
    return (): void => {
      const index: number = AppAppearance.listeners.indexOf(listener);
      if (index >= 0) {
        AppAppearance.listeners.splice(index, 1);
      }
    };
  }

  static async setTheme(context: common.Context, theme: AppTheme): Promise<void> {
    AppAppearance.theme = theme;
    AppAppearance.applyTheme(context);
    await AppAppearance.persist(THEME_KEY, theme);
    AppAppearance.notify();
  }

  static async setUsage(context: common.Context, usage: UsagePercentageDisplay): Promise<void> {
    AppAppearance.usage = usage;
    await AppAppearance.persist(USAGE_KEY, usage);
    AppAppearance.notify();
  }

  private static async persist(key: string, value: string): Promise<void> {
    if (AppAppearance.store === null) {
      return;
    }
    try {
      await AppAppearance.store.putString(key, value);
    } catch (error) {
      // 保留内存值；下次启动回退旧值。
    }
  }

  private static applyTheme(context: common.Context): void {
    const mode: ConfigurationConstant.ColorMode =
      AppAppearance.theme === 'light'
        ? ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT
        : AppAppearance.theme === 'dark'
          ? ConfigurationConstant.ColorMode.COLOR_MODE_DARK
          : ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET;
    try {
      context.getApplicationContext().setColorMode(mode);
    } catch (error) {
      // 页面尚未加载时忽略，启动后再次应用。
    }
  }

  private static notify(): void {
    const current: Array<() => void> = AppAppearance.listeners.slice();
    for (let i = 0; i < current.length; i++) {
      current[i]();
    }
  }
}

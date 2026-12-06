/**
 * M3-02A 语言基础设施：持久化 orca:uiLanguage，应用当前语言并提供资源字符串读取。
 * 资源：base/element/string.json（中文默认/回退）、en_US/element/string.json（英文）。
 * 说明：系统 setAppPreferredLanguage 在冷启动生效；setLanguage 用于当前会话即时切换。
 */
import { common } from '@kit.AbilityKit';
import { i18n, resourceManager } from '@kit.LocalizationKit';
import { PreferencesKeyValueStore } from '../store/PreferencesKeyValueStore';

export type AppLanguage = 'system' | 'zh_CN' | 'en_US';

const LANGUAGE_KEY: string = 'orca:uiLanguage';

// 单测/未初始化 UI 上下文的最小中文回退（仅动态键；完整资源在 resources/base）。
const FALLBACK: Record<string, string> = {
  'm3_143': '刚刚',
  'm3d_minutes': '%d 分钟',
  'm3d_hours': '%d 小时',
  'm3d_days': '%d 天'
};

function normalize(value: string | null): AppLanguage {
  return value === 'zh_CN' || value === 'en_US' ? value : 'system';
}

export class AppI18n {
  private static manager: resourceManager.ResourceManager | null = null;
  private static store: PreferencesKeyValueStore | null = null;
  private static language: AppLanguage = 'system';
  private static listeners: Array<() => void> = [];

  static async initialize(context: common.Context): Promise<void> {
    AppI18n.manager = context.resourceManager;
    try {
      AppI18n.store = await PreferencesKeyValueStore.create(context);
      AppI18n.language = normalize(await AppI18n.store.getString(LANGUAGE_KEY));
    } catch (error) {
      AppI18n.language = 'system';
    }
    try {
      i18n.System.setAppPreferredLanguage(AppI18n.language === 'system' ? 'default' : AppI18n.apiLanguage());
    } catch (error) {
      // 资源仍按系统默认加载。
    }
  }

  static getLanguage(): AppLanguage {
    return AppI18n.language;
  }

  static subscribe(listener: () => void): () => void {
    AppI18n.listeners.push(listener);
    return (): void => {
      const index: number = AppI18n.listeners.indexOf(listener);
      if (index >= 0) {
        AppI18n.listeners.splice(index, 1);
      }
    };
  }

  private static notify(): void {
    const current: Array<() => void> = AppI18n.listeners.slice();
    for (let i = 0; i < current.length; i++) {
      current[i]();
    }
  }

  static apiLanguage(): string {
    if (AppI18n.language === 'zh_CN') {
      return 'zh-Hans';
    }
    if (AppI18n.language === 'en_US') {
      return 'en-Latn-US';
    }
    return i18n.System.getSystemLanguage();
  }

  static resolvedLanguage(): string {
    return AppI18n.language === 'system' ? i18n.System.getSystemLanguage() : AppI18n.language;
  }

  static async setLanguage(context: common.Context, language: AppLanguage): Promise<void> {
    AppI18n.language = language;
    AppI18n.manager = context.resourceManager;
    if (AppI18n.store === null) {
      try {
        AppI18n.store = await PreferencesKeyValueStore.create(context);
      } catch (error) {
        AppI18n.store = null;
      }
    }
    if (AppI18n.store !== null) {
      await AppI18n.store.putString(LANGUAGE_KEY, language);
    }
    const preferred: string = language === 'system' ? 'default' : AppI18n.apiLanguage();
    try {
      i18n.System.setAppPreferredLanguage(preferred);
    } catch (error) {
      // 冷启动偏好未写入时，当前会话仍尝试切换。
    }
    try {
      context.getApplicationContext().setLanguage(AppI18n.apiLanguage());
    } catch (error) {
      // 页面尚未完成加载；下次启动使用已保存的偏好。
    }
    AppI18n.notify();
  }

  private static fallback(name: string, args: Array<string | number>): string {
    const template: string | undefined = FALLBACK[name];
    if (template === undefined) {
      return name;
    }
    let result: string = template;
    for (let i = 0; i < args.length; i++) {
      result = result.replace(/%[sd]/, String(args[i]));
    }
    return result;
  }

  static text(name: string, ...args: Array<string | number>): string {
    if (AppI18n.manager === null) {
      return AppI18n.fallback(name, args);
    }
    try {
      return AppI18n.manager.getStringByNameSync(name, ...args);
    } catch (error) {
      return AppI18n.fallback(name, args);
    }
  }
}

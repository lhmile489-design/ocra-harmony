/**
 * KeyValueStore 的 Preferences 实现（非敏感数据）。
 * SDK：@ohos.data.preferences（@since 9）。Preferences 非线程安全、禁止多进程，
 * 因此所有读写都经同一条 Promise 链串行化；每次写入后 flush。
 */
import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { KeyValueStore } from './KeyValueStore';

export const PREFERENCES_STORE_NAME: string = 'orca_store';

export class PreferencesKeyValueStore implements KeyValueStore {
  private prefs: preferences.Preferences;
  private chain: Promise<void> = Promise.resolve();

  private constructor(prefs: preferences.Preferences) {
    this.prefs = prefs;
  }

  static async create(
    context: common.Context,
    storeName: string = PREFERENCES_STORE_NAME
  ): Promise<PreferencesKeyValueStore> {
    const options: preferences.Options = { name: storeName };
    try {
      const prefs: preferences.Preferences = await preferences.getPreferences(context, options);
      return new PreferencesKeyValueStore(prefs);
    } catch (error) {
      const err: BusinessError = error as BusinessError;
      throw new Error(`preferences open failed: ${err.code} ${err.message}`);
    }
  }

  private run<T>(operation: () => Promise<T>): Promise<T> {
    const result: Promise<T> = this.chain.then((): Promise<T> => operation());
    this.chain = result.then((): void => {}, (): void => {});
    return result;
  }

  getString(key: string): Promise<string | null> {
    return this.run(async (): Promise<string | null> => {
      const value: preferences.ValueType = await this.prefs.get(key, '');
      if (typeof value === 'string') {
        const text: string = value as string;
        return text.length > 0 ? text : null;
      }
      return null;
    });
  }

  putString(key: string, value: string): Promise<void> {
    return this.run(async (): Promise<void> => {
      await this.prefs.put(key, value);
      await this.prefs.flush();
    });
  }

  getNumber(key: string, defValue: number): Promise<number> {
    return this.run(async (): Promise<number> => {
      const value: preferences.ValueType = await this.prefs.get(key, defValue);
      return typeof value === 'number' ? value as number : defValue;
    });
  }

  putNumber(key: string, value: number): Promise<void> {
    return this.run(async (): Promise<void> => {
      await this.prefs.put(key, value);
      await this.prefs.flush();
    });
  }

  deleteKey(key: string): Promise<void> {
    return this.run(async (): Promise<void> => {
      await this.prefs.delete(key);
      await this.prefs.flush();
    });
  }

  flush(): Promise<void> {
    return this.run(async (): Promise<void> => {
      await this.prefs.flush();
    });
  }
}

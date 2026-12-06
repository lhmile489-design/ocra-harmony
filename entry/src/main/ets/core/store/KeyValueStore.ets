/**
 * CAP-STORE 非敏感数据抽象：主机记录、v2 锁定集合、存储结构版本。
 * 真实实现：PreferencesKeyValueStore；本地测试用内存替身。
 * 约束：Preferences 非线程安全、禁止多进程；实现必须串行化全部读写。
 */
export interface KeyValueStore {
  getString(key: string): Promise<string | null>;
  putString(key: string, value: string): Promise<void>;
  getNumber(key: string, defValue: number): Promise<number>;
  putNumber(key: string, value: number): Promise<void>;
  deleteKey(key: string): Promise<void>;
  flush(): Promise<void>;
}

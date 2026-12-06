/**
 * M0-05 本地测试替身：内存版 KeyValueStore / DeviceTokenStore。
 * 只用于本地单测，不参与设备构建路径（实现类在 core/store 内单独存放）。
 */
import { KeyValueStore } from '../main/ets/core/store/KeyValueStore';
import { DeviceTokenStore } from '../main/ets/core/store/DeviceTokenStore';
import { RelaySecretStore } from '../main/ets/core/store/RelaySecretStore';

export class MemoryKeyValueStore implements KeyValueStore {
  strings: Map<string, string> = new Map<string, string>();
  numbers: Map<string, number> = new Map<string, number>();
  failReads: boolean = false;
  failWrites: boolean = false;

  async getString(key: string): Promise<string | null> {
    if (this.failReads) {
      throw new Error('memory store read failed');
    }
    const value: string | undefined = this.strings.get(key);
    return value === undefined ? null : value;
  }

  async putString(key: string, value: string): Promise<void> {
    if (this.failWrites) {
      throw new Error('memory store write failed');
    }
    this.strings.set(key, value);
  }

  async getNumber(key: string, defValue: number): Promise<number> {
    if (this.failReads) {
      throw new Error('memory store read failed');
    }
    const value: number | undefined = this.numbers.get(key);
    return value === undefined ? defValue : value;
  }

  async putNumber(key: string, value: number): Promise<void> {
    if (this.failWrites) {
      throw new Error('memory store write failed');
    }
    this.numbers.set(key, value);
  }

  async deleteKey(key: string): Promise<void> {
    if (this.failWrites) {
      throw new Error('memory store delete failed');
    }
    this.strings.delete(key);
    this.numbers.delete(key);
  }

  async flush(): Promise<void> {
  }
}

export class MemoryRelaySecretStore implements RelaySecretStore {
  secrets: Map<string, string> = new Map<string, string>();
  failReads: boolean = false;
  failWrites: boolean = false;

  async readSecret(alias: string): Promise<string | null> {
    if (this.failReads) {
      throw new Error('memory relay secret read failed');
    }
    const value: string | undefined = this.secrets.get(alias);
    return value === undefined ? null : value;
  }

  async writeSecret(alias: string, value: string): Promise<void> {
    if (this.failWrites) {
      throw new Error('memory relay secret write failed');
    }
    this.secrets.set(alias, value);
  }

  async deleteSecret(alias: string): Promise<void> {
    if (this.failWrites) {
      throw new Error('memory relay secret delete failed');
    }
    this.secrets.delete(alias);
  }
}

export class MemoryTokenStore implements DeviceTokenStore {
  tokens: Map<string, string> = new Map<string, string>();
  failReads: boolean = false;
  failWrites: boolean = false;
  deleteCount: number = 0;

  async readToken(hostId: string): Promise<string | null> {
    if (this.failReads) {
      throw new Error('memory token read failed');
    }
    const value: string | undefined = this.tokens.get(hostId);
    return value === undefined ? null : value;
  }

  async writeToken(hostId: string, token: string): Promise<void> {
    if (this.failWrites) {
      throw new Error('memory token write failed');
    }
    this.tokens.set(hostId, token);
  }

  async deleteToken(hostId: string): Promise<void> {
    this.deleteCount += 1;
    if (this.failWrites) {
      throw new Error('memory token delete failed');
    }
    this.tokens.delete(hostId);
  }
}

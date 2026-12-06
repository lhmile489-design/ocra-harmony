/**
 * 外部配对深链接入口（M1-03）。
 * EntryAbility 在 onCreate/onNewWant 收下 orca://pair 链接；首页订阅并打开配对确认。
 * 只保存在内存，不写日志、不持久化。
 */
export type PairingLinkListener = (url: string) => void;
export type PairingPairedListener = (hostId: string) => void;

class PairingIntakeStore {
  private pending: string[] = [];
  private listeners: PairingLinkListener[] = [];
  private pairedListeners: PairingPairedListener[] = [];

  push(url: string): void {
    if (url.length === 0) {
      return;
    }
    if (this.listeners.length === 0) {
      this.pending.push(url);
      return;
    }
    const current: PairingLinkListener[] = this.listeners.slice();
    for (let i = 0; i < current.length; i++) {
      current[i](url);
    }
  }

  take(): string | null {
    if (this.pending.length === 0) {
      return null;
    }
    return this.pending.shift() as string;
  }

  subscribe(listener: PairingLinkListener): void {
    if (this.listeners.indexOf(listener) < 0) {
      this.listeners.push(listener);
    }
  }

  unsubscribe(listener: PairingLinkListener): void {
    const index: number = this.listeners.indexOf(listener);
    if (index >= 0) {
      this.listeners.splice(index, 1);
    }
  }

  notifyPaired(hostId: string): void {
    const current: PairingPairedListener[] = this.pairedListeners.slice();
    for (let i = 0; i < current.length; i++) {
      current[i](hostId);
    }
  }

  subscribePaired(listener: PairingPairedListener): void {
    if (this.pairedListeners.indexOf(listener) < 0) {
      this.pairedListeners.push(listener);
    }
  }

  unsubscribePaired(listener: PairingPairedListener): void {
    const index: number = this.pairedListeners.indexOf(listener);
    if (index >= 0) {
      this.pairedListeners.splice(index, 1);
    }
  }
}

export const pairingIntake: PairingIntakeStore = new PairingIntakeStore();

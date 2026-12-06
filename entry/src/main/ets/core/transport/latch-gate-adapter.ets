/**
 * 将任意 v2 锁定存储适配为 LatchGate。
 * 组合根（页面/设备测试）负责注入回调，避免 transport 依赖 store 的具体实现。
 */
import { LatchGate } from './handshake-policy';

export class CallbackLatchGate implements LatchGate {
  private hydrateFn: () => Promise<void>;
  private isLatchedFn: (hostPublicKeyB64: string) => boolean | null;
  private latchFn: (hostPublicKeyB64: string) => void;

  constructor(
    hydrateFn: () => Promise<void>,
    isLatchedFn: (hostPublicKeyB64: string) => boolean | null,
    latchFn: (hostPublicKeyB64: string) => void
  ) {
    this.hydrateFn = hydrateFn;
    this.isLatchedFn = isLatchedFn;
    this.latchFn = latchFn;
  }

  hydrate(): Promise<void> {
    return this.hydrateFn();
  }

  isLatched(hostPublicKeyB64: string): boolean | null {
    return this.isLatchedFn(hostPublicKeyB64);
  }

  latch(hostPublicKeyB64: string): void {
    this.latchFn(hostPublicKeyB64);
  }
}

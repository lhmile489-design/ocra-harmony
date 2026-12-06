/**
 * legacy/v2 拨号策略与降级锁定。
 * Ported from: src/shared/remote-runtime/e2ee/paired-e2ee-framing-policy.ts @ 2026-12-01
 * 改动说明：latch store 改为接口注入（V2HostLatch 适配）；未注水/读失败一律禁止 legacy。
 */
import { HandshakeFraming } from './handshake-types';

export interface LatchGate {
  hydrate(): Promise<void>;
  /** true=已锁定；false=明确未锁定；null=未知（按已锁定处理）。 */
  isLatched(hostPublicKeyB64: string): boolean | null;
  latch(hostPublicKeyB64: string): void;
}

export class FramingPolicy {
  private hostPublicKeyB64: string;
  private latch: LatchGate;
  private helloRefused: boolean = false;

  constructor(hostPublicKeyB64: string, latch: LatchGate) {
    this.hostPublicKeyB64 = hostPublicKeyB64;
    this.latch = latch;
    this.latch.hydrate().catch((): void => {});
  }

  hydrate(): Promise<void> {
    return this.latch.hydrate();
  }

  /** 默认 v2；只有本次拨号被 4001 拒绝且主机明确从未 v2 成功时才用 legacy。 */
  framingForNextDial(): HandshakeFraming {
    return this.helloRefused && this.mayUseLegacy()
      ? HandshakeFraming.LEGACY
      : HandshakeFraming.V2;
  }

  mayUseLegacy(): boolean {
    return this.latch.isLatched(this.hostPublicKeyB64) === false;
  }

  /** 只有已锁定主机的 4001 才是鉴权失败；未知/未锁定按旧桌面处理。 */
  helloRefusalIsAuthFailure(): boolean {
    return this.latch.isLatched(this.hostPublicKeyB64) === true;
  }

  noteV2Authenticated(): void {
    this.helloRefused = false;
    this.latch.latch(this.hostPublicKeyB64);
  }

  noteV2HelloRefused(): void {
    this.helloRefused = true;
    this.latch.hydrate().catch((): void => {});
  }
}

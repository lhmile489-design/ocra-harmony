/**
 * 与传输无关的 E2EE 握手状态机。
 * Ported from: mobile/src/transport/rpc/direct-socket-framing.ts、mobile-e2ee-v2-physical-channel.ts @ 2026-12-01
 * 改动说明：WebSocket 与 crypto 通过接口注入；入站帧串行处理；鉴权拒绝与协议错误分流。
 */
import {
  AuthReply,
  AuthReplyKind,
  DowngradeError,
  HandshakeCrypto,
  HandshakeEvents,
  HandshakeFraming,
  HandshakeState,
  ReadyVerdict
} from './handshake-types';

const MAX_CONSECUTIVE_DECRYPT_FAILURES: number = 5;

export class HandshakeMachine {
  private crypto: HandshakeCrypto;
  private events: HandshakeEvents;
  private state: HandshakeState = HandshakeState.AWAITING_READY;
  private failed: boolean = false;
  private consecutiveDecryptFailures: number = 0;
  private chain: Promise<void> = Promise.resolve();

  constructor(crypto: HandshakeCrypto, events: HandshakeEvents) {
    this.crypto = crypto;
    this.events = events;
  }

  getState(): HandshakeState {
    return this.state;
  }

  async start(): Promise<void> {
    if (this.failed) {
      return;
    }
    const hello: string = await this.crypto.start();
    if (!this.failed) {
      this.events.sendText(hello);
    }
  }

  handleText(frame: string): Promise<void> {
    return this.enqueue(async (): Promise<void> => {
      await this.processText(frame);
    });
  }

  handleBinary(frame: Uint8Array): Promise<void> {
    return this.enqueue(async (): Promise<void> => {
      this.processBinary(frame);
    });
  }

  /** READY 后密封业务文本帧；未就绪或密封失败返回 null。 */
  async sealText(plaintext: string): Promise<string | null> {
    if (this.failed || this.state !== HandshakeState.READY) {
      return null;
    }
    try {
      return await this.crypto.sealText(plaintext);
    } catch (error) {
      return null;
    }
  }

  private enqueue(operation: () => Promise<void>): Promise<void> {
    const result: Promise<void> = this.chain.then(operation);
    this.chain = result.then((): void => {}, (): void => {});
    return result;
  }

  private async processText(frame: string): Promise<void> {
    if (this.failed) {
      return;
    }
    if (this.state === HandshakeState.READY) {
      const plaintext: string | null = this.crypto.openText(frame);
      if (plaintext === null) {
        this.noteDecryptFailure();
        return;
      }
      this.consecutiveDecryptFailures = 0;
      this.events.text(plaintext);
      return;
    }
    if (this.state === HandshakeState.AWAITING_READY) {
      const verdict: ReadyVerdict = await this.crypto.acceptReadyText(frame);
      if (verdict === ReadyVerdict.ACCEPTED) {
        this.state = HandshakeState.AWAITING_AUTHENTICATED;
        this.events.readyAccepted();
        let authFrame: string;
        try {
          authFrame = await this.crypto.sealAuth();
        } catch (error) {
          this.failProtocol(error as Error);
          return;
        }
        if (!this.failed) {
          this.events.sendText(authFrame);
        }
        return;
      }
      if (verdict === ReadyVerdict.DOWNGRADE_REFUSED) {
        this.failProtocol(new DowngradeError('auth') as Error);
        return;
      }
      if (this.crypto.framing() === HandshakeFraming.V2) {
        // v2 ready 之前的错误按鉴权失败处理（与 Android physical channel 一致）。
        this.failAuth('invalid e2ee_ready');
        return;
      }
      // legacy：非 ready 的明文帧可能是加密后的 e2ee_error，尝试解密分类。
      const plaintext: string | null = this.crypto.openText(frame);
      if (plaintext !== null) {
        this.handleAuthReply(plaintext);
      }
      return;
    }

    const plaintext: string | null = this.crypto.openText(frame);
    if (plaintext === null) {
      this.failProtocol(new Error('E2EE handshake decryption failed'));
      return;
    }
    this.handleAuthReply(plaintext);
  }

  private processBinary(frame: Uint8Array): void {
    if (this.failed || this.state !== HandshakeState.READY) {
      return;
    }
    const plaintext: Uint8Array | null = this.crypto.openBinary(frame);
    if (plaintext === null) {
      this.noteDecryptFailure();
      return;
    }
    this.consecutiveDecryptFailures = 0;
    this.events.binary(plaintext);
  }

  private handleAuthReply(plaintext: string): void {
    const reply: AuthReply = this.crypto.classifyAuthReply(plaintext);
    if (reply.kind === AuthReplyKind.AUTHENTICATED) {
      this.state = HandshakeState.READY;
      this.events.authenticated();
      return;
    }
    if (
      reply.kind === AuthReplyKind.REJECTED &&
      (reply.type === 'e2ee_error' || reply.errorCode === 'unauthorized')
    ) {
      const code: string = reply.errorCode === null ? (reply.type === null ? 'unknown' : reply.type) : reply.errorCode;
      this.failAuth(`authentication rejected (${code})`);
      return;
    }
    this.failProtocol(new Error('invalid E2EE authenticated response'));
  }

  private noteDecryptFailure(): void {
    this.consecutiveDecryptFailures += 1;
    if (this.consecutiveDecryptFailures >= MAX_CONSECUTIVE_DECRYPT_FAILURES) {
      this.failProtocol(new Error('Too many E2EE decryption failures'));
    }
  }

  private failAuth(reason: string): void {
    if (this.failed) {
      return;
    }
    this.failed = true;
    this.events.authRejected(reason);
  }

  private failProtocol(error: Error): void {
    if (this.failed) {
      return;
    }
    this.failed = true;
    this.events.protocolError(error);
  }
}

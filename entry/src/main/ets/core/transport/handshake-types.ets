/**
 * 握手状态机共享类型。
 * Ported from: src/shared/remote-runtime/e2ee/paired-e2ee-client-handshake.ts @ 2026-12-01
 * 改动说明：联合类型改为枚举 + 类；事件改为接口，便于本地用假实现测试。
 */

export enum HandshakeFraming {
  LEGACY = 'legacy',
  V2 = 'v2'
}

export enum HandshakeState {
  AWAITING_READY = 'awaiting-ready',
  AWAITING_AUTHENTICATED = 'awaiting-authenticated',
  READY = 'ready'
}

export enum ReadyVerdict {
  ACCEPTED = 'accepted',
  INVALID = 'invalid',
  UNEXPECTED = 'unexpected',
  DOWNGRADE_REFUSED = 'downgrade_refused'
}

export enum AuthReplyKind {
  AUTHENTICATED = 'authenticated',
  REJECTED = 'rejected',
  INVALID = 'invalid'
}

export class AuthReply {
  kind: AuthReplyKind = AuthReplyKind.INVALID;
  type: string | null = null;
  errorCode: string | null = null;
  errorDeviceId: string | null = null;
}

export class DowngradeError extends Error {
  stage: string;

  constructor(stage: string) {
    super(`host is latched to E2EE v2; refusing legacy ${stage}`);
    this.name = 'DowngradeError';
    this.stage = stage;
  }
}

/** 握手 crypto 抽象：真实实现用 core/crypto；本地测试用假实现。 */
export interface HandshakeCrypto {
  framing(): HandshakeFraming;
  /** 生成并返回 hello 文本；legacy 在锁定后抛 DowngradeError。 */
  start(): Promise<string>;
  /** v2 需要异步派生 key schedule，因此统一为 Promise。 */
  acceptReadyText(frame: string): Promise<ReadyVerdict>;
  transcriptHashB64(): string | null;
  /** 生成并返回密封后的 auth 帧文本。 */
  sealAuth(): Promise<string>;
  /** READY 后密封业务文本帧（RPC 请求）。 */
  sealText(plaintext: string): Promise<string>;
  classifyAuthReply(plaintext: string): AuthReply;
  openText(frame: string): string | null;
  openBinary(frame: Uint8Array): Uint8Array | null;
}

/** 握手事件出口：socket 层负责实际发送与状态迁移。 */
export interface HandshakeEvents {
  sendText(text: string): void;
  readyAccepted(): void;
  authenticated(): void;
  authRejected(reason: string): void;
  protocolError(error: Error): void;
  text(plaintext: string): void;
  binary(bytes: Uint8Array): void;
}

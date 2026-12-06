/**
 * M0-06 本地测试替身：握手 crypto 与事件、latch gate。
 * 真实 crypto/WebSocket 在设备侧验证；本地只测状态机与纯逻辑。
 */
import {
  AuthReply,
  AuthReplyKind,
  HandshakeCrypto,
  HandshakeEvents,
  HandshakeFraming,
  ReadyVerdict
} from '../main/ets/core/transport/handshake-types';
import { LatchGate } from '../main/ets/core/transport/handshake-policy';

export class RecordingHandshakeEvents implements HandshakeEvents {
  sent: string[] = [];
  readyAcceptedCount: number = 0;
  authenticatedCount: number = 0;
  authRejectedCount: number = 0;
  protocolErrorCount: number = 0;
  texts: string[] = [];
  binaryCount: number = 0;
  lastReason: string = '';

  sendText(text: string): void {
    this.sent.push(text);
  }

  readyAccepted(): void {
    this.readyAcceptedCount += 1;
  }

  authenticated(): void {
    this.authenticatedCount += 1;
  }

  authRejected(reason: string): void {
    this.authRejectedCount += 1;
    this.lastReason = reason;
  }

  protocolError(error: Error): void {
    this.protocolErrorCount += 1;
    this.lastReason = error.message;
  }

  text(plaintext: string): void {
    this.texts.push(plaintext);
  }

  binary(bytes: Uint8Array): void {
    this.binaryCount += 1;
  }
}

export function authenticatedReply(): AuthReply {
  const reply = new AuthReply();
  reply.kind = AuthReplyKind.AUTHENTICATED;
  return reply;
}

export function rejectedReply(type: string, code: string): AuthReply {
  const reply = new AuthReply();
  reply.kind = AuthReplyKind.REJECTED;
  reply.type = type;
  reply.errorCode = code;
  return reply;
}

export class FakeHandshakeCrypto implements HandshakeCrypto {
  framingValue: HandshakeFraming = HandshakeFraming.LEGACY;
  hello: string = 'hello-frame';
  readyVerdict: ReadyVerdict = ReadyVerdict.ACCEPTED;
  authFrame: string = 'auth-frame';
  authReplyValue: AuthReply = authenticatedReply();
  openTextValue: string | null = 'sealed-ack';
  openBinaryValue: Uint8Array | null = null;
  transcriptHash: string | null = 'transcript-hash';

  framing(): HandshakeFraming {
    return this.framingValue;
  }

  async start(): Promise<string> {
    return this.hello;
  }

  async acceptReadyText(frame: string): Promise<ReadyVerdict> {
    return this.readyVerdict;
  }

  transcriptHashB64(): string | null {
    return this.transcriptHash;
  }

  async sealAuth(): Promise<string> {
    return this.authFrame;
  }

  async sealText(plaintext: string): Promise<string> {
    return `sealed:${plaintext}`;
  }

  classifyAuthReply(plaintext: string): AuthReply {
    return this.authReplyValue;
  }

  openText(frame: string): string | null {
    return this.openTextValue;
  }

  openBinary(frame: Uint8Array): Uint8Array | null {
    return this.openBinaryValue;
  }
}

export class FakeLatchGate implements LatchGate {
  value: boolean | null = false;
  hydrated: boolean = false;
  latchCalls: string[] = [];

  async hydrate(): Promise<void> {
    this.hydrated = true;
  }

  isLatched(hostPublicKeyB64: string): boolean | null {
    return this.value;
  }

  latch(hostPublicKeyB64: string): void {
    this.latchCalls.push(hostPublicKeyB64);
    this.value = true;
  }
}

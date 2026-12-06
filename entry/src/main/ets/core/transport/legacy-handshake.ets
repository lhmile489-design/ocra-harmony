/**
 * legacy E2EE 握手 crypto 实现。
 * Ported from: src/shared/remote-runtime/e2ee/paired-e2ee-client-handshake.ts（legacy 分支）@ 2026-12-01
 * 改动说明：使用 core/crypto 的 NaCl 移植；hello 不带 v 字段；锁定主机拒绝 legacy。
 */
import { decodeCanonicalBase64, encodeBase64 } from '../crypto/b64';
import {
  E2eeKeyPair,
  deriveSharedKey,
  generateSessionKeyPair,
  openLegacyBytes,
  openLegacyText,
  sealLegacyText
} from '../crypto/legacy-e2ee';
import {
  AuthReply,
  AuthReplyKind,
  DowngradeError,
  HandshakeCrypto,
  HandshakeFraming,
  ReadyVerdict
} from './handshake-types';

class LegacyHelloMessage {
  type: string = 'e2ee_hello';
  publicKeyB64: string = '';
}

class LegacyAuthMessage {
  type: string = 'e2ee_auth';
  deviceToken: string = '';
}

function parseJson(text: string): Object | null {
  try {
    return JSON.parse(text) as Object;
  } catch (error) {
    return null;
  }
}

function asRecord(value: Object): Record<string, Object> | null {
  if (value === null || typeof value !== 'object' || Array.isArray(value)) {
    return null;
  }
  return value as Record<string, Object>;
}

function readString(record: Record<string, Object>, key: string): string | null {
  const value: Object = record[key];
  return typeof value === 'string' ? value as string : null;
}

export class LegacyHandshakeCrypto implements HandshakeCrypto {
  private hostPublicKeyB64: string;
  private deviceToken: string;
  private mayUseLegacy: () => boolean;
  private keyPair: E2eeKeyPair | null = null;
  private sharedKey: Uint8Array | null = null;

  constructor(hostPublicKeyB64: string, deviceToken: string, mayUseLegacy: () => boolean) {
    this.hostPublicKeyB64 = hostPublicKeyB64;
    this.deviceToken = deviceToken;
    this.mayUseLegacy = mayUseLegacy;
  }

  framing(): HandshakeFraming {
    return HandshakeFraming.LEGACY;
  }

  async start(): Promise<string> {
    if (!this.mayUseLegacy()) {
      throw new DowngradeError('hello');
    }
    const hostPublicKey: Uint8Array | null = decodeCanonicalBase64(this.hostPublicKeyB64);
    if (hostPublicKey === null || hostPublicKey.length !== 32) {
      throw new Error('Invalid pinned host public key');
    }
    const pair: E2eeKeyPair = await generateSessionKeyPair();
    this.keyPair = pair;
    this.sharedKey = deriveSharedKey(pair.secretKey, hostPublicKey);
    const hello = new LegacyHelloMessage();
    hello.publicKeyB64 = encodeBase64(pair.publicKey);
    return JSON.stringify(hello);
  }

  async acceptReadyText(frame: string): Promise<ReadyVerdict> {
    const parsed: Object | null = parseJson(frame);
    if (parsed === null) {
      return ReadyVerdict.INVALID;
    }
    const record: Record<string, Object> | null = asRecord(parsed);
    if (record === null || readString(record, 'type') !== 'e2ee_ready') {
      return ReadyVerdict.UNEXPECTED;
    }
    return this.mayUseLegacy() ? ReadyVerdict.ACCEPTED : ReadyVerdict.DOWNGRADE_REFUSED;
  }

  transcriptHashB64(): string | null {
    return null;
  }

  async sealAuth(): Promise<string> {
    // ready 与 auth 之间另一条连接可能已写锁；发送前重新核对降级策略。
    if (!this.mayUseLegacy()) {
      throw new DowngradeError('auth');
    }
    const sharedKey: Uint8Array | null = this.sharedKey;
    if (sharedKey === null) {
      throw new Error('legacy handshake is not ready');
    }
    const auth = new LegacyAuthMessage();
    auth.deviceToken = this.deviceToken;
    return sealLegacyText(JSON.stringify(auth), sharedKey);
  }

  async sealText(plaintext: string): Promise<string> {
    const sharedKey: Uint8Array | null = this.sharedKey;
    if (sharedKey === null) {
      throw new Error('legacy handshake is not ready');
    }
    return sealLegacyText(plaintext, sharedKey);
  }

  classifyAuthReply(plaintext: string): AuthReply {
    const reply = new AuthReply();
    const parsed: Object | null = parseJson(plaintext);
    if (parsed === null) {
      return reply;
    }
    const record: Record<string, Object> | null = asRecord(parsed);
    if (record === null) {
      return reply;
    }
    const type: string | null = readString(record, 'type');
    if (type === 'e2ee_authenticated') {
      reply.kind = AuthReplyKind.AUTHENTICATED;
      return reply;
    }
    reply.kind = AuthReplyKind.REJECTED;
    reply.type = type;
    const errorRecord: Record<string, Object> | null = asRecord(record['error']);
    if (errorRecord !== null) {
      reply.errorCode = readString(errorRecord, 'code');
      reply.errorDeviceId = readString(errorRecord, 'deviceId');
    }
    return reply;
  }

  openText(frame: string): string | null {
    const sharedKey: Uint8Array | null = this.sharedKey;
    if (sharedKey === null) {
      return null;
    }
    return openLegacyText(frame, sharedKey);
  }

  openBinary(frame: Uint8Array): Uint8Array | null {
    const sharedKey: Uint8Array | null = this.sharedKey;
    if (sharedKey === null) {
      return null;
    }
    return openLegacyBytes(frame, sharedKey);
  }
}

/**
 * legacy E2EE（NaCl box，与 orca 现网旧版协议兼容）。
 * 对照来源（只读）：orca `mobile/src/transport/encryption/e2ee.ts`。
 * 帧格式：base64( nonce(24) ‖ box.after(明文, nonce, sharedKey) )；二进制帧为未 base64 的同结构字节。
 */
import {
  BOX_NONCE_LENGTH,
  BOX_OVERHEAD_LENGTH,
  boxAfter,
  boxBefore,
  boxOpenAfter,
  scalarmult
} from './nacl/Nacl';
import { decodeCanonicalBase64, encodeBase64 } from './b64';
import { bytesToUtf8, concatBytes, utf8ToBytes } from './bytes';
import { secureRandomBytes } from './random';

export class E2eeKeyPair {
  publicKey: Uint8Array = new Uint8Array(32);
  secretKey: Uint8Array = new Uint8Array(32);
}

/** 生成客户端 X25519 会话密钥对（secret 随机 32 字节，公钥经 basepoint 标量乘）。 */
export async function generateSessionKeyPair(): Promise<E2eeKeyPair> {
  const secretKey = await secureRandomBytes(32);
  const basepoint = new Uint8Array(32);
  basepoint[0] = 9;
  const publicKey = new Uint8Array(32);
  scalarmult(publicKey, secretKey, basepoint);
  const pair = new E2eeKeyPair();
  pair.secretKey = secretKey;
  pair.publicKey = publicKey;
  return pair;
}

/** box.before：X25519 DH + HSalsa20，即 legacy 共享密钥。 */
export function deriveSharedKey(ourSecretKey: Uint8Array, peerPublicKey: Uint8Array): Uint8Array {
  if (peerPublicKey.length !== 32 || ourSecretKey.length !== 32) {
    throw new Error('Invalid key length for deriveSharedKey');
  }
  return boxBefore(peerPublicKey, ourSecretKey);
}

/** 加密字符串为 legacy 文本帧（base64）。 */
export async function sealLegacyText(plaintext: string, sharedKey: Uint8Array): Promise<string> {
  const frame = await sealLegacyBytes(utf8ToBytes(plaintext), sharedKey);
  return encodeBase64(frame);
}

/** 解密 legacy 文本帧；非认证返回 null。 */
export function openLegacyText(frameB64: string, sharedKey: Uint8Array): string | null {
  const bundle = decodeCanonicalBase64(frameB64);
  if (bundle === null) {
    return null;
  }
  const plaintext = openLegacyBytes(bundle, sharedKey);
  return plaintext === null ? null : bytesToUtf8(plaintext);
}

/** 加密字节为 legacy 二进制帧：nonce(24) ‖ box.after(明文)。 */
export async function sealLegacyBytes(plaintext: Uint8Array, sharedKey: Uint8Array): Promise<Uint8Array> {
  const nonce = await secureRandomBytes(BOX_NONCE_LENGTH);
  const ciphertext = boxAfter(plaintext, nonce, sharedKey);
  return concatBytes([nonce, ciphertext]);
}

/** 解密 legacy 二进制帧；非认证返回 null。 */
export function openLegacyBytes(bundle: Uint8Array, sharedKey: Uint8Array): Uint8Array | null {
  if (bundle.length < BOX_NONCE_LENGTH + BOX_OVERHEAD_LENGTH) {
    return null;
  }
  const nonce = bundle.subarray(0, BOX_NONCE_LENGTH);
  const ciphertext = bundle.subarray(BOX_NONCE_LENGTH);
  return boxOpenAfter(ciphertext, nonce, sharedKey);
}

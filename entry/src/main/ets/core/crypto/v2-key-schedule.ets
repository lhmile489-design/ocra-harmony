/**
 * E2EE v2 密钥派生（HKDF-SHA256）。
 * 对照来源（只读）：orca `src/shared/remote-runtime/e2ee/paired-e2ee-v2-key-schedule.ts`。
 * 标签字节（含结尾 NUL）：
 *   salt = SHA-256( 'orca-mobile-e2ee/v2/salt\\0' ‖ clientNonce ‖ desktopNonce )
 *   info = 'orca-mobile-e2ee/v2/session\\0' ‖ transcriptHash
 *   expanded = HKDF-SHA256(sharedSecret, salt, info, 96B)
 *     → mobileToDesktopKey(32) ‖ desktopToMobileKey(32) ‖ sessionId(32)
 * 实现：SHA-256 用 cryptoFramework.createMd；HKDF 用原生 createKdf('HKDF|SHA256')（API 11+）。
 */
import { cryptoFramework } from '@kit.CryptoArchitectureKit';
import { concatBytes, utf8ToBytes } from './bytes';

const SALT_LABEL: string = 'orca-mobile-e2ee/v2/salt\0';
const INFO_LABEL: string = 'orca-mobile-e2ee/v2/session\0';

export class PairedE2EEV2KeySchedule {
  mobileToDesktopKey: Uint8Array = new Uint8Array(32);
  desktopToMobileKey: Uint8Array = new Uint8Array(32);
  sessionId: Uint8Array = new Uint8Array(32);
  transcriptHash: Uint8Array = new Uint8Array(32);
}

export class PairedE2EEV2KeyScheduleArgs {
  sharedSecret: Uint8Array = new Uint8Array(32);
  transcript: Uint8Array = new Uint8Array(0);
  clientNonce: Uint8Array = new Uint8Array(32);
  desktopNonce: Uint8Array = new Uint8Array(32);
}

const SYSCAP_CRYPTO_MD: string = 'SystemCapability.Security.CryptoFramework.MessageDigest';

export async function sha256(bytes: Uint8Array): Promise<Uint8Array> {
  if (canIUse('SystemCapability.Security.CryptoFramework.MessageDigest')) {
    const md = cryptoFramework.createMd('SHA256');
    await md.update({ data: bytes });
    const digest = await md.digest();
    return digest.data;
  }
  throw new Error(`SHA-256 unavailable: ${SYSCAP_CRYPTO_MD}`);
}

async function hmacSha256(key: Uint8Array, data: Uint8Array): Promise<Uint8Array> {
  const keyBlob: cryptoFramework.DataBlob = { data: key };
  const generator = cryptoFramework.createSymKeyGenerator('HMAC|SHA256');
  const symKey = await generator.convertKey(keyBlob);
  const mac = cryptoFramework.createMac('SHA256');
  await mac.init(symKey);
  await mac.update({ data: data });
  const result = await mac.doFinal();
  return result.data;
}

/**
 * RFC 5869 HKDF-SHA256。
 * M0-04 设备实测：createKdf('HKDF|SHA256').generateSecret 在 API 26 模拟器上报
 * “build context fail.”（尝试了带/不带 EXTRACT_AND_EXPAND 两种 algName），
 * 故改用系统 HMAC-SHA256 手工实现（M0-01 已把该路径列为可行回退）。
 */
async function hkdfSha256(
  sharedSecret: Uint8Array,
  salt: Uint8Array,
  info: Uint8Array,
  keySize: number
): Promise<Uint8Array> {
  const effectiveSalt = salt.length > 0 ? salt : new Uint8Array(32);
  const prk = await hmacSha256(effectiveSalt, sharedSecret);
  const blocks: Uint8Array[] = [];
  let produced = 0;
  let previous = new Uint8Array(0);
  let counter = 1;
  while (produced < keySize) {
    const input = concatBytes([previous, info, new Uint8Array([counter & 0xff])]);
    previous = await hmacSha256(prk, input);
    blocks.push(previous);
    produced += previous.length;
    counter += 1;
  }
  return concatBytes(blocks).subarray(0, keySize);
}

function requireLength(bytes: Uint8Array, expected: number, label: string): void {
  if (bytes.length !== expected) {
    throw new Error(`Invalid ${label}: expected ${expected} bytes, got ${bytes.length}`);
  }
}

export async function derivePairedE2EEV2KeySchedule(
  args: PairedE2EEV2KeyScheduleArgs
): Promise<PairedE2EEV2KeySchedule> {
  requireLength(args.sharedSecret, 32, 'shared secret');
  requireLength(args.clientNonce, 32, 'client nonce');
  requireLength(args.desktopNonce, 32, 'desktop nonce');

  const transcriptHash = await sha256(args.transcript);
  const salt = await sha256(concatBytes([utf8ToBytes(SALT_LABEL), args.clientNonce, args.desktopNonce]));
  const info = concatBytes([utf8ToBytes(INFO_LABEL), transcriptHash]);
  const expanded = await hkdfSha256(args.sharedSecret, salt, info, 96);

  const schedule = new PairedE2EEV2KeySchedule();
  schedule.transcriptHash = transcriptHash;
  schedule.mobileToDesktopKey = expanded.subarray(0, 32);
  schedule.desktopToMobileKey = expanded.subarray(32, 64);
  schedule.sessionId = expanded.subarray(64, 96);
  return schedule;
}

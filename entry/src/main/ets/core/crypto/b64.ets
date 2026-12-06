/**
 * 规范 base64 编解码（与 orca `mobile/src/transport/encryption/base64-byte-codec.ts` 语义一致）。
 * - 编码用系统 util.Base64Helper（标准字母表、带填充）。
 * - 解码严格校验：长度 4 的倍数、只允许规范填充、重编码必须等于输入。
 * 来源：orca `mobile/src/transport/encryption/base64-byte-codec.ts`（只读对照，按 ArkTS 重写）。
 */
import { util } from '@kit.ArkTS';

const BASE64_ALPHABET: string = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';

export function encodeBase64(bytes: Uint8Array): string {
  if (bytes.length === 0) {
    return '';
  }
  const helper = new util.Base64Helper();
  return helper.encodeToStringSync(bytes);
}

/** 规范 base64 解码；非规范输入返回 null（不抛异常）。 */
export function decodeCanonicalBase64(value: string): Uint8Array | null {
  if (value.length % 4 !== 0) {
    return null;
  }
  const padding = value.endsWith('==') ? 2 : value.endsWith('=') ? 1 : 0;
  for (let i = 0; i < value.length - padding; i++) {
    if (BASE64_ALPHABET.indexOf(value.charAt(i)) < 0) {
      return null;
    }
  }
  let bytes: Uint8Array;
  try {
    const helper = new util.Base64Helper();
    bytes = helper.decodeSync(value);
  } catch (e) {
    return null;
  }
  // 长度方程排除空白与多余填充；重编码相等排除畸形末位。
  if (bytes.length !== (value.length / 4) * 3 - padding) {
    return null;
  }
  if (encodeBase64(bytes) !== value) {
    return null;
  }
  return bytes;
}

/**
 * 字节工具：hex / UTF-8 / 比较 / 拼接（CAP-CRYPTO 内部使用）。
 * 纯函数，无系统 API 依赖，可本地单测（TextEncoder/TextDecoder 由 util 提供）。
 */
import { util } from '@kit.ArkTS';

const HEX_DIGITS: string = '0123456789abcdef';

export function bytesToHex(bytes: Uint8Array): string {
  let out: string = '';
  for (let i = 0; i < bytes.length; i++) {
    const b = bytes[i];
    out += HEX_DIGITS.charAt(b >> 4) + HEX_DIGITS.charAt(b & 0x0f);
  }
  return out;
}

export function hexToBytes(hex: string): Uint8Array {
  if (hex.length % 2 !== 0) {
    throw new Error(`Invalid hex length: ${hex.length}`);
  }
  const out = new Uint8Array(hex.length / 2);
  for (let i = 0; i < out.length; i++) {
    const byte = parseInt(hex.substring(i * 2, i * 2 + 2), 16);
    if (Number.isNaN(byte)) {
      throw new Error(`Invalid hex at ${i * 2}`);
    }
    out[i] = byte;
  }
  return out;
}

export function utf8ToBytes(value: string): Uint8Array {
  // 设备实测：util.TextEncoder.encodeInto('') 可能返回 undefined；空串显式返回空字节。
  if (value.length === 0) {
    return new Uint8Array(0);
  }
  const encoder = new util.TextEncoder();
  return encoder.encodeInto(value);
}

export function bytesToUtf8(bytes: Uint8Array): string {
  const decoder = util.TextDecoder.create('utf-8');
  return decoder.decodeToString(bytes);
}

export function bytesEqual(a: Uint8Array, b: Uint8Array): boolean {
  if (a.length !== b.length) {
    return false;
  }
  for (let i = 0; i < a.length; i++) {
    if (a[i] !== b[i]) {
      return false;
    }
  }
  return true;
}

export function concatBytes(parts: Uint8Array[]): Uint8Array {
  let total = 0;
  for (let i = 0; i < parts.length; i++) {
    total += parts[i].length;
  }
  const out = new Uint8Array(total);
  let offset = 0;
  for (let i = 0; i < parts.length; i++) {
    out.set(parts[i], offset);
    offset += parts[i].length;
  }
  return out;
}

export function uint32Be(value: number): Uint8Array {
  const out = new Uint8Array(4);
  new DataView(out.buffer).setUint32(0, value, false);
  return out;
}

export function uint64Be(value: bigint): Uint8Array {
  const out = new Uint8Array(8);
  const view = new DataView(out.buffer);
  view.setUint32(0, Number((value >> 32n) & 0xffffffffn), false);
  view.setUint32(4, Number(value & 0xffffffffn), false);
  return out;
}


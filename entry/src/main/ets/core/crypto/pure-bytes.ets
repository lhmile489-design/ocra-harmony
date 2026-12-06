/**
 * 纯 JS 字节工具（不依赖 util / 系统 Kit），供本地单测可用的 Base64 与 UTF-8。
 * 仅用于 Relay 协议哈希与解码；v2 加密仍使用 core/crypto 的既有实现。
 */

const BASE64_ALPHABET: string = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';
const BASE64URL_ALPHABET: string = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_';

/** 标准 UTF-8 编码；孤立代理项按 TextEncoder 语义替换为 U+FFFD。 */
export function utf8Encode(value: string): Uint8Array {
  const out: number[] = [];
  let i: number = 0;
  while (i < value.length) {
    const first: number = value.charCodeAt(i);
    if (first < 0x80) {
      out.push(first);
      i += 1;
      continue;
    }
    if (first < 0x800) {
      out.push(0xc0 | (first >> 6));
      out.push(0x80 | (first & 0x3f));
      i += 1;
      continue;
    }
    if (first >= 0xd800 && first <= 0xdbff && i + 1 < value.length) {
      const second: number = value.charCodeAt(i + 1);
      if (second >= 0xdc00 && second <= 0xdfff) {
        const codePoint: number = 0x10000 + ((first - 0xd800) << 10) + (second - 0xdc00);
        out.push(0xf0 | (codePoint >> 18));
        out.push(0x80 | ((codePoint >> 12) & 0x3f));
        out.push(0x80 | ((codePoint >> 6) & 0x3f));
        out.push(0x80 | (codePoint & 0x3f));
        i += 2;
        continue;
      }
    }
    if (first >= 0xd800 && first <= 0xdfff) {
      out.push(0xef);
      out.push(0xbf);
      out.push(0xbd);
      i += 1;
      continue;
    }
    out.push(0xe0 | (first >> 12));
    out.push(0x80 | ((first >> 6) & 0x3f));
    out.push(0x80 | (first & 0x3f));
    i += 1;
  }
  return new Uint8Array(out);
}

function encodeWithAlphabet(bytes: Uint8Array, alphabet: string, padding: boolean): string {
  let out: string = '';
  let i: number = 0;
  while (i + 2 < bytes.length) {
    const value: number = (bytes[i] << 16) | (bytes[i + 1] << 8) | bytes[i + 2];
    out += alphabet.charAt((value >> 18) & 0x3f);
    out += alphabet.charAt((value >> 12) & 0x3f);
    out += alphabet.charAt((value >> 6) & 0x3f);
    out += alphabet.charAt(value & 0x3f);
    i += 3;
  }
  const remaining: number = bytes.length - i;
  if (remaining === 1) {
    const value: number = bytes[i] << 16;
    out += alphabet.charAt((value >> 18) & 0x3f);
    out += alphabet.charAt((value >> 12) & 0x3f);
    if (padding) {
      out += '==';
    }
  } else if (remaining === 2) {
    const value: number = (bytes[i] << 16) | (bytes[i + 1] << 8);
    out += alphabet.charAt((value >> 18) & 0x3f);
    out += alphabet.charAt((value >> 12) & 0x3f);
    out += alphabet.charAt((value >> 6) & 0x3f);
    if (padding) {
      out += '=';
    }
  }
  return out;
}

/** 标准 Base64（带填充），用于校验规范公钥编码。 */
export function base64StandardEncode(bytes: Uint8Array): string {
  return encodeWithAlphabet(bytes, BASE64_ALPHABET, true);
}

/** Base64URL（无填充），用于 relayHostId / 凭据哈希。 */
export function base64UrlEncode(bytes: Uint8Array): string {
  return encodeWithAlphabet(bytes, BASE64URL_ALPHABET, false);
}

/** 规范标准 Base64 解码；非规范输入（字母表、填充、重编码不一致）返回 null。 */
export function decodeCanonicalBase64(value: string): Uint8Array | null {
  if (value.length === 0 || value.length % 4 !== 0) {
    return null;
  }
  if (!/^[A-Za-z0-9+/]+={0,2}$/.test(value)) {
    return null;
  }
  const padding: number = value.endsWith('==') ? 2 : value.endsWith('=') ? 1 : 0;
  const out: number[] = [];
  let buffer: number = 0;
  let bits: number = 0;
  for (let i = 0; i < value.length - padding; i++) {
    const index: number = BASE64_ALPHABET.indexOf(value.charAt(i));
    if (index < 0) {
      return null;
    }
    buffer = (buffer << 6) | index;
    bits += 6;
    if (bits >= 8) {
      bits -= 8;
      out.push((buffer >> bits) & 0xff);
    }
  }
  const bytes = new Uint8Array(out);
  if (base64StandardEncode(bytes) !== value) {
    return null;
  }
  return bytes;
}

/** 32 字节规范 Base64 公钥（Relay offer 要求）。 */
export function isCanonical32ByteBase64(value: string): boolean {
  if (!/^[A-Za-z0-9+/]{43}=$/.test(value)) {
    return false;
  }
  const bytes: Uint8Array | null = decodeCanonicalBase64(value);
  return bytes !== null && bytes.length === 32;
}

/**
 * 配对 offer 解码与校验（M1-03）。
 * 契约：docs/API.md 2.7、mobile/src/pairing/pairing.ts、
 * src/shared/remote-runtime/pairing/mobile-relay-pairing-offer.ts。
 * 只接受 mobile scope；runtime scope 是给另一台 Orca 的链接，必须拒绝。
 */

import { isCanonical32ByteBase64 } from '../../core/crypto/pure-bytes';
import {
  PairingRelay,
  deriveRelayHostId,
  parsePairingRelay
} from '../../core/relay/relay-contract';

export const PAIRING_CODE_MAX_CHARACTERS: number = 128 * 1024;
export const PAIRING_INPUT_MAX_CHARACTERS: number = PAIRING_CODE_MAX_CHARACTERS + 1024;
export const PAIRING_ENDPOINT_MAX_CHARACTERS: number = 16 * 1024;
export const PAIRING_DEVICE_TOKEN_MAX_CHARACTERS: number = 64 * 1024;
export const PAIRING_PUBLIC_KEY_MAX_CHARACTERS: number = 4 * 1024;
export const PAIRING_OFFER_VERSION: number = 2;

export enum PairingOfferError {
  EMPTY = 'empty',
  TOO_LONG = 'too-long',
  INVALID_URL = 'invalid-url',
  MISSING_CODE = 'missing-code',
  INVALID_BASE64 = 'invalid-base64',
  INVALID_JSON = 'invalid-json',
  UNSUPPORTED_VERSION = 'unsupported-version',
  MISSING_FIELD = 'missing-field',
  RUNTIME_SCOPE = 'runtime-scope',
  INVALID_RELAY = 'invalid-relay'
}

export class PairingHostDescriptor {
  installationId: string = '';
  machineBinding?: string;
}

export class PairingOffer {
  version: number = PAIRING_OFFER_VERSION;
  endpoint: string = '';
  deviceToken: string = '';
  publicKeyB64: string = '';
  pairedDeviceId?: string;
  scope?: string;
  relay?: PairingRelay;
  hasRelay: boolean = false;
  hostDescriptor?: PairingHostDescriptor;
}

export class PairingOfferParseResult {
  offer: PairingOffer | null = null;
  error: PairingOfferError | null = null;

  static ok(offer: PairingOffer): PairingOfferParseResult {
    const result = new PairingOfferParseResult();
    result.offer = offer;
    return result;
  }

  static fail(error: PairingOfferError): PairingOfferParseResult {
    const result = new PairingOfferParseResult();
    result.error = error;
    return result;
  }
}

function asRecord(value: Object): Record<string, Object> | null {
  if (value === null || typeof value !== 'object' || Array.isArray(value)) {
    return null;
  }
  return value as Record<string, Object>;
}

function readNonEmptyString(record: Record<string, Object>, key: string): string | null {
  const value: Object = record[key];
  if (typeof value !== 'string') {
    return null;
  }
  const text: string = value as string;
  return text.length > 0 ? text : null;
}

function readOptionalString(record: Record<string, Object>, key: string): string | undefined {
  const value: Object = record[key];
  if (typeof value !== 'string') {
    return undefined;
  }
  const text: string = value as string;
  return text.length > 0 ? text : undefined;
}

function decodePercent(value: string): string {
  try {
    return decodeURIComponent(value);
  } catch (error) {
    return value;
  }
}

/** 从 orca://pair?code=...（或 #code）提取 code；非配对链接返回 null。 */
export function extractPairingCodeFromUrl(url: string): string | null {
  if (url.length > PAIRING_INPUT_MAX_CHARACTERS) {
    return null;
  }
  const trimmed: string = url.trim();
  const match: RegExpMatchArray | null = trimmed.match(/^orca:\/\/([^/?#]*)([^?#]*)?/i);
  if (match === null) {
    return null;
  }
  const host: string = (match[1] ?? '').toLowerCase();
  const pathname: string = match[2] ?? '';
  if (host !== 'pair' || (pathname !== '' && pathname !== '/')) {
    return null;
  }
  const rest: string = trimmed.slice(match[0].length);
  const queryIndex: number = rest.indexOf('?');
  if (queryIndex !== -1) {
    const afterQuery: string = rest.slice(queryIndex + 1);
    const hashIndex: number = afterQuery.indexOf('#');
    const query: string = hashIndex === -1 ? afterQuery : afterQuery.slice(0, hashIndex);
    const parts: string[] = query.split('&');
    for (let i = 0; i < parts.length; i++) {
      const part: string = parts[i];
      const eq: number = part.indexOf('=');
      if (eq < 0) {
        continue;
      }
      const key: string = decodePercent(part.slice(0, eq));
      if (key === 'code') {
        const value: string = decodePercent(part.slice(eq + 1));
        return value.length > 0 ? value : null;
      }
    }
  }
  const hashIndex2: number = rest.indexOf('#');
  if (hashIndex2 !== -1) {
    const hashValue: string = rest.slice(hashIndex2 + 1);
    return hashValue.length > 0 ? hashValue : null;
  }
  return null;
}

const BASE64URL_ALPHABET: string = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';

function base64CharValue(ch: string): number {
  return BASE64URL_ALPHABET.indexOf(ch);
}

/** base64url → bytes；非法字符/长度返回 null。允许缺省或部分 padding（与 Android 一致）。 */
export function base64UrlToBytes(input: string): number[] | null {
  if (input.length === 0 || input.length > PAIRING_CODE_MAX_CHARACTERS) {
    return null;
  }
  if (!/^[A-Za-z0-9+/_-]+={0,2}$/.test(input)) {
    return null;
  }
  let normalized: string = input.replace(/-/g, '+').replace(/_/g, '/');
  while (normalized.endsWith('=')) {
    normalized = normalized.slice(0, normalized.length - 1);
  }
  if (normalized.length % 4 === 1) {
    return null;
  }
  const output: number[] = [];
  let buffer: number = 0;
  let bits: number = 0;
  for (let i = 0; i < normalized.length; i++) {
    const value: number = base64CharValue(normalized.charAt(i));
    if (value < 0) {
      return null;
    }
    buffer = (buffer << 6) | value;
    bits += 6;
    if (bits >= 8) {
      bits -= 8;
      output.push((buffer >> bits) & 0xff);
    }
  }
  return output;
}

/** 纯 UTF-8 解码（offer 字段实际为 ASCII，但避免依赖设备 util）。 */
export function utf8BytesToString(bytes: number[]): string | null {
  let out: string = '';
  let i: number = 0;
  while (i < bytes.length) {
    const first: number = bytes[i];
    let codePoint: number = 0;
    let extra: number = 0;
    if (first < 0x80) {
      codePoint = first;
      extra = 0;
    } else if ((first & 0xe0) === 0xc0) {
      codePoint = first & 0x1f;
      extra = 1;
    } else if ((first & 0xf0) === 0xe0) {
      codePoint = first & 0x0f;
      extra = 2;
    } else if ((first & 0xf8) === 0xf0) {
      codePoint = first & 0x07;
      extra = 3;
    } else {
      return null;
    }
    if (i + extra >= bytes.length) {
      return null;
    }
    for (let j = 1; j <= extra; j++) {
      const next: number = bytes[i + j];
      if ((next & 0xc0) !== 0x80) {
        return null;
      }
      codePoint = (codePoint << 6) | (next & 0x3f);
    }
    if (codePoint <= 0xffff) {
      out += String.fromCharCode(codePoint);
    } else {
      const offset: number = codePoint - 0x10000;
      out += String.fromCharCode(0xd800 + (offset >> 10));
      out += String.fromCharCode(0xdc00 + (offset & 0x3ff));
    }
    i += extra + 1;
  }
  return out;
}

function parseHostDescriptor(value: Object): PairingHostDescriptor | undefined {
  const record: Record<string, Object> | null = asRecord(value);
  if (record === null) {
    return undefined;
  }
  const installationId: string | null = readNonEmptyString(record, 'installationId');
  if (installationId === null) {
    return undefined;
  }
  if (!/^[\da-f]{8}-[\da-f]{4}-4[\da-f]{3}-[89ab][\da-f]{3}-[\da-f]{12}$/.test(installationId)) {
    return undefined;
  }
  const descriptor = new PairingHostDescriptor();
  descriptor.installationId = installationId;
  const binding: string | undefined = readOptionalString(record, 'machineBinding');
  if (binding !== undefined && /^[A-Za-z0-9_-]{43}$/.test(binding)) {
    descriptor.machineBinding = binding;
  }
  return descriptor;
}

/** 校验已解析 JSON。hostDescriptor 读不懂时丢弃，不阻断配对（Android 语义）。 */
export function parsePairingOfferJson(json: string, now: number = Date.now()): PairingOfferParseResult {
  let parsed: Object;
  try {
    parsed = JSON.parse(json) as Object;
  } catch (error) {
    return PairingOfferParseResult.fail(PairingOfferError.INVALID_JSON);
  }
  const record: Record<string, Object> | null = asRecord(parsed);
  if (record === null) {
    return PairingOfferParseResult.fail(PairingOfferError.INVALID_JSON);
  }
  const versionValue: Object = record['v'];
  if (typeof versionValue !== 'number' || (versionValue as number) !== PAIRING_OFFER_VERSION) {
    return PairingOfferParseResult.fail(PairingOfferError.UNSUPPORTED_VERSION);
  }
  const endpoint: string | null = readNonEmptyString(record, 'endpoint');
  const token: string | null = readNonEmptyString(record, 'deviceToken');
  const publicKey: string | null = readNonEmptyString(record, 'publicKeyB64');
  if (endpoint === null || token === null || publicKey === null) {
    return PairingOfferParseResult.fail(PairingOfferError.MISSING_FIELD);
  }
  if (endpoint.length > PAIRING_ENDPOINT_MAX_CHARACTERS ||
    token.length > PAIRING_DEVICE_TOKEN_MAX_CHARACTERS ||
    publicKey.length > PAIRING_PUBLIC_KEY_MAX_CHARACTERS) {
    return PairingOfferParseResult.fail(PairingOfferError.TOO_LONG);
  }
  const scope: string | undefined = readOptionalString(record, 'scope');
  if (scope === 'runtime') {
    return PairingOfferParseResult.fail(PairingOfferError.RUNTIME_SCOPE);
  }
  const offer = new PairingOffer();
  offer.version = versionValue as number;
  offer.endpoint = endpoint;
  offer.deviceToken = token;
  offer.publicKeyB64 = publicKey;
  const pairedDeviceId: string | undefined = readOptionalString(record, 'pairedDeviceId');
  if (pairedDeviceId !== undefined && pairedDeviceId.length <= 128) {
    offer.pairedDeviceId = pairedDeviceId;
  }
  if (scope === 'mobile') {
    offer.scope = scope;
  }
  const relayValue: Object = record['relay'];
  if (relayValue !== undefined) {
    // Relay v1 只支持 mobile；runtime 已在上面拒绝。
    if (!isCanonical32ByteBase64(publicKey)) {
      return PairingOfferParseResult.fail(PairingOfferError.INVALID_RELAY);
    }
    const relay: PairingRelay | null = parsePairingRelay(relayValue, now);
    if (relay === null) {
      return PairingOfferParseResult.fail(PairingOfferError.INVALID_RELAY);
    }
    // relayHostId 必须由 pinned 公钥字节派生；不匹配的 offer 不得建立 Relay 路径。
    const derived: string | null = deriveRelayHostId(publicKey);
    if (derived === null || derived !== relay.relayHostId) {
      return PairingOfferParseResult.fail(PairingOfferError.INVALID_RELAY);
    }
    offer.relay = relay;
    offer.hasRelay = true;
  }
  const descriptor: PairingHostDescriptor | undefined = parseHostDescriptor(record['hostDescriptor']);
  if (descriptor !== undefined) {
    offer.hostDescriptor = descriptor;
  }
  return PairingOfferParseResult.ok(offer);
}

/** 输入可为完整 orca://pair 链接或裸 base64url code。 */
export function parsePairingCode(input: string, now: number = Date.now()): PairingOfferParseResult {
  if (input.length > PAIRING_INPUT_MAX_CHARACTERS) {
    return PairingOfferParseResult.fail(PairingOfferError.TOO_LONG);
  }
  const trimmed: string = input.trim();
  if (trimmed.length === 0) {
    return PairingOfferParseResult.fail(PairingOfferError.EMPTY);
  }
  let code: string = trimmed;
  if (/^orca:\/\//i.test(trimmed)) {
    const extracted: string | null = extractPairingCodeFromUrl(trimmed);
    if (extracted === null) {
      return PairingOfferParseResult.fail(PairingOfferError.MISSING_CODE);
    }
    code = extracted;
  }
  if (code.length > PAIRING_CODE_MAX_CHARACTERS) {
    return PairingOfferParseResult.fail(PairingOfferError.TOO_LONG);
  }
  const bytes: number[] | null = base64UrlToBytes(code);
  if (bytes === null) {
    return PairingOfferParseResult.fail(PairingOfferError.INVALID_BASE64);
  }
  const json: string | null = utf8BytesToString(bytes);
  if (json === null) {
    return PairingOfferParseResult.fail(PairingOfferError.INVALID_JSON);
  }
  return parsePairingOfferJson(json, now);
}

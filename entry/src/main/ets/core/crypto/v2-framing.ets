/**
 * E2EE v2 帧封装（secretbox + 计数器）。
 * 对照来源（只读）：orca `src/shared/remote-runtime/e2ee/mobile-e2ee-v2-framing.ts`。
 * 帧 = nonce(24) ‖ secretbox(header(42) ‖ payload)
 * header = sessionId(32) ‖ direction(1：0=手机→桌面，1=桌面→手机) ‖ payloadKind(1：0=text，1=binary) ‖ counter(uint64 大端)
 * nonce  = sessionId[0..12) ‖ 0x02(版本) ‖ direction ‖ payloadKind ‖ 0x00 ‖ counter(uint64 大端)
 * 每方向独立密钥与计数器；计数器从 0 起严格递增，接收端按 expectedCounter 校验。
 */
import { boxAfter, boxOpenAfter, SECRETBOX_OVERHEAD_LENGTH } from './nacl/Nacl';
import { bytesEqual, concatBytes, uint64Be } from './bytes';

export const V2_NONCE_LENGTH: number = 24;
export const V2_SESSION_ID_LENGTH: number = 32;
export const V2_HEADER_LENGTH: number = 42;
export const V2_FRAME_VERSION: number = 2;

export type MobileE2EEDirection = 'mobile-to-desktop' | 'desktop-to-mobile';
export type MobileE2EEPayloadKind = 'text' | 'binary';

export class SealFrameArgs {
  payload: Uint8Array = new Uint8Array(0);
  key: Uint8Array = new Uint8Array(32);
  sessionId: Uint8Array = new Uint8Array(32);
  direction: MobileE2EEDirection = 'mobile-to-desktop';
  payloadKind: MobileE2EEPayloadKind = 'text';
  counter: bigint = 0n;
}

export class OpenFrameArgs {
  frame: Uint8Array = new Uint8Array(0);
  key: Uint8Array = new Uint8Array(32);
  sessionId: Uint8Array = new Uint8Array(32);
  direction: MobileE2EEDirection = 'mobile-to-desktop';
  payloadKind: MobileE2EEPayloadKind = 'text';
  expectedCounter: bigint = 0n;
}

function directionByte(direction: MobileE2EEDirection): number {
  return direction === 'mobile-to-desktop' ? 0 : 1;
}

function payloadKindByte(kind: MobileE2EEPayloadKind): number {
  return kind === 'text' ? 0 : 1;
}

function validateInputs(key: Uint8Array, sessionId: Uint8Array, counter: bigint): void {
  if (key.length !== 32) {
    throw new Error(`Invalid E2EE v2 key length: ${key.length}`);
  }
  if (sessionId.length !== V2_SESSION_ID_LENGTH) {
    throw new Error(`Invalid E2EE v2 session ID length: ${sessionId.length}`);
  }
  if (counter < 0n || counter > 0xffffffffffffffffn) {
    throw new Error('Invalid E2EE v2 counter');
  }
}

function encodeHeader(args: SealFrameArgs): Uint8Array {
  const header = new Uint8Array(V2_HEADER_LENGTH);
  header.set(args.sessionId, 0);
  header[V2_SESSION_ID_LENGTH] = directionByte(args.direction);
  header[V2_SESSION_ID_LENGTH + 1] = payloadKindByte(args.payloadKind);
  header.set(uint64Be(args.counter), V2_SESSION_ID_LENGTH + 2);
  return header;
}

function encodeNonce(args: SealFrameArgs): Uint8Array {
  const nonce = new Uint8Array(V2_NONCE_LENGTH);
  nonce.set(args.sessionId.subarray(0, 12), 0);
  nonce[12] = V2_FRAME_VERSION;
  nonce[13] = directionByte(args.direction);
  nonce[14] = payloadKindByte(args.payloadKind);
  nonce[15] = 0;
  nonce.set(uint64Be(args.counter), 16);
  return nonce;
}

/** 封装一帧；计数器由调用方（会话）维护。 */
export function sealMobileE2EEV2Frame(args: SealFrameArgs): Uint8Array {
  validateInputs(args.key, args.sessionId, args.counter);
  const header = encodeHeader(args);
  const nonce = encodeNonce(args);
  const plaintext = concatBytes([header, args.payload]);
  const ciphertext = boxAfter(plaintext, nonce, args.key);
  return concatBytes([nonce, ciphertext]);
}

/** 解封一帧；认证失败、nonce/header/计数器不符返回 null。 */
export function openMobileE2EEV2Frame(args: OpenFrameArgs): Uint8Array | null {
  validateInputs(args.key, args.sessionId, args.expectedCounter);
  if (args.frame.length < V2_NONCE_LENGTH + SECRETBOX_OVERHEAD_LENGTH + V2_HEADER_LENGTH) {
    return null;
  }
  const nonce = encodeNonce({
    payload: new Uint8Array(0),
    key: args.key,
    sessionId: args.sessionId,
    direction: args.direction,
    payloadKind: args.payloadKind,
    counter: args.expectedCounter
  });
  if (!bytesEqual(args.frame.subarray(0, V2_NONCE_LENGTH), nonce)) {
    return null;
  }
  const plaintext = boxOpenAfter(args.frame.subarray(V2_NONCE_LENGTH), nonce, args.key);
  if (plaintext === null) {
    return null;
  }
  const expectedHeader = encodeHeader({
    payload: new Uint8Array(0),
    key: args.key,
    sessionId: args.sessionId,
    direction: args.direction,
    payloadKind: args.payloadKind,
    counter: args.expectedCounter
  });
  if (!bytesEqual(plaintext.subarray(0, V2_HEADER_LENGTH), expectedHeader)) {
    return null;
  }
  return plaintext.subarray(V2_HEADER_LENGTH);
}

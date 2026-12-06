/**
 * E2EE v2 握手 crypto 实现。
 * Ported from: src/shared/remote-runtime/e2ee/paired-e2ee-v2-client-session.ts、
 * mobile-e2ee-v2-contract.ts @ 2026-12-01
 * 改动说明：精确键集校验手写移植；使用 core/crypto 的 transcript/HKDF/framing。
 */
import { decodeCanonicalBase64, encodeBase64 } from '../crypto/b64';
import { bytesToUtf8, utf8ToBytes } from '../crypto/bytes';
import { E2eeKeyPair, deriveSharedKey, generateSessionKeyPair } from '../crypto/legacy-e2ee';
import { secureRandomBytes } from '../crypto/random';
import {
  MobileE2EEV2Context,
  MobileE2EEV2Hello,
  MobileE2EEV2Ready,
  encodeMobileE2EEV2Transcript
} from '../crypto/v2-transcript';
import {
  PairedE2EEV2KeySchedule,
  PairedE2EEV2KeyScheduleArgs,
  derivePairedE2EEV2KeySchedule
} from '../crypto/v2-key-schedule';
import {
  OpenFrameArgs,
  SealFrameArgs,
  openMobileE2EEV2Frame,
  sealMobileE2EEV2Frame
} from '../crypto/v2-framing';
import {
  AuthReply,
  AuthReplyKind,
  HandshakeCrypto,
  HandshakeFraming,
  ReadyVerdict
} from './handshake-types';

class V2AuthMessage {
  type: string = 'e2ee_auth';
  v: number = 2;
  transcriptHashB64: string = '';
  deviceToken: string = '';
}

class V2ReadyData {
  ready: MobileE2EEV2Ready = new MobileE2EEV2Ready();
  desktopPublicKey: Uint8Array = new Uint8Array(32);
  clientNonce: Uint8Array = new Uint8Array(32);
  desktopNonce: Uint8Array = new Uint8Array(32);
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

function readNumber(record: Record<string, Object>, key: string): number | null {
  const value: Object = record[key];
  return typeof value === 'number' ? value as number : null;
}

function hasExactKeys(record: Record<string, Object>, expected: string[]): boolean {
  const keys: string[] = Object.keys(record);
  if (keys.length !== expected.length) {
    return false;
  }
  for (let i = 0; i < keys.length; i++) {
    if (expected.indexOf(keys[i]) < 0) {
      return false;
    }
  }
  return true;
}

const RELAY_HOST_ID_PATTERN: RegExp = /^[A-Za-z0-9_-]{16}$/;

/** direct=四键（无 relayHostId）；relay=精确五键。 */
export function buildV2HelloContext(relayHostId: string | null): MobileE2EEV2Context {
  const context = new MobileE2EEV2Context();
  if (relayHostId === null) {
    context.transport = 'direct';
    return context;
  }
  context.transport = 'relay';
  context.relayHostId = relayHostId;
  return context;
}

/** ready.context 必须与 hello 的 transport/relayHostId 完全一致，且键集精确。 */
export function isValidV2ReadyContext(
  record: Record<string, Object>,
  relayHostId: string | null
): boolean {
  const baseValid: boolean =
    readString(record, 'protocol') === 'orca-mobile-e2ee' &&
    readString(record, 'initiator') === 'mobile' &&
    readString(record, 'responder') === 'desktop';
  if (!baseValid) {
    return false;
  }
  if (relayHostId === null) {
    return hasExactKeys(record, ['protocol', 'initiator', 'responder', 'transport']) &&
      readString(record, 'transport') === 'direct';
  }
  return hasExactKeys(record, ['protocol', 'initiator', 'responder', 'transport', 'relayHostId']) &&
    readString(record, 'transport') === 'relay' &&
    readString(record, 'relayHostId') === relayHostId;
}

function hasPayloadKinds(value: Object): boolean {
  if (!Array.isArray(value)) {
    return false;
  }
  const list: Object[] = value as Object[];
  return list.length === 2 && list[0] === 'text' && list[1] === 'binary';
}

function parseReadyData(
  hello: MobileE2EEV2Hello,
  parsed: Object
): V2ReadyData | null {
  const record: Record<string, Object> | null = asRecord(parsed);
  if (record === null) {
    return null;
  }
  if (!hasExactKeys(record, [
    'type', 'v', 'desktopPublicKeyB64', 'clientNonceB64', 'desktopNonceB64', 'selection', 'context'
  ])) {
    return null;
  }
  if (readString(record, 'type') !== 'e2ee_ready' || readNumber(record, 'v') !== 2) {
    return null;
  }
  const selection: Record<string, Object> | null = asRecord(record['selection']);
  if (selection === null || !hasExactKeys(selection, ['framing', 'payloadKinds'])) {
    return null;
  }
  if (readNumber(selection, 'framing') !== 2 || !hasPayloadKinds(selection['payloadKinds'])) {
    return null;
  }
  const context: Record<string, Object> | null = asRecord(record['context']);
  if (context === null) {
    return null;
  }
  let expectedRelayHostId: string | null = null;
  if (hello.context.transport === 'relay') {
    const helloRelayHostId: string | undefined = hello.context.relayHostId;
    if (helloRelayHostId === undefined || helloRelayHostId === null ||
      !RELAY_HOST_ID_PATTERN.test(helloRelayHostId)) {
      return null;
    }
    expectedRelayHostId = helloRelayHostId;
  } else if (hello.context.transport !== 'direct') {
    return null;
  }
  if (!isValidV2ReadyContext(context, expectedRelayHostId)) {
    return null;
  }
  const clientNonceB64: string | null = readString(record, 'clientNonceB64');
  if (clientNonceB64 === null || clientNonceB64 !== hello.clientNonceB64) {
    return null;
  }
  const desktopPublicKeyB64: string | null = readString(record, 'desktopPublicKeyB64');
  const desktopNonceB64: string | null = readString(record, 'desktopNonceB64');
  if (desktopPublicKeyB64 === null || desktopNonceB64 === null) {
    return null;
  }
  const desktopPublicKey: Uint8Array | null = decodeCanonicalBase64(desktopPublicKeyB64);
  const clientNonce: Uint8Array | null = decodeCanonicalBase64(clientNonceB64);
  const desktopNonce: Uint8Array | null = decodeCanonicalBase64(desktopNonceB64);
  if (
    desktopPublicKey === null || desktopPublicKey.length !== 32 ||
    clientNonce === null || clientNonce.length !== 32 ||
    desktopNonce === null || desktopNonce.length !== 32
  ) {
    return null;
  }

  const data = new V2ReadyData();
  const ready = new MobileE2EEV2Ready();
  ready.desktopPublicKeyB64 = desktopPublicKeyB64;
  ready.clientNonceB64 = clientNonceB64;
  ready.desktopNonceB64 = desktopNonceB64;
  ready.selection.framing = 2;
  ready.selection.payloadKinds = ['text', 'binary'];
  ready.context = buildV2HelloContext(expectedRelayHostId);
  data.ready = ready;
  data.desktopPublicKey = desktopPublicKey;
  data.clientNonce = clientNonce;
  data.desktopNonce = desktopNonce;
  return data;
}

function bytesEqual(left: Uint8Array, right: Uint8Array): boolean {
  if (left.length !== right.length) {
    return false;
  }
  let difference: number = 0;
  for (let i = 0; i < left.length; i++) {
    difference |= left[i] ^ right[i];
  }
  return difference === 0;
}

export class V2HandshakeCrypto implements HandshakeCrypto {
  private hostPublicKeyB64: string;
  private deviceToken: string;
  private relayHostId: string | null;
  private pinnedHostPublicKey: Uint8Array;
  private clientSecretKey: Uint8Array | null = null;
  private clientPublicKey: Uint8Array | null = null;
  private clientNonce: Uint8Array | null = null;
  private hello: MobileE2EEV2Hello | null = null;
  private schedule: PairedE2EEV2KeySchedule | null = null;
  private transcriptHashB64Value: string | null = null;
  private outboundCounter: bigint = 0n;
  private inboundCounter: bigint = 0n;
  private lastReadyError: string = '';

  constructor(hostPublicKeyB64: string, deviceToken: string, relayHostId: string | null = null) {
    if (relayHostId !== null && !RELAY_HOST_ID_PATTERN.test(relayHostId)) {
      throw new Error('Invalid relay host id');
    }
    this.hostPublicKeyB64 = hostPublicKeyB64;
    this.deviceToken = deviceToken;
    this.relayHostId = relayHostId;
    const pinned: Uint8Array | null = decodeCanonicalBase64(hostPublicKeyB64);
    if (pinned === null || pinned.length !== 32) {
      throw new Error('Invalid pinned host public key');
    }
    this.pinnedHostPublicKey = pinned;
  }

  framing(): HandshakeFraming {
    return HandshakeFraming.V2;
  }

  async start(): Promise<string> {
    const pair: E2eeKeyPair = await generateSessionKeyPair();
    const clientNonce: Uint8Array = await secureRandomBytes(32);
    const hello = new MobileE2EEV2Hello();
    hello.clientPublicKeyB64 = encodeBase64(pair.publicKey);
    hello.clientNonceB64 = encodeBase64(clientNonce);
    hello.context = buildV2HelloContext(this.relayHostId);
    this.clientSecretKey = pair.secretKey;
    this.clientPublicKey = pair.publicKey;
    this.clientNonce = clientNonce;
    this.hello = hello;
    return JSON.stringify(hello);
  }

  async acceptReadyText(frame: string): Promise<ReadyVerdict> {
    this.lastReadyError = '';
    const hello: MobileE2EEV2Hello | null = this.hello;
    const clientSecretKey: Uint8Array | null = this.clientSecretKey;
    const clientPublicKey: Uint8Array | null = this.clientPublicKey;
    const clientNonce: Uint8Array | null = this.clientNonce;
    if (hello === null || clientSecretKey === null || clientPublicKey === null || clientNonce === null) {
      this.lastReadyError = 'handshake not started';
      return ReadyVerdict.UNEXPECTED;
    }
    const parsed: Object | null = parseJson(frame);
    if (parsed === null) {
      this.lastReadyError = 'invalid json';
      return ReadyVerdict.INVALID;
    }
    const data: V2ReadyData | null = parseReadyData(hello, parsed);
    if (data === null) {
      this.lastReadyError = 'ready validation failed';
      return ReadyVerdict.UNEXPECTED;
    }
    if (!bytesEqual(data.desktopPublicKey, this.pinnedHostPublicKey)) {
      this.lastReadyError = 'pinned key mismatch';
      return ReadyVerdict.UNEXPECTED;
    }
    try {
      const transcript: Uint8Array = encodeMobileE2EEV2Transcript(
        hello, data.ready, clientPublicKey, data.desktopPublicKey, clientNonce, data.desktopNonce
      );
      const args = new PairedE2EEV2KeyScheduleArgs();
      args.sharedSecret = deriveSharedKey(clientSecretKey, data.desktopPublicKey);
      args.transcript = transcript;
      args.clientNonce = clientNonce;
      args.desktopNonce = data.desktopNonce;
      const schedule: PairedE2EEV2KeySchedule = await derivePairedE2EEV2KeySchedule(args);
      this.schedule = schedule;
      this.transcriptHashB64Value = encodeBase64(schedule.transcriptHash);
      return ReadyVerdict.ACCEPTED;
    } catch (error) {
      const err: Error = error as Error;
      this.lastReadyError = 'key schedule failed: ' + err.message + ' @ ' +
        (err.stack === undefined ? '' : err.stack.substring(0, 400));
      return ReadyVerdict.UNEXPECTED;
    }
  }

  /** 最近一次 ready 拒绝原因（诊断用，不含秘密）。 */
  getLastReadyError(): string {
    return this.lastReadyError;
  }

  transcriptHashB64(): string | null {
    return this.transcriptHashB64Value;
  }

  async sealAuth(): Promise<string> {
    const transcriptHash: string | null = this.transcriptHashB64Value;
    if (transcriptHash === null) {
      throw new Error('E2EE v2 ready has not been accepted');
    }
    const auth = new V2AuthMessage();
    auth.transcriptHashB64 = transcriptHash;
    auth.deviceToken = this.deviceToken;
    return this.sealTextFrame(JSON.stringify(auth));
  }

  async sealText(plaintext: string): Promise<string> {
    return this.sealTextFrame(plaintext);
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
    const transcriptHash: string | null = this.transcriptHashB64Value;
    const authenticated: boolean =
      transcriptHash !== null &&
      hasExactKeys(record, ['type', 'v', 'transcriptHashB64']) &&
      readString(record, 'type') === 'e2ee_authenticated' &&
      readNumber(record, 'v') === 2 &&
      readString(record, 'transcriptHashB64') === transcriptHash;
    if (authenticated) {
      reply.kind = AuthReplyKind.AUTHENTICATED;
      return reply;
    }
    reply.kind = AuthReplyKind.REJECTED;
    reply.type = readString(record, 'type');
    const errorRecord: Record<string, Object> | null = asRecord(record['error']);
    if (errorRecord !== null) {
      reply.errorCode = readString(errorRecord, 'code');
      reply.errorDeviceId = readString(errorRecord, 'deviceId');
    }
    return reply;
  }

  openText(frame: string): string | null {
    const bytes: Uint8Array | null = decodeCanonicalBase64(frame);
    if (bytes === null) {
      return null;
    }
    const plaintext: Uint8Array | null = this.openFrame(bytes, 'text');
    return plaintext === null ? null : bytesToUtf8(plaintext);
  }

  openBinary(frame: Uint8Array): Uint8Array | null {
    return this.openFrame(frame, 'binary');
  }

  private sealTextFrame(plaintext: string): string {
    const schedule: PairedE2EEV2KeySchedule | null = this.schedule;
    if (schedule === null) {
      throw new Error('E2EE v2 ready has not been accepted');
    }
    const args = new SealFrameArgs();
    args.payload = utf8ToBytes(plaintext);
    args.key = schedule.mobileToDesktopKey;
    args.sessionId = schedule.sessionId;
    args.direction = 'mobile-to-desktop';
    args.payloadKind = 'text';
    args.counter = this.outboundCounter;
    const frame: Uint8Array = sealMobileE2EEV2Frame(args);
    this.outboundCounter += 1n;
    return encodeBase64(frame);
  }

  private openFrame(frame: Uint8Array, kind: 'text' | 'binary'): Uint8Array | null {
    const schedule: PairedE2EEV2KeySchedule | null = this.schedule;
    if (schedule === null) {
      return null;
    }
    const args = new OpenFrameArgs();
    args.frame = frame;
    args.key = schedule.desktopToMobileKey;
    args.sessionId = schedule.sessionId;
    args.direction = 'desktop-to-mobile';
    args.payloadKind = kind;
    args.expectedCounter = this.inboundCounter;
    const plaintext: Uint8Array | null = openMobileE2EEV2Frame(args);
    if (plaintext !== null) {
      this.inboundCounter += 1n;
    }
    return plaintext;
  }
}

/**
 * v2 握手真实 crypto 自检（设备侧，模拟桌面端）。
 * 不连接网络；用 core/crypto 生成桌面密钥并构造 ready/auth ack，验证 V2HandshakeCrypto 的
 * ready 精确校验、transcript/HKDF、auth 密封与回执分类、错误路径。
 * 这不是 v2 端到端；真实桌面 v2 由 M1-03 验收。
 */
import { decodeCanonicalBase64, encodeBase64 } from '../../crypto/b64';
import { bytesToUtf8, utf8ToBytes } from '../../crypto/bytes';
import { E2eeKeyPair, deriveSharedKey, generateSessionKeyPair } from '../../crypto/legacy-e2ee';
import { secureRandomBytes } from '../../crypto/random';
import {
  MobileE2EEV2Context,
  MobileE2EEV2Hello,
  MobileE2EEV2Ready,
  encodeMobileE2EEV2Transcript
} from '../../crypto/v2-transcript';
import {
  PairedE2EEV2KeySchedule,
  PairedE2EEV2KeyScheduleArgs,
  derivePairedE2EEV2KeySchedule
} from '../../crypto/v2-key-schedule';
import {
  OpenFrameArgs,
  SealFrameArgs,
  openMobileE2EEV2Frame,
  sealMobileE2EEV2Frame
} from '../../crypto/v2-framing';
import { AuthReplyKind, ReadyVerdict } from '../handshake-types';
import { V2HandshakeCrypto } from '../v2-handshake';

class V2AuthenticatedReply {
  type: string = 'e2ee_authenticated';
  v: number = 2;
  transcriptHashB64: string = '';
}

export class V2SelfTestResult {
  readyAccepted: boolean = false;
  authFrameValid: boolean = false;
  authReplyAccepted: boolean = false;
  dataRoundtrip: boolean = false;
  wrongReadyRejected: boolean = false;
  wrongTranscriptRejected: boolean = false;
  detail: string = '';
}

function directContext(): MobileE2EEV2Context {
  const context = new MobileE2EEV2Context();
  context.transport = 'direct';
  return context;
}

function parseRecord(text: string): Record<string, Object> | null {
  try {
    const parsed: Object = JSON.parse(text) as Object;
    if (parsed === null || typeof parsed !== 'object' || Array.isArray(parsed)) {
      return null;
    }
    return parsed as Record<string, Object>;
  } catch (error) {
    return null;
  }
}

function readString(record: Record<string, Object>, key: string): string {
  const value: Object = record[key];
  return typeof value === 'string' ? value as string : '';
}

export async function runV2HandshakeSelfTest(deviceToken: string): Promise<V2SelfTestResult> {
  const result = new V2SelfTestResult();
  try {
    const desktop: E2eeKeyPair = await generateSessionKeyPair();
    const crypto = new V2HandshakeCrypto(encodeBase64(desktop.publicKey), deviceToken);

    const helloText: string = await crypto.start();
    const helloRecord: Record<string, Object> | null = parseRecord(helloText);
    if (helloRecord === null) {
      result.detail = 'hello parse failed';
      return result;
    }
    const clientPublicKeyB64: string = readString(helloRecord, 'clientPublicKeyB64');
    const clientNonceB64: string = readString(helloRecord, 'clientNonceB64');
    const clientPublicKey: Uint8Array | null = decodeCanonicalBase64(clientPublicKeyB64);
    const clientNonce: Uint8Array | null = decodeCanonicalBase64(clientNonceB64);
    if (clientPublicKey === null || clientNonce === null) {
      result.detail = 'hello key decode failed';
      return result;
    }

    const desktopNonce: Uint8Array = await secureRandomBytes(32);
    const helloObj = new MobileE2EEV2Hello();
    helloObj.clientPublicKeyB64 = clientPublicKeyB64;
    helloObj.clientNonceB64 = clientNonceB64;
    helloObj.context = directContext();

    const readyObj = new MobileE2EEV2Ready();
    readyObj.desktopPublicKeyB64 = encodeBase64(desktop.publicKey);
    readyObj.clientNonceB64 = clientNonceB64;
    readyObj.desktopNonceB64 = encodeBase64(desktopNonce);
    readyObj.context = directContext();

    result.readyAccepted = (await crypto.acceptReadyText(JSON.stringify(readyObj))) === ReadyVerdict.ACCEPTED;
    if (!result.readyAccepted) {
      result.detail = 'v2 ready rejected: ' + crypto.getLastReadyError();
      return result;
    }

    const transcript: Uint8Array = encodeMobileE2EEV2Transcript(
      helloObj, readyObj, clientPublicKey, desktop.publicKey, clientNonce, desktopNonce
    );
    const args = new PairedE2EEV2KeyScheduleArgs();
    args.sharedSecret = deriveSharedKey(desktop.secretKey, clientPublicKey);
    args.transcript = transcript;
    args.clientNonce = clientNonce;
    args.desktopNonce = desktopNonce;
    const schedule: PairedE2EEV2KeySchedule = await derivePairedE2EEV2KeySchedule(args);
    const expectedTranscriptHashB64: string = encodeBase64(schedule.transcriptHash);

    const authFrameB64: string = await crypto.sealAuth();
    const authBytes: Uint8Array | null = decodeCanonicalBase64(authFrameB64);
    if (authBytes === null) {
      result.detail = 'auth frame not canonical base64';
      return result;
    }
    const authOpenArgs = new OpenFrameArgs();
    authOpenArgs.frame = authBytes;
    authOpenArgs.key = schedule.mobileToDesktopKey;
    authOpenArgs.sessionId = schedule.sessionId;
    authOpenArgs.direction = 'mobile-to-desktop';
    authOpenArgs.payloadKind = 'text';
    authOpenArgs.expectedCounter = 0n;
    const authPlaintext: Uint8Array | null = openMobileE2EEV2Frame(authOpenArgs);
    if (authPlaintext !== null) {
      const authRecord: Record<string, Object> | null = parseRecord(bytesToUtf8(authPlaintext));
      result.authFrameValid = authRecord !== null &&
        readString(authRecord, 'type') === 'e2ee_auth' &&
        readString(authRecord, 'transcriptHashB64') === expectedTranscriptHashB64 &&
        readString(authRecord, 'deviceToken') === deviceToken;
    }

    const ack = new V2AuthenticatedReply();
    ack.transcriptHashB64 = expectedTranscriptHashB64;
    result.authReplyAccepted =
      crypto.classifyAuthReply(JSON.stringify(ack)).kind === AuthReplyKind.AUTHENTICATED;

    const wrongAck = new V2AuthenticatedReply();
    wrongAck.transcriptHashB64 = encodeBase64(new Uint8Array(32));
    result.wrongTranscriptRejected =
      crypto.classifyAuthReply(JSON.stringify(wrongAck)).kind === AuthReplyKind.REJECTED;

    // READY 后业务文本必须由握手通道密封；以桌面方向密钥解出并核对。
    const dataText: string = '{"id":"self-test"}';
    const sealedDataB64: string = await crypto.sealText(dataText);
    const sealedData: Uint8Array | null = decodeCanonicalBase64(sealedDataB64);
    if (sealedData !== null) {
      const dataArgs = new OpenFrameArgs();
      dataArgs.frame = sealedData;
      dataArgs.key = schedule.mobileToDesktopKey;
      dataArgs.sessionId = schedule.sessionId;
      dataArgs.direction = 'mobile-to-desktop';
      dataArgs.payloadKind = 'text';
      dataArgs.expectedCounter = 1n;
      const opened: Uint8Array | null = openMobileE2EEV2Frame(dataArgs);
      result.dataRoundtrip = opened !== null && bytesToUtf8(opened) === dataText;
    }

    // 负向：clientNonce 回显不匹配的 ready 必须拒绝。
    const negative = new V2HandshakeCrypto(encodeBase64(desktop.publicKey), deviceToken);
    await negative.start();
    const wrongNonce: Uint8Array = await secureRandomBytes(32);
    const wrongReady = new MobileE2EEV2Ready();
    wrongReady.desktopPublicKeyB64 = encodeBase64(desktop.publicKey);
    wrongReady.clientNonceB64 = encodeBase64(wrongNonce);
    wrongReady.desktopNonceB64 = encodeBase64(await secureRandomBytes(32));
    wrongReady.context = directContext();
    result.wrongReadyRejected =
      (await negative.acceptReadyText(JSON.stringify(wrongReady))) === ReadyVerdict.UNEXPECTED;

    if (!result.authFrameValid) {
      result.detail = 'auth frame invalid';
    } else if (!result.authReplyAccepted) {
      result.detail = 'auth reply not accepted';
    } else if (!result.dataRoundtrip) {
      result.detail = 'data frame roundtrip failed';
    } else if (!result.wrongReadyRejected) {
      result.detail = 'wrong ready was accepted';
    } else if (!result.wrongTranscriptRejected) {
      result.detail = 'wrong transcript ack was accepted';
    }
    return result;
  } catch (error) {
    result.detail = (error as Error).message;
    return result;
  }
}

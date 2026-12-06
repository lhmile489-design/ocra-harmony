import { describe, it, expect } from '@ohos/hypium';
import { boxAfter, boxBefore, boxOpenAfter, scalarmult, secretbox } from '../../../main/ets/core/crypto/nacl/Nacl';
import { decodeCanonicalBase64, encodeBase64 } from '../../../main/ets/core/crypto/b64';
import { bytesToHex, bytesToUtf8, hexToBytes, utf8ToBytes } from '../../../main/ets/core/crypto/bytes';
import { generateSessionKeyPair, deriveSharedKey, openLegacyText, sealLegacyText } from '../../../main/ets/core/crypto/legacy-e2ee';
import { MobileE2EEV2Hello, MobileE2EEV2Ready, encodeMobileE2EEV2Transcript } from '../../../main/ets/core/crypto/v2-transcript';
import { PairedE2EEV2KeyScheduleArgs, derivePairedE2EEV2KeySchedule } from '../../../main/ets/core/crypto/v2-key-schedule';
import { OpenFrameArgs, SealFrameArgs, openMobileE2EEV2Frame, sealMobileE2EEV2Frame } from '../../../main/ets/core/crypto/v2-framing';
import { LEGACY_BOX_VECTOR, LEGACY_SECRETBOX_VECTOR, V2_KEY_SCHEDULE_VECTOR } from '../../../main/ets/core/crypto/vectors/LegacyVectors';

/**
 * M0-04 设备测试（hypium / ohosTest）。
 * 需要 signed 测试 HAP（hvigorw onDeviceTest）；签名就绪前执行被阻塞（见 PLAN-M0 第 10 节）。
 * 覆盖：legacy 向量（设备侧重跑，验证系统运行时一致性）、v2 transcript + HKDF 派生、v2 framing、64 KB 性能。
 */

function repeatBytes(length: number, value: number): Uint8Array {
  const bytes = new Uint8Array(length);
  bytes.fill(value);
  return bytes;
}

function buildHello(): MobileE2EEV2Hello {
  const hello = new MobileE2EEV2Hello();
  hello.clientPublicKeyB64 = encodeBase64(repeatBytes(32, 1));
  hello.clientNonceB64 = encodeBase64(repeatBytes(32, 2));
  hello.context.transport = 'relay';
  hello.context.relayHostId = 'AbCdEf0123_-xyZ9';
  return hello;
}

function buildReady(hello: MobileE2EEV2Hello): MobileE2EEV2Ready {
  const ready = new MobileE2EEV2Ready();
  ready.desktopPublicKeyB64 = encodeBase64(repeatBytes(32, 3));
  ready.clientNonceB64 = hello.clientNonceB64;
  ready.desktopNonceB64 = encodeBase64(repeatBytes(32, 4));
  ready.context.transport = 'relay';
  ready.context.relayHostId = 'AbCdEf0123_-xyZ9';
  return ready;
}

export default function cryptoDeviceTest() {
  describe('cryptoDevice', () => {
    it('legacy-vectors-on-device', 0, () => {
      const clientSk = hexToBytes(LEGACY_BOX_VECTOR.clientSecretKeyHex);
      const basepoint = new Uint8Array(32);
      basepoint[0] = 9;
      const clientPk = new Uint8Array(32);
      scalarmult(clientPk, clientSk, basepoint);
      expect(bytesToHex(clientPk)).assertEqual(LEGACY_BOX_VECTOR.clientPublicKeyHex);

      const sharedKey = boxBefore(hexToBytes(LEGACY_BOX_VECTOR.serverPublicKeyHex), clientSk);
      expect(bytesToHex(sharedKey)).assertEqual(LEGACY_BOX_VECTOR.sharedKeyHex);

      const nonce = hexToBytes(LEGACY_BOX_VECTOR.nonceHex);
      const cipher = boxAfter(utf8ToBytes(LEGACY_BOX_VECTOR.plaintextUtf8), nonce, sharedKey);
      expect(bytesToHex(cipher)).assertEqual(LEGACY_BOX_VECTOR.ciphertextHex);
      const opened = boxOpenAfter(cipher, nonce, sharedKey);
      expect(opened === null ? 'null' : bytesToUtf8(opened)).assertEqual(LEGACY_BOX_VECTOR.plaintextUtf8);

      const sealed = secretbox(utf8ToBytes(LEGACY_SECRETBOX_VECTOR.plaintextUtf8),
        hexToBytes(LEGACY_SECRETBOX_VECTOR.nonceHex), hexToBytes(LEGACY_SECRETBOX_VECTOR.keyHex));
      expect(bytesToHex(sealed)).assertEqual(LEGACY_SECRETBOX_VECTOR.sealedHex);
    });

    it('legacy-e2e-roundtrip-on-device', 0, async () => {
      const alice = await generateSessionKeyPair();
      const bob = await generateSessionKeyPair();
      const shared = deriveSharedKey(alice.secretKey, bob.publicKey);
      expect(bytesToHex(shared)).assertEqual(bytesToHex(deriveSharedKey(bob.secretKey, alice.publicKey)));
      const frame = await sealLegacyText('设备往返-测试', shared);
      expect(openLegacyText(frame, shared)).assertEqual('设备往返-测试');
    });

    it('v2-transcript-and-key-schedule', 0, async () => {
      const hello = buildHello();
      const ready = buildReady(hello);
      const transcript = encodeMobileE2EEV2Transcript(
        hello, ready, repeatBytes(32, 1), repeatBytes(32, 3), repeatBytes(32, 2), repeatBytes(32, 4)
      );
      expect(transcript.length).assertEqual(V2_KEY_SCHEDULE_VECTOR.transcriptLength);

      const args = new PairedE2EEV2KeyScheduleArgs();
      args.sharedSecret = repeatBytes(32, 5);
      args.transcript = transcript;
      args.clientNonce = repeatBytes(32, 2);
      args.desktopNonce = repeatBytes(32, 4);
      const schedule = await derivePairedE2EEV2KeySchedule(args);
      expect(bytesToHex(schedule.transcriptHash)).assertEqual(V2_KEY_SCHEDULE_VECTOR.transcriptHashHex);
      expect(bytesToHex(schedule.mobileToDesktopKey)).assertEqual(V2_KEY_SCHEDULE_VECTOR.mobileToDesktopKeyHex);
      expect(bytesToHex(schedule.desktopToMobileKey)).assertEqual(V2_KEY_SCHEDULE_VECTOR.desktopToMobileKeyHex);
      expect(bytesToHex(schedule.sessionId)).assertEqual(V2_KEY_SCHEDULE_VECTOR.sessionIdHex);
    });

    it('v2-framing-roundtrip-tamper', 0, () => {
      const sealArgs = new SealFrameArgs();
      sealArgs.payload = utf8ToBytes('v2 frame');
      sealArgs.key = repeatBytes(32, 0x11);
      sealArgs.sessionId = repeatBytes(32, 0x22);
      sealArgs.counter = 7n;
      const frame = sealMobileE2EEV2Frame(sealArgs);
      const openArgs = new OpenFrameArgs();
      openArgs.frame = frame;
      openArgs.key = sealArgs.key;
      openArgs.sessionId = sealArgs.sessionId;
      openArgs.expectedCounter = 7n;
      const opened = openMobileE2EEV2Frame(openArgs);
      expect(opened === null ? 'null' : bytesToUtf8(opened)).assertEqual('v2 frame');

      const tampered = new Uint8Array(frame);
      tampered[30] ^= 0xff;
      const tamperedArgs = new OpenFrameArgs();
      tamperedArgs.frame = tampered;
      tamperedArgs.key = sealArgs.key;
      tamperedArgs.sessionId = sealArgs.sessionId;
      tamperedArgs.expectedCounter = 7n;
      expect(openMobileE2EEV2Frame(tamperedArgs) === null).assertTrue();
    });

    it('canonical-base64-on-device', 0, () => {
      const encoded = encodeBase64(utf8ToBytes('Hello, Orca!'));
      const decoded = decodeCanonicalBase64(encoded);
      expect(decoded === null ? 'null' : bytesToUtf8(decoded)).assertEqual('Hello, Orca!');
      expect(decodeCanonicalBase64('SGVsbG8') === null).assertTrue();
      expect(decodeCanonicalBase64('SGVs bG8=') === null).assertTrue();
    });

    it('perf-64kb-box', 0, () => {
      const key = repeatBytes(32, 0x42);
      const nonce = repeatBytes(24, 0x24);
      const message = new Uint8Array(65536);
      for (let i = 0; i < message.length; i++) {
        message[i] = i & 0xff;
      }
      const encStart = Date.now();
      const cipher = boxAfter(message, nonce, key);
      const encMs = Date.now() - encStart;
      const decStart = Date.now();
      const opened = boxOpenAfter(cipher, nonce, key);
      const decMs = Date.now() - decStart;
      console.info(`[cryptoDevice] 64KB box.after=${encMs}ms box.open.after=${decMs}ms`);
      expect(opened !== null && opened.length === message.length).assertTrue();
    });
  });
}

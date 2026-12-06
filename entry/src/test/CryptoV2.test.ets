import { describe, it, expect } from '@ohos/hypium';
import { bytesToHex } from '../main/ets/core/crypto/bytes';
import {
  OpenFrameArgs,
  SealFrameArgs,
  openMobileE2EEV2Frame,
  sealMobileE2EEV2Frame
} from '../main/ets/core/crypto/v2-framing';

// 本地单测运行时不提供 util（TextEncoder/Base64Helper 返回空值），
// 本文件只测不依赖 util 的 v2 framing；transcript/key schedule 的向量在 ohosTest 设备测试。

function repeatedBytes(length: number, value: number): Uint8Array {
  const bytes = new Uint8Array(length);
  bytes.fill(value);
  return bytes;
}

function asciiToBytes(text: string): Uint8Array {
  const bytes = new Uint8Array(text.length);
  for (let i = 0; i < text.length; i++) {
    bytes[i] = text.charCodeAt(i) & 0x7f;
  }
  return bytes;
}

export default function cryptoV2Test() {
  describe('cryptoV2', () => {
    it('framing-seal-open-roundtrip-m2d-text', 0, () => {
      const args = new SealFrameArgs();
      args.payload = asciiToBytes('hello frame');
      args.key = repeatedBytes(32, 0x11);
      args.sessionId = repeatedBytes(32, 0x22);
      args.direction = 'mobile-to-desktop';
      args.payloadKind = 'text';
      args.counter = 0n;
      const frame = sealMobileE2EEV2Frame(args);
      // 布局：nonce(24) + secretbox(16 MAC + 42 header + payload)
      expect(frame.length).assertEqual(24 + 16 + 42 + args.payload.length);
      expect(frame[12]).assertEqual(2);
      expect(frame[13]).assertEqual(0);
      expect(frame[14]).assertEqual(0);

      const openArgs = new OpenFrameArgs();
      openArgs.frame = frame;
      openArgs.key = args.key;
      openArgs.sessionId = args.sessionId;
      openArgs.direction = 'mobile-to-desktop';
      openArgs.payloadKind = 'text';
      openArgs.expectedCounter = 0n;
      const opened = openMobileE2EEV2Frame(openArgs);
      expect(opened === null ? 'null' : bytesToHex(opened)).assertEqual(bytesToHex(args.payload));
    });

    it('framing-roundtrip-d2m-binary-counter42', 0, () => {
      const args = new SealFrameArgs();
      args.payload = repeatedBytes(16, 0x7f);
      args.key = repeatedBytes(32, 0x33);
      args.sessionId = repeatedBytes(32, 0x44);
      args.direction = 'desktop-to-mobile';
      args.payloadKind = 'binary';
      args.counter = 42n;
      const frame = sealMobileE2EEV2Frame(args);
      expect(frame[13]).assertEqual(1);
      expect(frame[14]).assertEqual(1);

      const openArgs = new OpenFrameArgs();
      openArgs.frame = frame;
      openArgs.key = args.key;
      openArgs.sessionId = args.sessionId;
      openArgs.direction = 'desktop-to-mobile';
      openArgs.payloadKind = 'binary';
      openArgs.expectedCounter = 42n;
      const opened = openMobileE2EEV2Frame(openArgs);
      expect(opened === null ? 'null' : bytesToHex(opened)).assertEqual(bytesToHex(args.payload));
    });

    it('framing-tamper-rejected', 0, () => {
      const args = new SealFrameArgs();
      args.payload = asciiToBytes('tamper');
      args.key = repeatedBytes(32, 0x55);
      args.sessionId = repeatedBytes(32, 0x66);
      args.counter = 1n;
      const frame = sealMobileE2EEV2Frame(args);
      frame[30] ^= 0xff;
      const openArgs = new OpenFrameArgs();
      openArgs.frame = frame;
      openArgs.key = args.key;
      openArgs.sessionId = args.sessionId;
      openArgs.expectedCounter = 1n;
      expect(openMobileE2EEV2Frame(openArgs) === null).assertTrue();
    });

    it('framing-wrong-counter-rejected', 0, () => {
      const args = new SealFrameArgs();
      args.payload = asciiToBytes('counter');
      args.key = repeatedBytes(32, 0x77);
      args.sessionId = repeatedBytes(32, 0x88);
      args.counter = 5n;
      const frame = sealMobileE2EEV2Frame(args);
      const openArgs = new OpenFrameArgs();
      openArgs.frame = frame;
      openArgs.key = args.key;
      openArgs.sessionId = args.sessionId;
      openArgs.expectedCounter = 6n;
      expect(openMobileE2EEV2Frame(openArgs) === null).assertTrue();
    });

    it('framing-wrong-session-rejected', 0, () => {
      const args = new SealFrameArgs();
      args.payload = asciiToBytes('session');
      args.key = repeatedBytes(32, 0x99);
      args.sessionId = repeatedBytes(32, 0xaa);
      const frame = sealMobileE2EEV2Frame(args);
      const openArgs = new OpenFrameArgs();
      openArgs.frame = frame;
      openArgs.key = args.key;
      openArgs.sessionId = repeatedBytes(32, 0xab);
      expect(openMobileE2EEV2Frame(openArgs) === null).assertTrue();
    });

    it('framing-wrong-direction-or-kind-rejected', 0, () => {
      const args = new SealFrameArgs();
      args.payload = asciiToBytes('direction');
      args.key = repeatedBytes(32, 0xcc);
      args.sessionId = repeatedBytes(32, 0xdd);
      const frame = sealMobileE2EEV2Frame(args);
      const wrongDirection = new OpenFrameArgs();
      wrongDirection.frame = frame;
      wrongDirection.key = args.key;
      wrongDirection.sessionId = args.sessionId;
      wrongDirection.direction = 'desktop-to-mobile';
      expect(openMobileE2EEV2Frame(wrongDirection) === null).assertTrue();

      const wrongKind = new OpenFrameArgs();
      wrongKind.frame = frame;
      wrongKind.key = args.key;
      wrongKind.sessionId = args.sessionId;
      wrongKind.payloadKind = 'binary';
      expect(openMobileE2EEV2Frame(wrongKind) === null).assertTrue();
    });
  });
}

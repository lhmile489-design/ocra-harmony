import { hilog } from '@kit.PerformanceAnalysisKit';
import { boxAfter, boxBefore, boxOpenAfter, scalarmult, secretbox } from '../core/crypto/nacl/Nacl';
import { decodeCanonicalBase64, encodeBase64 } from '../core/crypto/b64';
import { bytesToHex, bytesToUtf8, hexToBytes, utf8ToBytes } from '../core/crypto/bytes';
import { generateSessionKeyPair, deriveSharedKey, openLegacyText, sealLegacyText } from '../core/crypto/legacy-e2ee';
import { MobileE2EEV2Hello, MobileE2EEV2Ready, encodeMobileE2EEV2Transcript } from '../core/crypto/v2-transcript';
import { PairedE2EEV2KeyScheduleArgs, derivePairedE2EEV2KeySchedule, sha256 as sha256Step } from '../core/crypto/v2-key-schedule';
import { OpenFrameArgs, SealFrameArgs, openMobileE2EEV2Frame, sealMobileE2EEV2Frame } from '../core/crypto/v2-framing';
import { LEGACY_BOX_VECTOR, LEGACY_SECRETBOX_VECTOR, V2_KEY_SCHEDULE_VECTOR } from '../core/crypto/vectors/LegacyVectors';

const DOMAIN = 0x0002;
const TAG = 'CryptoProbe';

/**
 * M0-04 设备自检页（工程脚手架，非设计稿页面）：
 * 在模拟器/真机上跑协议向量与 64 KB 性能，用于设备侧证据（设备测试签名就绪前的替代验证）。
 */
@ComponentV2
export struct CryptoProbeContent {
  @Local results: string = '';
  @Local passed: number = 0;
  @Local failed: number = 0;
  @Local running: boolean = false;

  private log(line: string): void {
    this.results = this.results + line + '\n';
    hilog.info(DOMAIN, TAG, '%{public}s', line);
  }

  private check(name: string, ok: boolean, detail: string): void {
    if (ok) {
      this.passed = this.passed + 1;
      this.log(`PASS ${name}`);
    } else {
      this.failed = this.failed + 1;
      this.log(`FAIL ${name}: ${detail}`);
    }
  }

  private repeatBytes(length: number, value: number): Uint8Array {
    const bytes = new Uint8Array(length);
    bytes.fill(value);
    return bytes;
  }

  private buildHello(): MobileE2EEV2Hello {
    const hello = new MobileE2EEV2Hello();
    hello.clientPublicKeyB64 = encodeBase64(this.repeatBytes(32, 1));
    hello.clientNonceB64 = encodeBase64(this.repeatBytes(32, 2));
    hello.context.transport = 'relay';
    hello.context.relayHostId = 'AbCdEf0123_-xyZ9';
    return hello;
  }

  private buildReady(hello: MobileE2EEV2Hello): MobileE2EEV2Ready {
    const ready = new MobileE2EEV2Ready();
    ready.desktopPublicKeyB64 = encodeBase64(this.repeatBytes(32, 3));
    ready.clientNonceB64 = hello.clientNonceB64;
    ready.desktopNonceB64 = encodeBase64(this.repeatBytes(32, 4));
    ready.context.transport = 'relay';
    ready.context.relayHostId = 'AbCdEf0123_-xyZ9';
    return ready;
  }

  async run(): Promise<void> {
    this.results = '';
    this.passed = 0;
    this.failed = 0;
    this.running = true;
    this.log('M0-04 crypto probe');

    // 1) legacy 向量（scalarmult / box.before / box.after / secretbox）
    try {
      const clientSk = hexToBytes(LEGACY_BOX_VECTOR.clientSecretKeyHex);
      const basepoint = new Uint8Array(32);
      basepoint[0] = 9;
      const clientPk = new Uint8Array(32);
      scalarmult(clientPk, clientSk, basepoint);
      this.check('legacy.scalarmult', bytesToHex(clientPk) === LEGACY_BOX_VECTOR.clientPublicKeyHex,
        bytesToHex(clientPk));

      const serverPk = hexToBytes(LEGACY_BOX_VECTOR.serverPublicKeyHex);
      const sharedKey = boxBefore(serverPk, clientSk);
      this.check('legacy.boxBefore', bytesToHex(sharedKey) === LEGACY_BOX_VECTOR.sharedKeyHex,
        bytesToHex(sharedKey));

      const nonce = hexToBytes(LEGACY_BOX_VECTOR.nonceHex);
      const cipher = boxAfter(utf8ToBytes(LEGACY_BOX_VECTOR.plaintextUtf8), nonce, sharedKey);
      this.check('legacy.boxAfter', bytesToHex(cipher) === LEGACY_BOX_VECTOR.ciphertextHex,
        bytesToHex(cipher));

      const opened = boxOpenAfter(cipher, nonce, sharedKey);
      this.check('legacy.boxOpen', opened !== null && bytesToUtf8(opened) === LEGACY_BOX_VECTOR.plaintextUtf8,
        opened === null ? 'null' : bytesToUtf8(opened));

      const tampered = new Uint8Array(cipher);
      tampered[0] ^= 0xff;
      this.check('legacy.boxTamper', boxOpenAfter(tampered, nonce, sharedKey) === null, 'not rejected');

      const sbKey = hexToBytes(LEGACY_SECRETBOX_VECTOR.keyHex);
      const sbNonce = hexToBytes(LEGACY_SECRETBOX_VECTOR.nonceHex);
      const sealed = secretbox(utf8ToBytes(LEGACY_SECRETBOX_VECTOR.plaintextUtf8), sbNonce, sbKey);
      this.check('legacy.secretbox', bytesToHex(sealed) === LEGACY_SECRETBOX_VECTOR.sealedHex,
        bytesToHex(sealed));
    } catch (e) {
      this.failed = this.failed + 1;
      this.log('FAIL legacy threw: ' + (e as Error).message);
    }

    // 2) legacy 端到端（随机 nonce + base64 帧）
    try {
      const pair = await generateSessionKeyPair();
      const peer = await generateSessionKeyPair();
      const shared = deriveSharedKey(pair.secretKey, peer.publicKey);
      const frame = await sealLegacyText('roundtrip-测试', shared);
      const text = openLegacyText(frame, shared);
      this.check('legacy.e2eRoundtrip', text === 'roundtrip-测试', text === null ? 'null' : text);
      const peerShared = deriveSharedKey(peer.secretKey, pair.publicKey);
      this.check('legacy.sharedSymmetric', bytesToHex(shared) === bytesToHex(peerShared), 'asymmetric');
    } catch (e) {
      this.failed = this.failed + 1;
      this.log('FAIL legacy e2e threw: ' + (e as Error).message);
    }

    // 3) v2 transcript + key schedule vs MOBILE_E2EE_V2_VECTOR
    try {
      const hello = this.buildHello();
      const ready = this.buildReady(hello);
      const transcript = encodeMobileE2EEV2Transcript(
        hello, ready, this.repeatBytes(32, 1), this.repeatBytes(32, 3),
        this.repeatBytes(32, 2), this.repeatBytes(32, 4)
      );
      this.check('v2.transcriptLength', transcript.length === V2_KEY_SCHEDULE_VECTOR.transcriptLength,
        `${transcript.length}`);

      try {
        const hash = await sha256Step(transcript);
        this.check('v2.sha256', bytesToHex(hash).length === 64, bytesToHex(hash).substring(0, 16));
      } catch (e) {
        this.failed = this.failed + 1;
        const err = e as Error;
        this.log('FAIL v2.sha256 threw: ' + err.message + ' | name=' + err.name);
        this.log('stack: ' + (err.stack ?? '').substring(0, 600));
      }

      const args = new PairedE2EEV2KeyScheduleArgs();
      args.sharedSecret = this.repeatBytes(32, 5);
      args.transcript = transcript;
      args.clientNonce = this.repeatBytes(32, 2);
      args.desktopNonce = this.repeatBytes(32, 4);
      const schedule = await derivePairedE2EEV2KeySchedule(args);
      this.check('v2.transcriptHash', bytesToHex(schedule.transcriptHash) === V2_KEY_SCHEDULE_VECTOR.transcriptHashHex,
        bytesToHex(schedule.transcriptHash));
      this.check('v2.mobileToDesktopKey',
        bytesToHex(schedule.mobileToDesktopKey) === V2_KEY_SCHEDULE_VECTOR.mobileToDesktopKeyHex,
        bytesToHex(schedule.mobileToDesktopKey));
      this.check('v2.desktopToMobileKey',
        bytesToHex(schedule.desktopToMobileKey) === V2_KEY_SCHEDULE_VECTOR.desktopToMobileKeyHex,
        bytesToHex(schedule.desktopToMobileKey));
      this.check('v2.sessionId', bytesToHex(schedule.sessionId) === V2_KEY_SCHEDULE_VECTOR.sessionIdHex,
        bytesToHex(schedule.sessionId));
    } catch (e) {
      this.failed = this.failed + 1;
      const err = e as Error;
      this.log('FAIL v2 schedule threw: ' + err.message + ' | name=' + err.name);
      this.log('stack: ' + (err.stack ?? '').substring(0, 600));
    }

    // 4) v2 framing 往返 + 篡改
    try {
      const sealArgs = new SealFrameArgs();
      sealArgs.payload = utf8ToBytes('v2 frame');
      sealArgs.key = this.repeatBytes(32, 0x11);
      sealArgs.sessionId = this.repeatBytes(32, 0x22);
      sealArgs.counter = 7n;
      const frame = sealMobileE2EEV2Frame(sealArgs);
      const openArgs = new OpenFrameArgs();
      openArgs.frame = frame;
      openArgs.key = sealArgs.key;
      openArgs.sessionId = sealArgs.sessionId;
      openArgs.expectedCounter = 7n;
      const opened = openMobileE2EEV2Frame(openArgs);
      this.check('v2.frameRoundtrip', opened !== null && bytesToUtf8(opened) === 'v2 frame',
        opened === null ? 'null' : bytesToUtf8(opened));
      const tampered = new Uint8Array(frame);
      tampered[30] ^= 0xff;
      const tamperedArgs = new OpenFrameArgs();
      tamperedArgs.frame = tampered;
      tamperedArgs.key = sealArgs.key;
      tamperedArgs.sessionId = sealArgs.sessionId;
      tamperedArgs.expectedCounter = 7n;
      this.check('v2.frameTamper', openMobileE2EEV2Frame(tamperedArgs) === null, 'not rejected');
      const wrongCounter = new OpenFrameArgs();
      wrongCounter.frame = frame;
      wrongCounter.key = sealArgs.key;
      wrongCounter.sessionId = sealArgs.sessionId;
      wrongCounter.expectedCounter = 8n;
      this.check('v2.frameCounter', openMobileE2EEV2Frame(wrongCounter) === null, 'not rejected');
    } catch (e) {
      this.failed = this.failed + 1;
      this.log('FAIL v2 framing threw: ' + (e as Error).message);
    }

    // 5) base64 规范性与随机源
    try {
      const encoded = encodeBase64(utf8ToBytes('Hello, Orca!'));
      const decoded = decodeCanonicalBase64(encoded);
      this.check('b64.roundtrip', decoded !== null && bytesToUtf8(decoded) === 'Hello, Orca!', encoded);
      this.check('b64.rejectMissingPadding', decodeCanonicalBase64('SGVsbG8') === null, 'accepted');
      this.check('b64.rejectWhitespace', decodeCanonicalBase64('SGVs bG8=') === null, 'accepted');
    } catch (e) {
      this.failed = this.failed + 1;
      this.log('FAIL b64 threw: ' + (e as Error).message);
    }

    // 6) 64 KB box.after / box.open.after 耗时（设备数字）
    try {
      const key = this.repeatBytes(32, 0x42);
      const nonce = this.repeatBytes(24, 0x24);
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
      this.check('perf.64kRoundtrip', opened !== null && opened.length === message.length, 'mismatch');
      this.log(`PERF 64KB box.after=${encMs}ms box.open.after=${decMs}ms`);
    } catch (e) {
      this.failed = this.failed + 1;
      this.log('FAIL perf threw: ' + (e as Error).message);
    }

    this.log(`SUMMARY passed=${this.passed} failed=${this.failed}`);
    this.running = false;
  }

  build() {
    NavDestination() {
      Column({ space: 8 }) {
        Row({ space: 8 }) {
          Button(this.running ? 'Running...' : 'Run crypto vectors')
            .height($r('app.float.touch_min'))
            .enabled(!this.running)
            .onClick(() => {
              this.run();
            })
          Text(`passed=${this.passed} failed=${this.failed}`)
            .fontSize($r('app.float.text_body_small_size'))
            .fontColor(this.failed > 0 ? $r('app.color.status_red') : $r('app.color.status_green'))
        }
        .padding({ left: 12, right: 12, top: 8 })

        Scroll() {
          Text(this.results)
            .fontSize(12)
            .fontFamily('monospace')
            .width('100%')
            .padding(8)
            .textAlign(TextAlign.Start)
        }
        .layoutWeight(1)
        .width('100%')
        .backgroundColor($r('app.color.bg_panel'))
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.bg_base'))
    }
    .title('加密向量自检（M0-04）')
  }
}

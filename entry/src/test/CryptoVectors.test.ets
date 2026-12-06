import { describe, it, expect } from '@ohos/hypium';
import {
  boxAfter,
  boxBefore,
  boxOpenAfter,
  onetimeauth,
  scalarmult,
  secretbox,
  secretboxOpen
} from '../main/ets/core/crypto/nacl/Nacl';
import { bytesToHex, hexToBytes } from '../main/ets/core/crypto/bytes';
import { LEGACY_BOX_VECTOR, LEGACY_SECRETBOX_VECTOR } from '../main/ets/core/crypto/vectors/LegacyVectors';

// RFC 8439 §2.5.2 Poly1305 测试向量（独立第三方对照，防“自证”）
const POLY1305_RFC8439_KEY_HEX = '85d6be7857556d337f4452fe42d506a80103808afb0db2fd4abff6af4149f51b';
const POLY1305_RFC8439_MSG_HEX = '43727970746f6772617068696320466f72756d2052657365617263682047726f7570';
const POLY1305_RFC8439_TAG_HEX = 'a8061dc1305136c6c22b8baf0c0127a9';

// 本地单测运行时不提供 util.TextEncoder / util.Base64Helper（M0-04 实测其返回空值），
// 因此本地测试一律用十六进制构造输入与比较输出；依赖 util/系统加密的用例放在 ohosTest。
function asciiToBytes(text: string): Uint8Array {
  const bytes = new Uint8Array(text.length);
  for (let i = 0; i < text.length; i++) {
    bytes[i] = text.charCodeAt(i) & 0x7f;
  }
  return bytes;
}

export default function cryptoVectorsTest() {
  describe('cryptoVectors', () => {
    it('scalarmult-client-public-key', 0, () => {
      const sk = hexToBytes(LEGACY_BOX_VECTOR.clientSecretKeyHex);
      const pk = new Uint8Array(32);
      const basepoint = new Uint8Array(32);
      basepoint[0] = 9;
      scalarmult(pk, sk, basepoint);
      expect(bytesToHex(pk)).assertEqual(LEGACY_BOX_VECTOR.clientPublicKeyHex);
    });

    it('box-before-shared-key', 0, () => {
      const sk = hexToBytes(LEGACY_BOX_VECTOR.clientSecretKeyHex);
      const serverPk = hexToBytes(LEGACY_BOX_VECTOR.serverPublicKeyHex);
      expect(bytesToHex(boxBefore(serverPk, sk))).assertEqual(LEGACY_BOX_VECTOR.sharedKeyHex);
    });

    it('box-after-matches-tweetnacl', 0, () => {
      const sharedKey = hexToBytes(LEGACY_BOX_VECTOR.sharedKeyHex);
      const nonce = hexToBytes(LEGACY_BOX_VECTOR.nonceHex);
      const plaintext = asciiToBytes(LEGACY_BOX_VECTOR.plaintextUtf8);
      const cipher = boxAfter(plaintext, nonce, sharedKey);
      expect(bytesToHex(cipher)).assertEqual(LEGACY_BOX_VECTOR.ciphertextHex);
    });

    it('box-open-after-roundtrip', 0, () => {
      const sharedKey = hexToBytes(LEGACY_BOX_VECTOR.sharedKeyHex);
      const nonce = hexToBytes(LEGACY_BOX_VECTOR.nonceHex);
      const cipher = hexToBytes(LEGACY_BOX_VECTOR.ciphertextHex);
      const opened = boxOpenAfter(cipher, nonce, sharedKey);
      expect(opened === null ? 'null' : bytesToHex(opened))
        .assertEqual(bytesToHex(asciiToBytes(LEGACY_BOX_VECTOR.plaintextUtf8)));
    });

    it('box-tamper-rejected', 0, () => {
      const sharedKey = hexToBytes(LEGACY_BOX_VECTOR.sharedKeyHex);
      const nonce = hexToBytes(LEGACY_BOX_VECTOR.nonceHex);
      const tampered = hexToBytes(LEGACY_BOX_VECTOR.ciphertextHex);
      tampered[0] ^= 0xff;
      expect(boxOpenAfter(tampered, nonce, sharedKey) === null).assertTrue();
    });

    it('secretbox-matches-tweetnacl', 0, () => {
      const key = hexToBytes(LEGACY_SECRETBOX_VECTOR.keyHex);
      const nonce = hexToBytes(LEGACY_SECRETBOX_VECTOR.nonceHex);
      const sealed = secretbox(asciiToBytes(LEGACY_SECRETBOX_VECTOR.plaintextUtf8), nonce, key);
      expect(bytesToHex(sealed)).assertEqual(LEGACY_SECRETBOX_VECTOR.sealedHex);
    });

    it('secretbox-open-roundtrip', 0, () => {
      const key = hexToBytes(LEGACY_SECRETBOX_VECTOR.keyHex);
      const nonce = hexToBytes(LEGACY_SECRETBOX_VECTOR.nonceHex);
      const opened = secretboxOpen(hexToBytes(LEGACY_SECRETBOX_VECTOR.sealedHex), nonce, key);
      expect(opened === null ? 'null' : bytesToHex(opened))
        .assertEqual(bytesToHex(asciiToBytes(LEGACY_SECRETBOX_VECTOR.plaintextUtf8)));
    });

    it('secretbox-tamper-rejected', 0, () => {
      const key = hexToBytes(LEGACY_SECRETBOX_VECTOR.keyHex);
      const nonce = hexToBytes(LEGACY_SECRETBOX_VECTOR.nonceHex);
      const tampered = hexToBytes(LEGACY_SECRETBOX_VECTOR.sealedHex);
      tampered[0] ^= 0xff;
      expect(secretboxOpen(tampered, nonce, key) === null).assertTrue();
    });

    it('poly1305-rfc8439-vector', 0, () => {
      const key = hexToBytes(POLY1305_RFC8439_KEY_HEX);
      const msg = hexToBytes(POLY1305_RFC8439_MSG_HEX);
      const tag = new Uint8Array(16);
      onetimeauth(tag, 0, msg, 0, msg.length, key);
      expect(bytesToHex(tag)).assertEqual(POLY1305_RFC8439_TAG_HEX);
    });
  });
}

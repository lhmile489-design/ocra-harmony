/**
 * 固定测试向量（legacy NaCl 与 v2 密钥派生）。
 *
 * 来源与生成方式：由 tweetnacl-js 1.0.3 在 Node.js v25.4.0 上对固定输入生成；
 * 生成脚本为 RV-01 探索工程的 spikes/risk-probe/scripts/gen-vectors.mjs（仓库外，不随本仓库分发），
 * 原始 JSON 保存于 spikes/risk-probe/evidence/vectors.json（仓库外证据）。
 * 测试不得引用仓库外路径；本文件是测试夹具的唯一来源。
 * v2 期望值与 src/shared/remote-runtime/e2ee/mobile-e2ee-v2-fixtures.ts 的 MOBILE_E2EE_V2_VECTOR 一致
 * （orca 主仓不随本仓库分发，故抄入此处并注明来源）。
 */

export class LegacyBoxVector {
  clientSecretKeyHex: string = '';
  clientPublicKeyHex: string = '';
  serverPublicKeyHex: string = '';
  sharedKeyHex: string = '';
  nonceHex: string = '';
  plaintextUtf8: string = '';
  ciphertextHex: string = '';
  frameB64: string = '';
}

export class LegacySecretboxVector {
  keyHex: string = '';
  nonceHex: string = '';
  plaintextUtf8: string = '';
  sealedHex: string = '';
}

export class V2KeyScheduleVector {
  transcriptLength: number = 0;
  transcriptHashHex: string = '';
  mobileToDesktopKeyHex: string = '';
  desktopToMobileKeyHex: string = '';
  sessionIdHex: string = '';
}

export const LEGACY_BOX_VECTOR: LegacyBoxVector = {
  clientSecretKeyHex: '0001010101010101010101010101010101010101010101010101010101010141',
  clientPublicKeyHex: 'a4e09292b651c278b9772c569f5fa9bb13d906b46ab68c9df9dc2b4409f8a209',
  serverPublicKeyHex: 'ce8d3ad1ccb633ec7b70c17814a5c76ecd029685050d344745ba05870e587d59',
  sharedKeyHex: '18a99320f3488fa18a04239715d8ee738065e65c3d4b2898522d6c3d4ead588c',
  nonceHex: '030303030303030303030303030303030303030303030303',
  plaintextUtf8: 'Hello Orca E2EE',
  ciphertextHex: '7879f695e0c7374bd56614bfd8d4fe7dab4e1363443675dc4761063248ef85',
  frameB64: 'AwMDAwMDAwMDAwMDAwMDAwMDAwMDAwMDeHn2leDHN0vVZhS/2NT+fatOE2NENnXcR2EGMkjvhQ=='
};

export const LEGACY_SECRETBOX_VECTOR: LegacySecretboxVector = {
  keyHex: '0404040404040404040404040404040404040404040404040404040404040404',
  nonceHex: '050505050505050505050505050505050505050505050505',
  plaintextUtf8: 'secretbox test',
  sealedHex: 'b6f1d0ffd79acf678d050466ee6f357548205ec605c665f64664ea656659'
};

export const V2_KEY_SCHEDULE_VECTOR: V2KeyScheduleVector = {
  transcriptLength: 1347,
  transcriptHashHex: 'ca6385f8bbf64a223fdd59587bfb67e2373891ce9e6d85ab41df8b7a20a168e3',
  mobileToDesktopKeyHex: 'df17ff534df77fd3a30999f4e6200c8fcedefbb15d369301ca62c3cdfea9559a',
  desktopToMobileKeyHex: '71365fcf8212a6d63caf909ee28de3c8f689682ef298a374136055e0ab1cde4a',
  sessionIdHex: '339ae1f2bdff63481857d2813c2f19dd1f5aa4824705d5e5daeb25dae7b9196e'
};

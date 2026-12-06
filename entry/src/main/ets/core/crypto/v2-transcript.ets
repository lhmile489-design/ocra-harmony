/**
 * E2EE v2 transcript 编码（TLV，字段名与值均带 uint32 大端长度）。
 * 对照来源（只读）：orca `src/shared/remote-runtime/e2ee/mobile-e2ee-v2-contract.ts`
 * 的 encodeMobileE2EEV2Transcript。手写实现保持“精确键集”语义：字段顺序与集合不得改动。
 */
import { concatBytes, uint32Be, utf8ToBytes } from './bytes';

export const MOBILE_E2EE_V2_PROTOCOL: string = 'orca-mobile-e2ee';
export const MOBILE_E2EE_V2_TRANSCRIPT_DOMAIN: string = 'orca-mobile-e2ee/v2/transcript';

export type MobileE2EETransport = 'direct' | 'relay';

export class MobileE2EEV2Context {
  protocol: string = MOBILE_E2EE_V2_PROTOCOL;
  initiator: string = 'mobile';
  responder: string = 'desktop';
  transport: MobileE2EETransport = 'direct';
  relayHostId?: string;
}

export class MobileE2EEV2Capabilities {
  framing: number[] = [2];
  payloadKinds: string[] = ['text', 'binary'];
}

export class MobileE2EEV2Selection {
  framing: number = 2;
  payloadKinds: string[] = ['text', 'binary'];
}

export class MobileE2EEV2Hello {
  type: string = 'e2ee_hello';
  v: number = 2;
  clientPublicKeyB64: string = '';
  clientNonceB64: string = '';
  capabilities: MobileE2EEV2Capabilities = new MobileE2EEV2Capabilities();
  context: MobileE2EEV2Context = new MobileE2EEV2Context();
}

export class MobileE2EEV2Ready {
  type: string = 'e2ee_ready';
  v: number = 2;
  desktopPublicKeyB64: string = '';
  clientNonceB64: string = '';
  desktopNonceB64: string = '';
  selection: MobileE2EEV2Selection = new MobileE2EEV2Selection();
  context: MobileE2EEV2Context = new MobileE2EEV2Context();
}

function encodeNumberList(values: number[]): Uint8Array {
  const parts: Uint8Array[] = [uint32Be(values.length)];
  for (let i = 0; i < values.length; i++) {
    parts.push(uint32Be(values[i]));
  }
  return concatBytes(parts);
}

function encodeStringList(values: string[]): Uint8Array {
  const parts: Uint8Array[] = [uint32Be(values.length)];
  for (let i = 0; i < values.length; i++) {
    const bytes = utf8ToBytes(values[i]);
    parts.push(uint32Be(bytes.length));
    parts.push(bytes);
  }
  return concatBytes(parts);
}

function tlv(name: string, value: Uint8Array): Uint8Array {
  if (value === undefined) {
    throw new Error('transcript undefined value for ' + name);
  }
  const nameBytes = utf8ToBytes(name);
  return concatBytes([uint32Be(nameBytes.length), nameBytes, uint32Be(value.length), value]);
}

function tlvText(name: string, value: string): Uint8Array {
  return tlv(name, utf8ToBytes(value));
}

/**
 * 编码 v2 transcript（与 orca 字段顺序完全一致）。
 * clientPublicKey/desktopPublicKey/clientNonce/desktopNonce 为解码后的原始字节。
 */
export function encodeMobileE2EEV2Transcript(
  hello: MobileE2EEV2Hello,
  ready: MobileE2EEV2Ready,
  clientPublicKey: Uint8Array,
  desktopPublicKey: Uint8Array,
  clientNonce: Uint8Array,
  desktopNonce: Uint8Array
): Uint8Array {
  if (clientPublicKey === undefined) {
    throw new Error('transcript missing clientPublicKey');
  }
  if (desktopPublicKey === undefined) {
    throw new Error('transcript missing desktopPublicKey');
  }
  if (clientNonce === undefined) {
    throw new Error('transcript missing clientNonce');
  }
  if (desktopNonce === undefined) {
    throw new Error('transcript missing desktopNonce');
  }
  if (hello.capabilities === undefined) {
    throw new Error('transcript missing hello.capabilities');
  }
  if (ready.selection === undefined) {
    throw new Error('transcript missing ready.selection');
  }
  const helloContext = hello.context;
  const readyContext = ready.context;
  if (helloContext === undefined) {
    throw new Error('transcript missing hello.context');
  }
  if (readyContext === undefined) {
    throw new Error('transcript missing ready.context');
  }
  // ArkTS 运行时对 optional 字段使用 `??` 可能返回 undefined；显式判空。
  const helloRelayHostId: string =
    helloContext.relayHostId === undefined || helloContext.relayHostId === null
      ? ''
      : helloContext.relayHostId;
  const readyRelayHostId: string =
    readyContext.relayHostId === undefined || readyContext.relayHostId === null
      ? ''
      : readyContext.relayHostId;
  const fields: Uint8Array[] = [
    tlvText('domain', MOBILE_E2EE_V2_TRANSCRIPT_DOMAIN),
    tlvText('mobile-to-desktop.type', hello.type),
    tlv('mobile-to-desktop.version', uint32Be(hello.v)),
    tlv('mobile-to-desktop.client-public-key', clientPublicKey),
    tlv('mobile-to-desktop.client-nonce', clientNonce),
    tlv('mobile-to-desktop.capabilities.framing', encodeNumberList(hello.capabilities.framing)),
    tlv('mobile-to-desktop.capabilities.payload-kinds', encodeStringList(hello.capabilities.payloadKinds)),
    tlvText('mobile-to-desktop.context.protocol', helloContext.protocol),
    tlvText('mobile-to-desktop.context.initiator', helloContext.initiator),
    tlvText('mobile-to-desktop.context.responder', helloContext.responder),
    tlvText('mobile-to-desktop.context.transport', helloContext.transport),
    tlvText('mobile-to-desktop.context.relay-host-id', helloRelayHostId),
    tlvText('desktop-to-mobile.type', ready.type),
    tlv('desktop-to-mobile.version', uint32Be(ready.v)),
    tlv('desktop-to-mobile.desktop-public-key', desktopPublicKey),
    tlv('desktop-to-mobile.client-nonce-echo', clientNonce),
    tlv('desktop-to-mobile.desktop-nonce', desktopNonce),
    tlv('desktop-to-mobile.selection.framing', uint32Be(ready.selection.framing)),
    tlv('desktop-to-mobile.selection.payload-kinds', encodeStringList(ready.selection.payloadKinds)),
    tlvText('desktop-to-mobile.context.protocol', readyContext.protocol),
    tlvText('desktop-to-mobile.context.initiator', readyContext.initiator),
    tlvText('desktop-to-mobile.context.responder', readyContext.responder),
    tlvText('desktop-to-mobile.context.transport', readyContext.transport),
    tlvText('desktop-to-mobile.context.relay-host-id', readyRelayHostId)
  ];
  return concatBytes(fields);
}

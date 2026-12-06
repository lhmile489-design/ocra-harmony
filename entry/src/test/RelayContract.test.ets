import { describe, it, expect } from '@ohos/hypium';
import { bytesToHex } from '../main/ets/core/crypto/bytes';
import {
  base64UrlEncode,
  decodeCanonicalBase64,
  isCanonical32ByteBase64,
  utf8Encode
} from '../main/ets/core/crypto/pure-bytes';
import { sha256Bytes } from '../main/ets/core/crypto/sha256';
import {
  PairingRelay,
  RelayCloseKind,
  buildPairingProvisionRelayParams,
  classifyRelayClose,
  deriveRelayHostId,
  hashRelayCredential,
  isCanonicalHttpsOrigin,
  parseDeviceCredentialInstalled,
  parseMobileRelayEndpoint,
  parsePairingGetEndpointsResult,
  parsePairingRelay,
  parseRelayHello,
  parseRelayMoved,
  relayConnectWebSocketUrl
} from '../main/ets/core/relay/relay-contract';
import {
  PairingOffer,
  PairingOfferError,
  parsePairingOfferJson
} from '../main/ets/features/pairing/PairingOffer';

// M4-02A：Relay 协议纯逻辑单测（无 socket、无系统 Kit）。

const PUBLIC_KEY_B64: string = 'AAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8=';
const RELAY_HOST_ID: string = 'Yw3NKWbEM2aRElRI';
const INVITE_TOKEN: string = 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA';
const BASE_NOW: number = 1_800_000_000_000;

function asciiBytes(text: string): Uint8Array {
  const bytes = new Uint8Array(text.length);
  for (let i = 0; i < text.length; i++) {
    bytes[i] = text.charCodeAt(i) & 0xff;
  }
  return bytes;
}

function relayRecord(now: number): Record<string, Object> {
  const relay: Record<string, Object> = {};
  relay['v'] = 1;
  relay['directorUrl'] = 'https://relay.onorca.dev';
  relay['cellUrl'] = 'https://relay-c1.onorca.dev';
  relay['assignmentEpoch'] = 7;
  relay['relayHostId'] = RELAY_HOST_ID;
  relay['inviteToken'] = INVITE_TOKEN;
  relay['inviteExpiresAt'] = now + 5 * 60 * 1000;
  relay['e2eeFraming'] = 2;
  return relay;
}

function offerRecord(relay: Record<string, Object> | null, scope?: string): Record<string, Object> {
  const offer: Record<string, Object> = {};
  offer['v'] = 2;
  offer['endpoint'] = 'ws://192.168.1.10:6768';
  offer['deviceToken'] = 'device-token';
  offer['publicKeyB64'] = PUBLIC_KEY_B64;
  if (relay !== null) {
    offer['relay'] = relay;
  }
  if (scope !== undefined) {
    offer['scope'] = scope;
  }
  return offer;
}

function expectRelayInvalid(offer: Record<string, Object>, now: number): void {
  const parsed = parsePairingOfferJson(JSON.stringify(offer), now);
  expect(parsed.offer === null).assertTrue();
  expect(parsed.error).assertEqual(PairingOfferError.INVALID_RELAY);
}

export default function relayContractTest() {
  describe('relayContract', () => {
    it('sha256-known-vectors', 0, () => {
      expect(bytesToHex(sha256Bytes(new Uint8Array(0)))).assertEqual(
        'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855');
      expect(bytesToHex(sha256Bytes(asciiBytes('abc')))).assertEqual(
        'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad');
      expect(bytesToHex(sha256Bytes(asciiBytes(
        'abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq')))).assertEqual(
        '248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1');
    });

    it('utf8-encode-and-base64url-vectors', 0, () => {
      expect(bytesToHex(utf8Encode('abc'))).assertEqual('616263');
      expect(bytesToHex(utf8Encode('你好'))).assertEqual('e4bda0e5a5bd');
      const foobar = utf8Encode('foobar');
      expect(base64UrlEncode(foobar)).assertEqual('Zm9vYmFy');
      const bytes = new Uint8Array(2);
      bytes[0] = 0xfb;
      bytes[1] = 0xff;
      expect(base64UrlEncode(bytes)).assertEqual('-_8');
      expect(INVITE_TOKEN.length).assertEqual(43);
    });

    it('canonical-base64-public-key', 0, () => {
      expect(isCanonical32ByteBase64(PUBLIC_KEY_B64)).assertTrue();
      expect(isCanonical32ByteBase64(PUBLIC_KEY_B64.substring(0, 43))).assertFalse();
      expect(isCanonical32ByteBase64('legacy-nonempty-key')).assertFalse();
      const decoded = decodeCanonicalBase64(PUBLIC_KEY_B64);
      expect(decoded === null ? -1 : decoded.length).assertEqual(32);
      expect(decodeCanonicalBase64('A===') === null).assertTrue();
      expect(decodeCanonicalBase64('AAAAA') === null).assertTrue();
    });

    it('relay-host-id-derivation', 0, () => {
      expect(deriveRelayHostId(PUBLIC_KEY_B64)).assertEqual(RELAY_HOST_ID);
      expect(deriveRelayHostId('not-a-key') === null).assertTrue();
    });

    it('credential-hash-known-vector', 0, () => {
      // sha256('A'*43) = 0f007385b6f9d4b7eeb2748605afe1a984a0a3bfa3f014d09e2a784ce9e5cd1a
      const digestHex: string = '0f007385b6f9d4b7eeb2748605afe1a984a0a3bfa3f014d09e2a784ce9e5cd1a';
      const bytes = new Uint8Array(32);
      for (let i = 0; i < 32; i++) {
        bytes[i] = parseInt(digestHex.substring(i * 2, i * 2 + 2), 16);
      }
      expect(hashRelayCredential(INVITE_TOKEN)).assertEqual(base64UrlEncode(bytes));
      expect(hashRelayCredential(INVITE_TOKEN).length).assertEqual(43);
    });

    it('canonical-https-origin', 0, () => {
      expect(isCanonicalHttpsOrigin('https://relay.onorca.dev')).assertTrue();
      expect(isCanonicalHttpsOrigin('https://relay.onorca.dev:8443')).assertTrue();
      expect(isCanonicalHttpsOrigin('https://127.0.0.1:8443')).assertTrue();
      expect(isCanonicalHttpsOrigin('http://relay.onorca.dev')).assertFalse();
      expect(isCanonicalHttpsOrigin('https://relay.onorca.dev/')).assertFalse();
      expect(isCanonicalHttpsOrigin('https://relay.onorca.dev/path')).assertFalse();
      expect(isCanonicalHttpsOrigin('https://relay.onorca.dev?x=1')).assertFalse();
      expect(isCanonicalHttpsOrigin('https://user@relay.onorca.dev')).assertFalse();
      expect(isCanonicalHttpsOrigin('https://Relay.OnOrca.Dev')).assertFalse();
      expect(isCanonicalHttpsOrigin('https://relay.onorca.dev:443')).assertFalse();
      expect(isCanonicalHttpsOrigin('https://relay.onorca.dev:0443')).assertFalse();
      expect(isCanonicalHttpsOrigin('https://relay.onorca.dev:70000')).assertFalse();
    });

    it('relay-offer-valid-and-unknown-keys', 0, () => {
      const relay = relayRecord(BASE_NOW);
      relay['ignored'] = true;
      const offer = offerRecord(relay);
      offer['ignored'] = true;
      const parsed = parsePairingOfferJson(JSON.stringify(offer), BASE_NOW);
      expect(parsed.error === null).assertTrue();
      const value: PairingOffer | null = parsed.offer;
      expect(value === null ? false : value.hasRelay).assertTrue();
      const parsedRelay: PairingRelay | null = value === null ? null : (value.relay ?? null);
      expect(parsedRelay === null ? '' : parsedRelay.relayHostId).assertEqual(RELAY_HOST_ID);
      expect(parsedRelay === null ? 0 : parsedRelay.assignmentEpoch).assertEqual(7);
    });

    it('relay-offer-invalid-variants', 0, () => {
      const runtimeRelay = relayRecord(BASE_NOW);
      const runtimeOffer = offerRecord(runtimeRelay, 'runtime');
      const runtimeParsed = parsePairingOfferJson(JSON.stringify(runtimeOffer), BASE_NOW);
      expect(runtimeParsed.error).assertEqual(PairingOfferError.RUNTIME_SCOPE);

      const badKey = offerRecord(relayRecord(BASE_NOW));
      badKey['publicKeyB64'] = 'legacy-nonempty-key';
      expectRelayInvalid(badKey, BASE_NOW);

      const trailingSlash = relayRecord(BASE_NOW);
      trailingSlash['directorUrl'] = 'https://relay.onorca.dev/';
      expectRelayInvalid(offerRecord(trailingSlash), BASE_NOW);

      const httpCell = relayRecord(BASE_NOW);
      httpCell['cellUrl'] = 'http://relay-c1.onorca.dev';
      expectRelayInvalid(offerRecord(httpCell), BASE_NOW);

      const fractional = relayRecord(BASE_NOW);
      fractional['assignmentEpoch'] = 1.5;
      expectRelayInvalid(offerRecord(fractional), BASE_NOW);

      const negative = relayRecord(BASE_NOW);
      negative['assignmentEpoch'] = -1;
      expectRelayInvalid(offerRecord(negative), BASE_NOW);

      const unsafe = relayRecord(BASE_NOW);
      unsafe['assignmentEpoch'] = Number.MAX_SAFE_INTEGER + 1;
      expectRelayInvalid(offerRecord(unsafe), BASE_NOW);

      const shortHost = relayRecord(BASE_NOW);
      shortHost['relayHostId'] = 'short';
      expectRelayInvalid(offerRecord(shortHost), BASE_NOW);

      const wrongHost = relayRecord(BASE_NOW);
      wrongHost['relayHostId'] = 'AbCdEf0123_-xyZ9';
      expectRelayInvalid(offerRecord(wrongHost), BASE_NOW);

      const shortToken = relayRecord(BASE_NOW);
      shortToken['inviteToken'] = 'short';
      expectRelayInvalid(offerRecord(shortToken), BASE_NOW);

      const expired = relayRecord(BASE_NOW);
      expired['inviteExpiresAt'] = BASE_NOW;
      expectRelayInvalid(offerRecord(expired), BASE_NOW);

      const tooLong = relayRecord(BASE_NOW);
      tooLong['inviteExpiresAt'] = BASE_NOW + 10 * 60 * 1000 + 30 * 1000 + 1;
      expectRelayInvalid(offerRecord(tooLong), BASE_NOW);

      const wrongFraming = relayRecord(BASE_NOW);
      wrongFraming['e2eeFraming'] = 1;
      expectRelayInvalid(offerRecord(wrongFraming), BASE_NOW);
    });

    it('relay-offer-max-ttl-boundary', 0, () => {
      const relay = relayRecord(BASE_NOW);
      relay['inviteExpiresAt'] = BASE_NOW + 10 * 60 * 1000 + 30 * 1000;
      const parsed = parsePairingOfferJson(JSON.stringify(offerRecord(relay)), BASE_NOW);
      expect(parsed.error === null).assertTrue();
      expect(parsed.offer === null ? false : parsed.offer.hasRelay).assertTrue();
    });

    it('relay-hello-strict-parsers', 0, () => {
      const rejected = parseRelayHello(
        '{"type":"relay-hello","ok":false,"code":4401}');
      expect(rejected === null ? false : rejected.ok).assertFalse();
      expect(rejected === null ? 0 : rejected.code).assertEqual(4401);

      const invite = parseRelayHello(
        '{"type":"relay-hello","ok":true,"credentialKind":"invite","leaseExpiresAt":1800000000000}');
      expect(invite === null ? '' : invite.credentialKind).assertEqual('invite');
      expect(invite === null ? 0 : invite.leaseExpiresAt).assertEqual(1_800_000_000_000);

      const resume = parseRelayHello(
        '{"type":"relay-hello","ok":true,"credentialKind":"resume","leaseExpiresAt":1800000000000,' +
        '"acceptedCredentialVersion":3,"acceptedAs":"grace","resumeExpiresAt":1800000600000}');
      expect(resume === null ? 0 : resume.acceptedCredentialVersion).assertEqual(3);
      expect(resume === null ? '' : resume.acceptedAs).assertEqual('grace');

      expect(parseRelayHello(
        '{"type":"relay-hello","ok":true,"credentialKind":"invite","leaseExpiresAt":1800000000000,"extra":1}') === null)
        .assertTrue();
      expect(parseRelayHello('{"type":"relay-hello","ok":false,"code":3999}') === null)
        .assertTrue();
      expect(parseRelayHello('{"type":"relay-hello","ok":true,"credentialKind":"other"}') === null)
        .assertTrue();
      expect(parseRelayHello('not-json') === null).assertTrue();
    });

    it('relay-moved-strict-parser', 0, () => {
      const moved = parseRelayMoved(
        '{"type":"relay-moved","v":1,"cellUrl":"https://relay-c2.onorca.dev","assignmentEpoch":8}');
      expect(moved === null ? '' : moved.cellUrl).assertEqual('https://relay-c2.onorca.dev');
      expect(moved === null ? 0 : moved.assignmentEpoch).assertEqual(8);
      expect(parseRelayMoved(
        '{"type":"relay-moved","v":1,"cellUrl":"http://relay-c2.onorca.dev","assignmentEpoch":8}') === null)
        .assertTrue();
      expect(parseRelayMoved(
        '{"type":"relay-moved","v":1,"cellUrl":"https://relay-c2.onorca.dev","assignmentEpoch":8,"extra":1}') === null)
        .assertTrue();
    });

    it('endpoint-and-get-endpoints-parsers', 0, () => {
      const endpointRecord: Record<string, Object> = {};
      endpointRecord['v'] = 1;
      endpointRecord['directorUrl'] = 'https://relay.onorca.dev';
      endpointRecord['cellUrl'] = 'https://relay-c1.onorca.dev';
      endpointRecord['assignmentEpoch'] = 7;
      endpointRecord['relayHostId'] = RELAY_HOST_ID;
      endpointRecord['e2eeFraming'] = 2;
      expect(parseMobileRelayEndpoint(endpointRecord) === null ? false : true).assertTrue();
      endpointRecord['extra'] = 1;
      expect(parseMobileRelayEndpoint(endpointRecord) === null).assertTrue();

      const installed: Record<string, Object> = {};
      installed['v'] = 1;
      installed['reqId'] = 'install-1';
      installed['authorizationMode'] = 'relay-basis';
      installed['currentVersion'] = 1;
      installed['resumeExpiresAt'] = 1_800_000_000_000;
      expect(parseDeviceCredentialInstalled(installed) === null ? false : true).assertTrue();

      const status: Record<string, Object> = {};
      status['v'] = 1;
      status['reqId'] = 'install-1';
      status['state'] = 'committed';
      status['result'] = installed;
      const endpoint: Record<string, Object> = {};
      endpoint['v'] = 1;
      endpoint['directorUrl'] = 'https://relay.onorca.dev';
      endpoint['cellUrl'] = 'https://relay-c1.onorca.dev';
      endpoint['assignmentEpoch'] = 7;
      endpoint['relayHostId'] = RELAY_HOST_ID;
      endpoint['e2eeFraming'] = 2;
      const result: Record<string, Object> = {};
      result['v'] = 1;
      result['relay'] = endpoint;
      result['installStatus'] = status;
      const parsed = parsePairingGetEndpointsResult(result);
      expect(parsed === null ? '' : parsed.installStatus?.state).assertEqual('committed');
      expect(parsed === null || parsed.relay === null ? '' : parsed.relay.relayHostId)
        .assertEqual(RELAY_HOST_ID);
    });

    it('provision-params-builder', 0, () => {
      const params = buildPairingProvisionRelayParams('install-1', INVITE_TOKEN);
      expect(params === null ? '' : params.reqId).assertEqual('install-1');
      expect(buildPairingProvisionRelayParams('', INVITE_TOKEN) === null).assertTrue();
      expect(buildPairingProvisionRelayParams('install-1', 'short') === null).assertTrue();
    });

    it('close-code-classification', 0, () => {
      expect(classifyRelayClose(4401, true, '')).assertEqual(RelayCloseKind.CREDENTIAL_REFUSED);
      expect(classifyRelayClose(4401, false, '')).assertEqual(RelayCloseKind.TRANSPORT);
      expect(classifyRelayClose(4404, false, '')).assertEqual(RelayCloseKind.HOST_OFFLINE);
      expect(classifyRelayClose(4408, false, '')).assertEqual(RelayCloseKind.PEER_DROPPED);
      expect(classifyRelayClose(4409, false, '')).assertEqual(RelayCloseKind.WRONG_CELL);
      expect(classifyRelayClose(4429, false, '')).assertEqual(RelayCloseKind.LIMIT_EXCEEDED);
      expect(classifyRelayClose(4503, false, '')).assertEqual(RelayCloseKind.DRAINING);
      expect(classifyRelayClose(4401, true, 'signed-out')).assertEqual(RelayCloseKind.SIGNED_OUT);
      expect(classifyRelayClose(1006, false, '')).assertEqual(RelayCloseKind.TRANSPORT);
    });

    it('connect-websocket-url', 0, () => {
      expect(relayConnectWebSocketUrl('https://relay-c1.onorca.dev', RELAY_HOST_ID))
        .assertEqual('wss://relay-c1.onorca.dev/v1/connect/' + RELAY_HOST_ID);
      expect(relayConnectWebSocketUrl('https://relay-c1.onorca.dev:8443', RELAY_HOST_ID))
        .assertEqual('wss://relay-c1.onorca.dev:8443/v1/connect/' + RELAY_HOST_ID);
    });
  });
}

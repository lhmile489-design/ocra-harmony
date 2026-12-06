import { describe, it, expect } from '@ohos/hypium';
import { redactConnectionLogText } from '../main/ets/core/diagnostics/ConnectionLogStore';

// M4-02A：Relay 键与既有敏感键脱敏。

const INVITE_VALUE: string = 'invite-value-123';
const RESUME_VALUE: string = 'resume-value-456';
const PENDING_VALUE: string = 'pending-value-789';
const HASH_VALUE: string = 'hash-value-abc';
const DEVICE_VALUE: string = 'device-value-def';

export default function relayRedactionTest() {
  describe('relayRedaction', () => {
    it('redacts-relay-token-fields', 0, () => {
      const source: string =
        '{"inviteToken":"' + INVITE_VALUE + '",' +
        '"resumeToken":"' + RESUME_VALUE + '",' +
        '"pendingResumeToken":"' + PENDING_VALUE + '",' +
        '"newResumeTokenHash":"' + HASH_VALUE + '",' +
        '"deviceToken":"' + DEVICE_VALUE + '","publicKeyB64":"public-key-value"}';
      const redacted: string = redactConnectionLogText(source);
      expect(redacted.indexOf(INVITE_VALUE) < 0).assertTrue();
      expect(redacted.indexOf(RESUME_VALUE) < 0).assertTrue();
      expect(redacted.indexOf(PENDING_VALUE) < 0).assertTrue();
      expect(redacted.indexOf(HASH_VALUE) < 0).assertTrue();
      expect(redacted.indexOf(DEVICE_VALUE) < 0).assertTrue();
      expect(redacted.indexOf('public-key-value') < 0).assertTrue();
      expect(redacted.indexOf('[redacted]') > 0).assertTrue();
    });

    it('redacts-query-parameters-and-userinfo', 0, () => {
      const redacted: string = redactConnectionLogText(
        'wss://relay.example/v1/connect/host?inviteToken=query-secret');
      expect(redacted.indexOf('query-secret') < 0).assertTrue();
      const userinfo: string = redactConnectionLogText(
        'https://user:pass@relay.example/path');
      expect(userinfo.indexOf('user:') < 0).assertTrue();
    });

    it('keeps-non-secret-diagnostics', 0, () => {
      const text: string = 'relay-hello rejected code=4401 epoch=7 acceptedAs=grace';
      expect(redactConnectionLogText(text)).assertEqual(text);
    });

    it('redacts-pairing-code-and-paths', 0, () => {
      expect(redactConnectionLogText('pairingCode: 123456').indexOf('123456') < 0).assertTrue();
      expect(redactConnectionLogText('/Users/alice/project').indexOf('alice') < 0).assertTrue();
      expect(redactConnectionLogText('C:\\Users\\alice\\project').indexOf('alice') < 0).assertTrue();
    });
  });
}

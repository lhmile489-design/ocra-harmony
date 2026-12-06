import { describe, it, expect } from '@ohos/hypium';
import {
  buildV2HelloContext,
  isValidV2ReadyContext
} from '../main/ets/core/transport/v2-handshake';

// M4-02A：v2 握手的 direct 四键 / relay 五键上下文校验（纯逻辑）。

function wireContext(relayHostId: string | null): Record<string, Object> {
  const context = buildV2HelloContext(relayHostId);
  return JSON.parse(JSON.stringify(context)) as Record<string, Object>;
}

export default function relayV2ContextTest() {
  describe('relayV2Context', () => {
    it('direct-context-has-four-exact-keys', 0, () => {
      const context = wireContext(null);
      expect(Object.keys(context).length).assertEqual(4);
      expect(context['transport']).assertEqual('direct');
      expect(context['relayHostId'] === undefined).assertTrue();
      expect(isValidV2ReadyContext(context, null)).assertTrue();
    });

    it('relay-context-has-five-exact-keys', 0, () => {
      const relayHostId: string = 'AbCdEf0123_-xyZ9';
      const context = wireContext(relayHostId);
      expect(Object.keys(context).length).assertEqual(5);
      expect(context['transport']).assertEqual('relay');
      expect(context['relayHostId']).assertEqual(relayHostId);
      expect(isValidV2ReadyContext(context, relayHostId)).assertTrue();
    });

    it('context-mixing-is-rejected', 0, () => {
      const direct = wireContext(null);
      expect(isValidV2ReadyContext(direct, 'AbCdEf0123_-xyZ9')).assertFalse();

      const relay = wireContext('AbCdEf0123_-xyZ9');
      expect(isValidV2ReadyContext(relay, null)).assertFalse();
      expect(isValidV2ReadyContext(relay, 'ZzZzZzZzZzZzZzZ9')).assertFalse();

      relay['extra'] = 'x';
      expect(isValidV2ReadyContext(relay, 'AbCdEf0123_-xyZ9')).assertFalse();

      const wrongTransport = wireContext(null);
      wrongTransport['transport'] = 'relay';
      expect(isValidV2ReadyContext(wrongTransport, null)).assertFalse();

      const wrongProtocol = wireContext(null);
      wrongProtocol['protocol'] = 'other';
      expect(isValidV2ReadyContext(wrongProtocol, null)).assertFalse();
    });
  });
}

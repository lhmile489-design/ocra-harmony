import { describe, it, expect } from '@ohos/hypium';
import {
  ConnectionPath,
  directPathForEndpoint,
  directProbeTimeoutMs,
  endpointHost,
  isTailscaleEndpoint
} from '../main/ets/core/transport/connection-path';

// M4-03B：路径分类与回切探测超时。

export default function connectionPathTest() {
  describe('connectionPath', () => {
    it('endpoint-host-extraction', 0, () => {
      expect(endpointHost('ws://192.168.1.10:6768')).assertEqual('192.168.1.10');
      expect(endpointHost('wss://relay.example.com')).assertEqual('relay.example.com');
      expect(endpointHost('host:6768')).assertEqual('host');
      expect(endpointHost('ws://[fd7a:115c:a1e0::1]:6768')).assertEqual('fd7a:115c:a1e0::1');
    });

    it('tailscale-endpoint-classification', 0, () => {
      expect(isTailscaleEndpoint('ws://100.64.0.1:6768')).assertTrue();
      expect(isTailscaleEndpoint('ws://100.127.255.255:6768')).assertTrue();
      expect(isTailscaleEndpoint('ws://100.63.0.1:6768')).assertFalse();
      expect(isTailscaleEndpoint('ws://100.128.0.1:6768')).assertFalse();
      expect(isTailscaleEndpoint('ws://desk.ts.net:6768')).assertTrue();
      expect(isTailscaleEndpoint('ws://desk.example.com:6768')).assertFalse();
      expect(isTailscaleEndpoint('ws://[fd7a:115c:a1e0::1]:6768')).assertTrue();
      expect(isTailscaleEndpoint('ws://[2001:db8::1]:6768')).assertFalse();
    });

    it('direct-path-and-probe-timeout', 0, () => {
      expect(directPathForEndpoint('ws://100.64.1.2:6768')).assertEqual(ConnectionPath.TAILSCALE);
      expect(directPathForEndpoint('ws://192.168.1.10:6768')).assertEqual(ConnectionPath.LAN);
      expect(directProbeTimeoutMs('ws://192.168.1.10:6768')).assertEqual(4_000);
      expect(directProbeTimeoutMs('ws://10.0.2.2:6768')).assertEqual(4_000);
      expect(directProbeTimeoutMs('ws://100.64.1.2:6768')).assertEqual(12_000);
      expect(directProbeTimeoutMs('wss://desk.example.com')).assertEqual(12_000);
    });
  });
}

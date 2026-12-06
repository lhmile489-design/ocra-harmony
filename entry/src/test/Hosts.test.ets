import { describe, it, expect } from '@ohos/hypium';
import { RpcResponse } from '../main/ets/core/transport/rpc-envelope';
import { CompatVerdictKind } from '../main/ets/core/transport/protocol-version';
import {
  displayHostEndpoint,
  normalizeHostEndpoint
} from '../main/ets/features/hosts/HostEndpoint';
import {
  HostStatusInfo,
  blockKindLabel,
  isProtocolBlocked,
  parseHostStatus
} from '../main/ets/features/hosts/HostStatus';

function statusResponse(record: Record<string, Object> | null, ok: boolean = true): RpcResponse {
  const response = new RpcResponse();
  response.id = '1';
  response.ok = ok;
  if (record !== null) {
    response.result = record;
  }
  return response;
}

export default function hostsTest() {
  describe('hosts', () => {
    it('normalizes-host-and-port-inputs', 0, () => {
      const shorthand = normalizeHostEndpoint('192.168.0.10');
      expect(shorthand.ok).assertEqual(true);
      expect(shorthand.endpoint).assertEqual('ws://192.168.0.10:6768');
      const explicit = normalizeHostEndpoint('macbook.local:7000');
      expect(explicit.endpoint).assertEqual('ws://macbook.local:7000');
      const secure = normalizeHostEndpoint('wss://orca.example.com', '6768', 'ws');
      expect(secure.endpoint).assertEqual('wss://orca.example.com:443');
      const securePort = normalizeHostEndpoint('wss://orca.example.com:8443');
      expect(securePort.endpoint).assertEqual('wss://orca.example.com:8443');
      expect(displayHostEndpoint('ws://192.168.0.10:6768')).assertEqual('192.168.0.10:6768');
    });

    it('rejects-invalid-endpoints', 0, () => {
      expect(normalizeHostEndpoint('').ok).assertEqual(false);
      expect(normalizeHostEndpoint('ws://host/path').ok).assertEqual(false);
      expect(normalizeHostEndpoint('ws://host?x=1').ok).assertEqual(false);
      expect(normalizeHostEndpoint('ws://user@host:6768').ok).assertEqual(false);
      expect(normalizeHostEndpoint('http://host').ok).assertEqual(false);
      expect(normalizeHostEndpoint('host:0').ok).assertEqual(false);
      expect(normalizeHostEndpoint('host:65536').ok).assertEqual(false);
      expect(normalizeHostEndpoint('999.1.1.1').ok).assertEqual(false);
    });

    it('evaluates-protocol-compatibility', 0, () => {
      const machine: Record<string, Object> = {
        'kind': 'laptop',
        'model': 'MacBookPro18,3'
      };
      const compatibleRecord: Record<string, Object> = {
        'protocolVersion': 3,
        'minCompatibleMobileVersion': 3,
        'appVersion': '1.4.230',
        'machineName': 'MacBook Pro',
        'hostPlatform': 'darwin',
        'hostMachine': machine
      };
      const compatible = parseHostStatus(statusResponse(compatibleRecord));
      expect(compatible.statusReadable).assertEqual(true);
      expect(compatible.verdict.kind).assertEqual(CompatVerdictKind.OK);
      expect(compatible.appVersion).assertEqual('1.4.230');
      expect(compatible.machineKind).assertEqual('laptop');
      expect(isProtocolBlocked(compatible)).assertEqual(false);

      const mobileOld = parseHostStatus(statusResponse({
        'protocolVersion': 3,
        'minCompatibleMobileVersion': 4
      }));
      expect(mobileOld.verdict.kind).assertEqual(CompatVerdictKind.MOBILE_TOO_OLD);
      expect(blockKindLabel(mobileOld)).assertEqual('mobile-too-old');
      expect(isProtocolBlocked(mobileOld)).assertEqual(true);

      const desktopOld = parseHostStatus(statusResponse({ 'protocolVersion': 1 }));
      expect(desktopOld.verdict.kind).assertEqual(CompatVerdictKind.DESKTOP_TOO_OLD);
      expect(blockKindLabel(desktopOld)).assertEqual('desktop-too-old');
    });

    it('fails-open-when-status-unreadable', 0, () => {
      const failed = parseHostStatus(statusResponse(null, false));
      expect(failed.statusReadable).assertEqual(false);
      expect(isProtocolBlocked(failed)).assertEqual(false);
      const nonObject = statusResponse(null, true);
      nonObject.result = 'not-an-object';
      const parsed: HostStatusInfo = parseHostStatus(nonObject);
      expect(parsed.statusReadable).assertEqual(false);
      expect(isProtocolBlocked(parsed)).assertEqual(false);
    });
  });
}

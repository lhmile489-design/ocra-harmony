import { describe, it, expect } from '@ohos/hypium';
import {
  RpcFrameKind,
  RpcRequestFrame,
  RpcResponse,
  buildRpcRequestText,
  parseRpcFrame
} from '../main/ets/core/transport/rpc-envelope';
import { RpcRequestTracker, RpcTimeoutError } from '../main/ets/core/transport/rpc-request-tracker';
import {
  CompatVerdictKind,
  evaluateCompat,
  readVersionGate,
  versionGateFromStatusResult
} from '../main/ets/core/transport/protocol-version';

// M0-06 本地单测：RPC 信封、请求超时（投递未知）、协议版本判定。

class CapturingSendPort {
  sent: string[] = [];
  result: boolean = true;

  async sendText(text: string): Promise<boolean> {
    this.sent.push(text);
    return this.result;
  }
}

class StatusResult {
  protocolVersion: number = 3;
  minCompatibleMobileVersion: number = 2;
}

class EmptyStatus {
}

function sentRequestId(port: CapturingSendPort): string {
  const frame: Record<string, Object> = JSON.parse(port.sent[0]) as Record<string, Object>;
  return frame['id'] as string;
}

export default function transportRpcTest() {
  describe('transportRpc', () => {
    it('build-request-envelope-includes-device-token', 0, () => {
      const frame = new RpcRequestFrame();
      frame.id = 'rpc-1-1000';
      frame.deviceToken = 'mock-device-token';
      frame.method = 'status.get';
      const text = buildRpcRequestText(frame);
      const parsed: Record<string, Object> = JSON.parse(text) as Record<string, Object>;
      expect(parsed['id'] as string).assertEqual('rpc-1-1000');
      expect(parsed['deviceToken'] as string).assertEqual('mock-device-token');
      expect(parsed['method'] as string).assertEqual('status.get');
      expect(parsed['params'] === undefined).assertEqual(true);
    });

    it('parse-success-response-ignores-unknown-fields', 0, () => {
      const parsed = parseRpcFrame(
        '{"id":"rpc-1","ok":true,"result":{"protocolVersion":3},"extra":"ignored",' +
        '"_meta":{"runtimeId":"mock-runtime"}}'
      );
      expect(parsed.kind).assertEqual(RpcFrameKind.RESPONSE);
      const response = parsed.response;
      expect(response === undefined).assertEqual(false);
      if (response !== undefined) {
        expect(response.id).assertEqual('rpc-1');
        expect(response.ok).assertEqual(true);
        expect(response.runtimeId).assertEqual('mock-runtime');
      }
    });

    it('parse-error-response', 0, () => {
      const parsed = parseRpcFrame(
        '{"id":"rpc-2","ok":false,"error":{"code":"unauthorized","message":"nope"}}'
      );
      expect(parsed.kind).assertEqual(RpcFrameKind.RESPONSE);
      const response = parsed.response;
      expect(response === undefined ? '' : (response.ok ? 'ok' : 'error')).assertEqual('error');
      if (response !== undefined && response.error !== undefined) {
        expect(response.error.code).assertEqual('unauthorized');
        expect(response.error.message).assertEqual('nope');
      }
    });

    it('parse-keepalive-and-invalid', 0, () => {
      expect(parseRpcFrame('{"_keepalive":true}').kind).assertEqual(RpcFrameKind.KEEPALIVE);
      expect(parseRpcFrame('not json').kind).assertEqual(RpcFrameKind.INVALID);
      expect(parseRpcFrame('{"ok":true}').kind).assertEqual(RpcFrameKind.INVALID);
      expect(parseRpcFrame('{"id":"x"}').kind).assertEqual(RpcFrameKind.INVALID);
    });

    it('request-tracker-resolves-by-id', 0, async () => {
      const port = new CapturingSendPort();
      const tracker = new RpcRequestTracker((text: string): Promise<boolean> => port.sendText(text),
        'mock-device-token', 1000);
      const pending = tracker.request('status.get');
      expect(port.sent.length).assertEqual(1);
      const id = sentRequestId(port);
      const response = new RpcResponse();
      response.id = id;
      response.ok = true;
      expect(tracker.resolve(response)).assertEqual(true);
      const result = await pending;
      expect(result.ok).assertEqual(true);
      expect(tracker.pendingCount()).assertEqual(0);
    });

    it('request-tracker-ignores-unknown-id', 0, () => {
      const port = new CapturingSendPort();
      const tracker = new RpcRequestTracker((text: string): Promise<boolean> => port.sendText(text),
        'mock-device-token', 1000);
      const unknown = new RpcResponse();
      unknown.id = 'missing';
      unknown.ok = true;
      expect(tracker.resolve(unknown)).assertEqual(false);
    });

    it('request-timeout-is-delivery-unknown', 0, async () => {
      const port = new CapturingSendPort();
      const tracker = new RpcRequestTracker((text: string): Promise<boolean> => port.sendText(text),
        'mock-device-token', 20);
      let rejected = false;
      let deliveryUnknown = false;
      try {
        await tracker.request('status.get');
      } catch (error) {
        rejected = true;
        deliveryUnknown = (error as RpcTimeoutError).deliveryUnknown === true;
      }
      expect(rejected).assertEqual(true);
      expect(deliveryUnknown).assertEqual(true);
      expect(tracker.pendingCount()).assertEqual(0);
    });

    it('request-send-failure-rejects', 0, async () => {
      const port = new CapturingSendPort();
      port.result = false;
      const tracker = new RpcRequestTracker((text: string): Promise<boolean> => port.sendText(text),
        'mock-device-token', 1000);
      let rejected = false;
      try {
        await tracker.request('status.get');
      } catch (error) {
        rejected = true;
      }
      expect(rejected).assertEqual(true);
      expect(tracker.pendingCount()).assertEqual(0);
    });

    it('request-tracker-rejects-all-on-disconnect', 0, async () => {
      const port = new CapturingSendPort();
      const tracker = new RpcRequestTracker((text: string): Promise<boolean> => port.sendText(text),
        'mock-device-token', 1000);
      const pending = tracker.request('status.get');
      tracker.rejectAll('Connection closed');
      let rejected = false;
      try {
        await pending;
      } catch (error) {
        rejected = true;
      }
      expect(rejected).assertEqual(true);
      expect(tracker.pendingCount()).assertEqual(0);
    });

    it('protocol-version-verdicts', 0, () => {
      expect(evaluateCompat(3, 2).kind).assertEqual(CompatVerdictKind.OK);
      expect(evaluateCompat(3, 4).kind).assertEqual(CompatVerdictKind.MOBILE_TOO_OLD);
      expect(evaluateCompat(1, 2).kind).assertEqual(CompatVerdictKind.DESKTOP_TOO_OLD);
      expect(evaluateCompat(undefined, undefined).kind).assertEqual(CompatVerdictKind.DESKTOP_TOO_OLD);
      expect(evaluateCompat(10, 99).kind).assertEqual(CompatVerdictKind.MOBILE_TOO_OLD);
    });

    it('version-gate-from-readable-status', 0, () => {
      const result = new StatusResult();
      const gate = versionGateFromStatusResult(result);
      expect(gate.statusReadable).assertEqual(true);
      expect(gate.verdict.kind).assertEqual(CompatVerdictKind.OK);

      const tooNew = new StatusResult();
      tooNew.minCompatibleMobileVersion = 4;
      expect(versionGateFromStatusResult(tooNew).verdict.kind)
        .assertEqual(CompatVerdictKind.MOBILE_TOO_OLD);

      const oldDesktop = new StatusResult();
      oldDesktop.protocolVersion = 1;
      expect(versionGateFromStatusResult(oldDesktop).verdict.kind)
        .assertEqual(CompatVerdictKind.DESKTOP_TOO_OLD);

      const missing = new EmptyStatus();
      expect(versionGateFromStatusResult(missing).verdict.kind)
        .assertEqual(CompatVerdictKind.DESKTOP_TOO_OLD);
    });

    it('version-gate-fail-open-when-status-unreadable', 0, async () => {
      const gate = await readVersionGate(async (method: string): Promise<RpcResponse> => {
        throw new Error('status.get timed out');
      });
      expect(gate.statusReadable).assertEqual(false);
      expect(gate.verdict.kind).assertEqual(CompatVerdictKind.OK);
    });

    it('version-gate-reads-status-result', 0, async () => {
      const result = new StatusResult();
      const response = new RpcResponse();
      response.id = 'rpc-1';
      response.ok = true;
      response.result = result;
      const gate = await readVersionGate(async (method: string): Promise<RpcResponse> => response);
      expect(gate.statusReadable).assertEqual(true);
      expect(gate.verdict.kind).assertEqual(CompatVerdictKind.OK);
    });
  });
}

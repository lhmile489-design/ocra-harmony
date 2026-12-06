import { describe, it, expect } from '@ohos/hypium';
import { FramingPolicy } from '../main/ets/core/transport/handshake-policy';
import { HandshakeMachine } from '../main/ets/core/transport/handshake-machine';
import {
  HandshakeFraming,
  HandshakeState,
  ReadyVerdict
} from '../main/ets/core/transport/handshake-types';
import {
  FakeHandshakeCrypto,
  FakeLatchGate,
  RecordingHandshakeEvents,
  rejectedReply
} from './TransportTestFakes';

// M0-06 本地单测：legacy/v2 握手状态机、锁定拒绝降级、鉴权拒绝 vs 协议错误。
// 真实 crypto 与 WebSocket 在设备侧验证。

class HandshakeHarness {
  crypto: FakeHandshakeCrypto;
  events: RecordingHandshakeEvents;
  machine: HandshakeMachine;

  constructor(crypto: FakeHandshakeCrypto, events: RecordingHandshakeEvents, machine: HandshakeMachine) {
    this.crypto = crypto;
    this.events = events;
    this.machine = machine;
  }
}

async function driveToAuthenticated(framing: HandshakeFraming): Promise<HandshakeHarness> {
  const crypto = new FakeHandshakeCrypto();
  crypto.framingValue = framing;
  const events = new RecordingHandshakeEvents();
  const machine = new HandshakeMachine(crypto, events);
  await machine.start();
  await machine.handleText('ready');
  crypto.openTextValue = '{"type":"e2ee_authenticated"}';
  await machine.handleText('sealed-ack');
  return new HandshakeHarness(crypto, events, machine);
}

export default function transportHandshakeTest() {
  describe('transportHandshake', () => {
    it('legacy-handshake-state-machine', 0, async () => {
      const crypto = new FakeHandshakeCrypto();
      crypto.framingValue = HandshakeFraming.LEGACY;
      const events = new RecordingHandshakeEvents();
      const machine = new HandshakeMachine(crypto, events);

      await machine.start();
      expect(events.sent.length).assertEqual(1);
      expect(events.sent[0]).assertEqual('hello-frame');

      await machine.handleText('ready');
      expect(events.readyAcceptedCount).assertEqual(1);
      expect(machine.getState()).assertEqual(HandshakeState.AWAITING_AUTHENTICATED);
      expect(events.sent.length).assertEqual(2);
      expect(events.sent[1]).assertEqual('auth-frame');

      await machine.handleText('sealed-ack');
      expect(events.authenticatedCount).assertEqual(1);
      expect(machine.getState()).assertEqual(HandshakeState.READY);

      crypto.openTextValue = 'rpc-payload';
      await machine.handleText('sealed-data');
      expect(events.texts.length).assertEqual(1);
      expect(events.texts[0]).assertEqual('rpc-payload');
    });

    it('v2-handshake-state-machine', 0, async () => {
      const crypto = new FakeHandshakeCrypto();
      crypto.framingValue = HandshakeFraming.V2;
      const events = new RecordingHandshakeEvents();
      const machine = new HandshakeMachine(crypto, events);

      await machine.start();
      expect(events.sent[0]).assertEqual('hello-frame');
      await machine.handleText('ready');
      expect(events.readyAcceptedCount).assertEqual(1);
      expect(events.sent[1]).assertEqual('auth-frame');
      await machine.handleText('sealed-ack');
      expect(events.authenticatedCount).assertEqual(1);
      expect(machine.getState()).assertEqual(HandshakeState.READY);
    });

    it('v2-invalid-ready-is-auth-rejection', 0, async () => {
      const crypto = new FakeHandshakeCrypto();
      crypto.framingValue = HandshakeFraming.V2;
      crypto.readyVerdict = ReadyVerdict.UNEXPECTED;
      const events = new RecordingHandshakeEvents();
      const machine = new HandshakeMachine(crypto, events);

      await machine.start();
      await machine.handleText('not-a-valid-ready');
      expect(events.authRejectedCount).assertEqual(1);
      expect(events.protocolErrorCount).assertEqual(0);
      expect(machine.getState()).assertEqual(HandshakeState.AWAITING_READY);
    });

    it('downgrade-refused-is-protocol-error', 0, async () => {
      const crypto = new FakeHandshakeCrypto();
      crypto.framingValue = HandshakeFraming.LEGACY;
      crypto.readyVerdict = ReadyVerdict.DOWNGRADE_REFUSED;
      const events = new RecordingHandshakeEvents();
      const machine = new HandshakeMachine(crypto, events);

      await machine.start();
      await machine.handleText('legacy-ready');
      expect(events.protocolErrorCount).assertEqual(1);
      expect(events.lastReason.indexOf('refusing legacy') >= 0).assertEqual(true);
      expect(events.authenticatedCount).assertEqual(0);
    });

    it('auth-rejection-versus-protocol-error', 0, async () => {
      const rejectedCrypto = new FakeHandshakeCrypto();
      rejectedCrypto.framingValue = HandshakeFraming.LEGACY;
      const rejectedEvents = new RecordingHandshakeEvents();
      const rejectedMachine = new HandshakeMachine(rejectedCrypto, rejectedEvents);
      await rejectedMachine.start();
      await rejectedMachine.handleText('ready');
      rejectedCrypto.openTextValue = '{"type":"e2ee_error"}';
      rejectedCrypto.authReplyValue = rejectedReply('e2ee_error', 'unauthorized');
      await rejectedMachine.handleText('sealed-error');
      expect(rejectedEvents.authRejectedCount).assertEqual(1);
      expect(rejectedEvents.protocolErrorCount).assertEqual(0);

      const brokenCrypto = new FakeHandshakeCrypto();
      brokenCrypto.framingValue = HandshakeFraming.LEGACY;
      const brokenEvents = new RecordingHandshakeEvents();
      const brokenMachine = new HandshakeMachine(brokenCrypto, brokenEvents);
      await brokenMachine.start();
      await brokenMachine.handleText('ready');
      brokenCrypto.openTextValue = null;
      await brokenMachine.handleText('undecryptable');
      expect(brokenEvents.protocolErrorCount).assertEqual(1);
      expect(brokenEvents.authRejectedCount).assertEqual(0);
    });

    it('binary-after-ready', 0, async () => {
      const harness = await driveToAuthenticated(HandshakeFraming.V2);
      harness.crypto.openBinaryValue = new Uint8Array([1, 2, 3]);
      await harness.machine.handleBinary(new Uint8Array([4, 5, 6]));
      expect(harness.events.binaryCount).assertEqual(1);
    });

    it('machine-seals-text-only-after-ready', 0, async () => {
      const harness = await driveToAuthenticated(HandshakeFraming.V2);
      const sealed = await harness.machine.sealText('{"id":"rpc-1"}');
      expect(sealed).assertEqual('sealed:{"id":"rpc-1"}');

      const notReady = new HandshakeMachine(new FakeHandshakeCrypto(), new RecordingHandshakeEvents());
      const blocked = await notReady.sealText('x');
      expect(blocked === null).assertEqual(true);
    });

    it('consecutive-decrypt-failures-close-channel', 0, async () => {
      const harness = await driveToAuthenticated(HandshakeFraming.V2);
      harness.crypto.openTextValue = null;
      for (let i = 0; i < 5; i++) {
        await harness.machine.handleText('broken');
      }
      expect(harness.events.protocolErrorCount).assertEqual(1);
    });

    it('policy-allows-legacy-only-for-known-unlatched', 0, async () => {
      const latch = new FakeLatchGate();
      latch.value = false;
      const policy = new FramingPolicy('pk', latch);
      await policy.hydrate();
      expect(policy.framingForNextDial()).assertEqual(HandshakeFraming.V2);
      expect(policy.mayUseLegacy()).assertEqual(true);
      expect(policy.helloRefusalIsAuthFailure()).assertEqual(false);
      policy.noteV2HelloRefused();
      expect(policy.framingForNextDial()).assertEqual(HandshakeFraming.LEGACY);
    });

    it('policy-refuses-downgrade-after-latch', 0, async () => {
      const latch = new FakeLatchGate();
      latch.value = true;
      const policy = new FramingPolicy('pk', latch);
      await policy.hydrate();
      expect(policy.mayUseLegacy()).assertEqual(false);
      expect(policy.helloRefusalIsAuthFailure()).assertEqual(true);
      policy.noteV2HelloRefused();
      expect(policy.framingForNextDial()).assertEqual(HandshakeFraming.V2);
    });

    it('policy-unknown-latch-blocks-legacy', 0, async () => {
      const latch = new FakeLatchGate();
      latch.value = null;
      const policy = new FramingPolicy('pk', latch);
      await policy.hydrate();
      expect(policy.mayUseLegacy()).assertEqual(false);
      expect(policy.helloRefusalIsAuthFailure()).assertEqual(false);
      policy.noteV2HelloRefused();
      expect(policy.framingForNextDial()).assertEqual(HandshakeFraming.V2);
    });

    it('policy-latches-after-v2-authenticated', 0, async () => {
      const latch = new FakeLatchGate();
      latch.value = false;
      const policy = new FramingPolicy('pk', latch);
      await policy.hydrate();
      policy.noteV2HelloRefused();
      expect(policy.framingForNextDial()).assertEqual(HandshakeFraming.LEGACY);
      policy.noteV2Authenticated();
      expect(latch.latchCalls.length).assertEqual(1);
      expect(latch.latchCalls[0]).assertEqual('pk');
      expect(policy.framingForNextDial()).assertEqual(HandshakeFraming.V2);
    });
  });
}

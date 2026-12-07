import { describe, it, expect } from '@ohos/hypium';
import { abilityDelegatorRegistry } from '@kit.TestKit';
import { common } from '@kit.AbilityKit';
import {
  DirectRpcClient,
  DirectRpcClientOptions,
  TransportConnectionState
} from '../../../main/ets/core/transport/direct-rpc-client';
import { HandshakeFraming } from '../../../main/ets/core/transport/handshake-types';
import { CallbackLatchGate } from '../../../main/ets/core/transport/latch-gate-adapter';
import { CompatVerdictKind } from '../../../main/ets/core/transport/protocol-version';
import { RpcResponse } from '../../../main/ets/core/transport/rpc-envelope';
import {
  MOCK_DEVICE_TOKEN,
  MOCK_SERVER_ENDPOINT,
  MOCK_SERVER_PUBLIC_KEY_B64
} from '../../../main/ets/core/transport/testing/MockServerFixture';
import { PreferencesKeyValueStore } from '../../../main/ets/core/store/PreferencesKeyValueStore';
import { V2HostLatch } from '../../../main/ets/core/store/V2HostLatch';

/**
 * M0-06 设备测试：连模拟器宿主机 Mock Server（PORT=6769），走 v2→4001→legacy 回退、
 * 鉴权、status.get、worktree.ps。需要 Mock Server 正在运行，且签名就绪才能执行 onDeviceTest。
 */

async function getContext(): Promise<common.Context> {
  const ability = await abilityDelegatorRegistry.getAbilityDelegator().getCurrentTopAbility();
  const ctx: common.Context = ability.context as common.Context;
  console.info(`[device-test] context type=${typeof ctx} filesDir=${ctx?.filesDir}`);
  return ctx;
}

function makeClient(latch: V2HostLatch): DirectRpcClient {
  const options = new DirectRpcClientOptions();
  options.endpoint = MOCK_SERVER_ENDPOINT;
  options.deviceToken = MOCK_DEVICE_TOKEN;
  options.serverPublicKeyB64 = MOCK_SERVER_PUBLIC_KEY_B64;
  const gate = new CallbackLatchGate(
    (): Promise<void> => latch.hydrate(),
    (key: string): boolean | null => latch.isLatched(key),
    (key: string): void => latch.latch(key)
  );
  return new DirectRpcClient(options, gate);
}

export default function transportDeviceTest() {
  describe('transportDevice', () => {
    it('legacy-handshake-auth-rpc-against-mock', 0, async () => {
      const kv: PreferencesKeyValueStore = await PreferencesKeyValueStore.create(await getContext(), 'orca_store_test');
      const latch = new V2HostLatch(kv);
      await latch.hydrate();

      const client = makeClient(latch);
      try {
        await client.connect();
        expect(client.getState()).assertEqual(TransportConnectionState.CONNECTED);
        expect(client.getFraming()).assertEqual(HandshakeFraming.LEGACY);

        const gate = await client.readVersionGate();
        expect(gate.statusReadable).assertTrue();
        expect(gate.verdict.kind).assertEqual(CompatVerdictKind.OK);

        const status: RpcResponse = await client.request('status.get', undefined, 5_000);
        expect(status.ok).assertTrue();

        const worktrees: RpcResponse = await client.request('worktree.ps', undefined, 5_000);
        expect(worktrees.ok).assertTrue();
      } finally {
        client.close();
      }
    });
  });
}

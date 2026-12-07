import { describe, it, expect } from '@ohos/hypium';
import { HostCatalogStore } from '../main/ets/core/store/HostCatalogStore';
import { StoredHostProfile } from '../main/ets/core/store/HostProfile';
import {
  RelayCredentialState,
  RelayCredentialStore,
  RelayPendingRef,
  relayOverlayFromEndpoint
} from '../main/ets/core/store/RelayCredentialStore';
import {
  MobileRelayEndpoint,
  PairingGetEndpointsParams,
  PairingProvisionRelayParams,
  hashRelayCredential
} from '../main/ets/core/relay/relay-contract';
import { RpcClientContract } from '../main/ets/core/transport/rpc-client-contract';
import { RpcErrorInfo, RpcResponse } from '../main/ets/core/transport/rpc-envelope';
import { RelayMaintenanceService } from '../main/ets/features/hosts/RelayMaintenance';
import {
  PairingRandomSource,
  PairingTokenGenerator
} from '../main/ets/features/pairing/PairingService';
import { MemoryKeyValueStore, MemoryRelaySecretStore, MemoryTokenStore } from './StoreTestFakes';

// M4-03B：Relay 凭据轮换与直连升级（内存存储 + 假 RPC 客户端）。

const HOST_ID: string = 'host-1';
const OLD_TOKEN: string = 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA';
const PENDING_TOKEN: string = 'BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB';
const RELAY_HOST_ID: string = 'Yw3NKWbEM2aRElRI';
const NOW: number = 1_800_000_000_000;
const DAY: number = 24 * 3600 * 1000;

class FixedRandomSource implements PairingRandomSource {
  async bytes(length: number): Promise<Uint8Array> {
    const bytes = new Uint8Array(length);
    bytes.fill(0x42);
    return bytes;
  }
}

class FixedTokenGenerator implements PairingTokenGenerator {
  async generate(): Promise<string> {
    return 'abcdefghijklmnopqrstuvwxyz0123456789abcdef01234567';
  }
}

type RpcHandler = (method: string, params?: Object) => RpcResponse;

class MaintenanceFakeClient implements RpcClientContract {
  calls: string[] = [];
  handler: RpcHandler = (method: string, params?: Object): RpcResponse =>
    errorResponse('method_not_found');

  request(method: string, params?: Object, timeoutMs?: number): Promise<RpcResponse> {
    this.calls.push(method);
    return Promise.resolve(this.handler(method, params));
  }

  subscribe(
    method: string,
    params: Object | undefined,
    onEvent: (response: RpcResponse) => void,
    onError: (error: Error) => void,
    timeoutMs?: number
  ): string {
    return 'sub';
  }

  unsubscribe(id: string): void {
  }

  close(): void {
  }

  isConnected(): boolean {
    return true;
  }

  onBinaryFrame(callback: ((bytes: Uint8Array) => void) | null): void {
  }
}

function okResponse(result: Object): RpcResponse {
  const response = new RpcResponse();
  response.ok = true;
  response.result = result;
  return response;
}

function errorResponse(code: string): RpcResponse {
  const response = new RpcResponse();
  response.ok = false;
  const error = new RpcErrorInfo();
  error.code = code;
  error.message = code;
  response.error = error;
  return response;
}

function endpointRecord(): Record<string, Object> {
  const endpoint: Record<string, Object> = {};
  endpoint['v'] = 1;
  endpoint['directorUrl'] = 'https://relay.onorca.dev';
  endpoint['cellUrl'] = 'https://relay-c1.onorca.dev';
  endpoint['assignmentEpoch'] = 7;
  endpoint['relayHostId'] = RELAY_HOST_ID;
  endpoint['e2eeFraming'] = 2;
  return endpoint;
}

function installedRecord(
  reqId: string,
  mode: string,
  version: number,
  expiresAt: number
): Record<string, Object> {
  const installed: Record<string, Object> = {};
  installed['v'] = 1;
  installed['reqId'] = reqId;
  installed['authorizationMode'] = mode;
  installed['currentVersion'] = version;
  installed['resumeExpiresAt'] = expiresAt;
  return installed;
}

function committedResult(installed: Record<string, Object>): Record<string, Object> {
  const status: Record<string, Object> = {};
  status['v'] = 1;
  status['reqId'] = installed['reqId'];
  status['state'] = 'committed';
  status['result'] = installed;
  const result: Record<string, Object> = {};
  result['v'] = 1;
  result['relay'] = endpointRecord();
  result['installStatus'] = status;
  return result;
}

function relayOnlyResult(): Record<string, Object> {
  const result: Record<string, Object> = {};
  result['v'] = 1;
  result['relay'] = endpointRecord();
  return result;
}

function overlayEndpoint(): MobileRelayEndpoint {
  const endpoint = new MobileRelayEndpoint();
  endpoint.directorUrl = 'https://relay.onorca.dev';
  endpoint.cellUrl = 'https://relay-c1.onorca.dev';
  endpoint.assignmentEpoch = 7;
  endpoint.relayHostId = RELAY_HOST_ID;
  return endpoint;
}

class MaintenanceContext {
  kv: MemoryKeyValueStore = new MemoryKeyValueStore();
  tokens: MemoryTokenStore = new MemoryTokenStore();
  secrets: MemoryRelaySecretStore = new MemoryRelaySecretStore();
  hosts: HostCatalogStore = new HostCatalogStore(this.kv, this.tokens);
  relay: RelayCredentialStore = new RelayCredentialStore(this.kv, this.secrets, (): number => NOW);
  service: RelayMaintenanceService;

  constructor() {
    this.service = new RelayMaintenanceService(
      this.relay, this.hosts, new FixedTokenGenerator(), new FixedRandomSource(),
      (): number => NOW);
  }

  async seedHost(): Promise<void> {
    const host = new StoredHostProfile();
    host.id = HOST_ID;
    host.name = 'Host One';
    host.endpoint = 'ws://192.168.1.10:6768';
    host.publicKeyB64 = 'AAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8=';
    host.lastConnected = NOW;
    await this.hosts.saveHost(host);
  }

  async seedCredential(expiresAt: number, version: number): Promise<void> {
    await this.relay.writeInstalledCredential(
      HOST_ID, OLD_TOKEN, hashRelayCredential(OLD_TOKEN), version, expiresAt,
      relayOverlayFromEndpoint(overlayEndpoint()));
  }
}

function rotationHandler(version: number): RpcHandler {
  let installed: Record<string, Object> | null = null;
  return (method: string, params?: Object): RpcResponse => {
    if (method === 'pairing.provisionRelay') {
      const provision = params as PairingProvisionRelayParams;
      installed = installedRecord(provision.reqId, 'relay-basis', version, NOW + 30 * DAY);
      return okResponse(installed);
    }
    if (method === 'pairing.getEndpoints') {
      if (installed === null) {
        return errorResponse('not_found');
      }
      return okResponse(committedResult(installed));
    }
    return errorResponse('method_not_found');
  };
}

export default function relayMaintenanceTest() {
  describe('relayMaintenance', () => {
    it('rotation-promotes-pending-and-keeps-grace', 0, async () => {
      const ctx = new MaintenanceContext();
      await ctx.seedCredential(NOW + DAY, 1);
      const client = new MaintenanceFakeClient();
      client.handler = rotationHandler(2);
      await ctx.service.onConnected(HOST_ID, client, 'relay');

      const credential = await ctx.relay.readCredential(HOST_ID);
      expect(credential.state).assertEqual(RelayCredentialState.OK);
      expect(credential.credential === null ? '' : credential.credential.currentToken === OLD_TOKEN)
        .assertFalse();
      expect(credential.credential === null ? '' : (credential.credential.graceToken ?? ''))
        .assertEqual(OLD_TOKEN);
      expect(credential.credential === null ? 0 : credential.credential.current.version)
        .assertEqual(2);
      const metadata = await ctx.relay.readCredentialMetadata(HOST_ID);
      expect(metadata === null ? true : metadata.pending !== undefined).assertFalse();
      expect(metadata === null ? 0 : (metadata.grace === undefined ? 0 : metadata.grace.version))
        .assertEqual(1);
      expect(await ctx.relay.readCredentialToken(HOST_ID, 'pending') === null).assertTrue();
    });

    it('rotation-not-due-makes-no-calls', 0, async () => {
      const ctx = new MaintenanceContext();
      await ctx.seedCredential(NOW + 30 * DAY, 1);
      const client = new MaintenanceFakeClient();
      await ctx.service.onConnected(HOST_ID, client, 'relay');
      expect(client.calls.length).assertEqual(0);
    });

    it('direct-upgrade-installs-credential-without-switching', 0, async () => {
      const ctx = new MaintenanceContext();
      await ctx.seedHost();
      const client = new MaintenanceFakeClient();
      let installed: Record<string, Object> | null = null;
      client.handler = (method: string, params?: Object): RpcResponse => {
        if (method === 'pairing.getEndpoints') {
          const query = params as PairingGetEndpointsParams;
          if (query.installReqId === undefined) {
            return okResponse(relayOnlyResult());
          }
          if (installed === null) {
            return errorResponse('not_found');
          }
          return okResponse(committedResult(installed));
        }
        if (method === 'pairing.provisionRelay') {
          const provision = params as PairingProvisionRelayParams;
          installed = installedRecord(
            provision.reqId, 'authenticated-direct', 1, NOW + 30 * DAY);
          return okResponse(installed);
        }
        return errorResponse('method_not_found');
      };
      await ctx.service.onConnected(HOST_ID, client, 'lan');
      const credential = await ctx.relay.readCredential(HOST_ID);
      expect(credential.state).assertEqual(RelayCredentialState.OK);
      const overlay = await ctx.relay.readOverlayEntry(HOST_ID);
      expect(overlay === null ? false : overlay.relay !== undefined).assertTrue();
      expect(await ctx.relay.readDirectUpgrade(HOST_ID) === null).assertTrue();
      expect(await ctx.relay.readUpgradeToken(HOST_ID) === null).assertTrue();
    });

    it('direct-upgrade-unsupported-leaves-no-partial-state', 0, async () => {
      const ctx = new MaintenanceContext();
      await ctx.seedHost();
      const client = new MaintenanceFakeClient();
      client.handler = (method: string, params?: Object): RpcResponse =>
        errorResponse('method_not_found');
      await ctx.service.onConnected(HOST_ID, client, 'lan');
      expect((await ctx.relay.readCredential(HOST_ID)).state)
        .assertEqual(RelayCredentialState.NONE);
      expect(await ctx.relay.readDirectUpgrade(HOST_ID) === null).assertTrue();
    });

    it('existing-pending-is-promoted-with-same-reqid', 0, async () => {
      const ctx = new MaintenanceContext();
      await ctx.seedCredential(NOW + 30 * DAY, 1);
      const metadata = await ctx.relay.readCredentialMetadata(HOST_ID);
      if (metadata !== null) {
        const pending = new RelayPendingRef();
        pending.hash = hashRelayCredential(PENDING_TOKEN);
        pending.reqId = 'rotate-pending';
        metadata.pending = pending;
        await ctx.relay.writeCredentialToken(HOST_ID, 'pending', PENDING_TOKEN);
        await ctx.relay.updateCredentialMetadata(metadata);
      }
      const client = new MaintenanceFakeClient();
      let seenReqId: string = '';
      client.handler = (method: string, params?: Object): RpcResponse => {
        if (method === 'pairing.provisionRelay') {
          const provision = params as PairingProvisionRelayParams;
          seenReqId = provision.reqId;
          return okResponse(installedRecord(
            provision.reqId, 'relay-basis', 2, NOW + 30 * DAY));
        }
        if (method === 'pairing.getEndpoints') {
          return okResponse(committedResult(
            installedRecord(seenReqId, 'relay-basis', 2, NOW + 30 * DAY)));
        }
        return errorResponse('method_not_found');
      };
      await ctx.service.onConnected(HOST_ID, client, 'relay');
      expect(seenReqId).assertEqual('rotate-pending');
      const credential = await ctx.relay.readCredential(HOST_ID);
      expect(credential.credential === null ? '' : credential.credential.currentToken)
        .assertEqual(PENDING_TOKEN);
      expect(credential.credential === null ? '' : (credential.credential.graceToken ?? ''))
        .assertEqual(OLD_TOKEN);
    });
  });
}

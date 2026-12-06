/**
 * 配对运行时装配：Preferences + Asset + v2 latch + DirectRpcClient + Relay 传输。
 * 设备侧单例，避免多个 Preferences 实例并发访问同一存储。
 */
import { common } from '@kit.AbilityKit';
import { asset } from '@kit.AssetStoreKit';
import { secureRandomBytes } from '../../core/crypto/random';
import { AssetDeviceTokenStore } from '../../core/store/AssetDeviceTokenStore';
import { AssetRelaySecretStore } from '../../core/store/AssetRelaySecretStore';
import { HostCatalogStore } from '../../core/store/HostCatalogStore';
import { RelayCredentialStore } from '../../core/store/RelayCredentialStore';
import { KeyValueStore } from '../../core/store/KeyValueStore';
import { PreferencesKeyValueStore } from '../../core/store/PreferencesKeyValueStore';
import { V2HostLatch } from '../../core/store/V2HostLatch';
import { CallbackLatchGate } from '../../core/transport/latch-gate-adapter';
import { V2HandshakeCrypto } from '../../core/transport/v2-handshake';
import { HandshakeCrypto } from '../../core/transport/handshake-types';
import { RelayHandshakeCryptoFactory } from '../../core/relay/relay-link';
import { RelayHttpClient } from '../../core/relay/relay-director';
import { NetworkRelayHttp } from '../../core/relay/network-relay-http';
import { RelaySocket, RelaySocketFactory } from '../../core/relay/relay-socket';
import { WebSocketRelaySocket } from '../../core/relay/websocket-relay-socket';
import { PairingOffer } from './PairingOffer';
import { RelayPairingCredential, PairingRelay } from '../../core/relay/relay-contract';
import { DirectPairingConnector } from './DirectPairingConnector';
import { RelayRecoveryArgs, recoverPendingRelayPairing } from './RelayPairingRecovery';
import { RelayPairingConnector } from './RelayPairingConnector';
import {
  PAIRING_OVERALL_TIMEOUT_MS,
  PairingConnector,
  PairingRandomSource,
  PairingService,
  PairingTokenGenerator,
  RelayPairingConnectorFactory
} from './PairingService';
import { HostConnectionManager } from '../hosts/HostConnectionManager';
import { RelayMaintenanceService } from '../hosts/RelayMaintenance';
import { NotificationCoordinator } from '../notifications/NotificationCoordinator';
import { retryPendingHostCleanups } from '../hosts/HostRemoval';
import { WorktreeStore } from '../worktrees/WorktreeStore';

const PAIRING_TOKEN_BYTES: number = 24;

class SecurePairingTokenGenerator implements PairingTokenGenerator {
  async generate(): Promise<string> {
    const bytes = await secureRandomBytes(PAIRING_TOKEN_BYTES);
    let hex: string = '';
    for (let i = 0; i < bytes.length; i++) {
      const value: number = bytes[i];
      hex += value < 16 ? `0${value.toString(16)}` : value.toString(16);
    }
    return hex;
  }
}

class SecurePairingRandomSource implements PairingRandomSource {
  bytes(length: number): Promise<Uint8Array> {
    return secureRandomBytes(length);
  }
}

export class PairingRuntime {
  kv: KeyValueStore;
  hosts: HostCatalogStore;
  relay: RelayCredentialStore;
  service: PairingService;
  connections: HostConnectionManager;
  worktrees: WorktreeStore;
  notifications: NotificationCoordinator;
  relaySocketFactory: RelaySocketFactory;
  relayCryptoFactory: RelayHandshakeCryptoFactory;
  relayHttp: RelayHttpClient;

  constructor(
    kv: KeyValueStore,
    hosts: HostCatalogStore,
    relay: RelayCredentialStore,
    service: PairingService,
    connections: HostConnectionManager,
    worktrees: WorktreeStore,
    notifications: NotificationCoordinator,
    relaySocketFactory: RelaySocketFactory,
    relayCryptoFactory: RelayHandshakeCryptoFactory,
    relayHttp: RelayHttpClient
  ) {
    this.kv = kv;
    this.hosts = hosts;
    this.relay = relay;
    this.service = service;
    this.connections = connections;
    this.worktrees = worktrees;
    this.notifications = notifications;
    this.relaySocketFactory = relaySocketFactory;
    this.relayCryptoFactory = relayCryptoFactory;
    this.relayHttp = relayHttp;
  }
}

let cachedRuntime: Promise<PairingRuntime> | null = null;

export function getPairingRuntime(context: common.Context): Promise<PairingRuntime> {
  if (cachedRuntime !== null) {
    return cachedRuntime;
  }
  const created: Promise<PairingRuntime> = createRuntime(context);
  cachedRuntime = created.catch((error: Error): PairingRuntime => {
    cachedRuntime = null;
    throw error;
  });
  return cachedRuntime;
}

async function createRuntime(context: common.Context): Promise<PairingRuntime> {
  const kv: KeyValueStore = await PreferencesKeyValueStore.create(context);
  const tokens = new AssetDeviceTokenStore(asset.Accessibility.DEVICE_UNLOCKED);
  const hosts = new HostCatalogStore(kv, tokens);
  const relay = new RelayCredentialStore(
    kv,
    new AssetRelaySecretStore(asset.Accessibility.DEVICE_UNLOCKED)
  );
  const latch = new V2HostLatch(kv);
  const latchGate = new CallbackLatchGate(
    (): Promise<void> => latch.hydrate(),
    (key: string): boolean | null => latch.isLatched(key),
    (key: string): void => latch.latch(key)
  );
  const relaySocketFactory: RelaySocketFactory =
    (): RelaySocket => new WebSocketRelaySocket();
  const relayCryptoFactory: RelayHandshakeCryptoFactory =
    (publicKeyB64: string, deviceToken: string, relayHostId: string): HandshakeCrypto =>
      new V2HandshakeCrypto(publicKeyB64, deviceToken, relayHostId);
  const relayHttp: RelayHttpClient = new NetworkRelayHttp();
  const relayConnectorFactory: RelayPairingConnectorFactory =
    (offer: PairingOffer, relayEndpoint: PairingRelay, credential: RelayPairingCredential,
      onRelayMoved: (relay: PairingRelay) => Promise<void>): PairingConnector =>
      new RelayPairingConnector(
        relayEndpoint, credential, relaySocketFactory, relayCryptoFactory, onRelayMoved);
  const connector = new DirectPairingConnector(latchGate);
  const tokenGenerator = new SecurePairingTokenGenerator();
  const service = new PairingService(
    connector,
    hosts,
    tokenGenerator,
    (): number => Date.now(),
    PAIRING_OVERALL_TIMEOUT_MS,
    relay,
    relayConnectorFactory,
    new SecurePairingRandomSource()
  );
  const relayMaintenance = new RelayMaintenanceService(
    relay, hosts, tokenGenerator, new SecurePairingRandomSource(), (): number => Date.now());
  const connections = new HostConnectionManager(
    hosts, tokens, latchGate, (): number => Date.now(),
    relay, relaySocketFactory, relayCryptoFactory, relayHttp, relayMaintenance);
  connections.startNetworkMonitoring(context);
  const worktrees = new WorktreeStore(connections);
  const notifications = new NotificationCoordinator(
    connections, worktrees, kv, context.applicationInfo.name);
  notifications.start();
  await hosts.ensureSchemaVersion();
  await retryPendingHostCleanups(kv, hosts, relay).catch((): void => {});
  // 崩溃恢复在后台执行，不阻塞首页；journal 不存在时立即返回。
  const recovery = new RelayRecoveryArgs();
  recovery.relayStore = relay;
  recovery.hosts = hosts;
  recovery.tokenGenerator = tokenGenerator;
  recovery.connectorFactory = relayConnectorFactory;
  recovery.now = (): number => Date.now();
  recoverPendingRelayPairing(recovery).catch((): void => {});
  return new PairingRuntime(
    kv, hosts, relay, service, connections, worktrees, notifications,
    relaySocketFactory, relayCryptoFactory, relayHttp
  );
}

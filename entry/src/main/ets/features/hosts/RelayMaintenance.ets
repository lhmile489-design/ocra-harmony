/**
 * Relay 维护（M4-03B）：凭据轮换与直连升级 Relay。
 * - 轮换：current 距到期 ≤7 天或存在 pending 时，按 pending → provisionRelay → getEndpoints committed → 提升；
 * - 升级：直连在线且无 Relay 凭据时，用 pairing.getEndpoints 探测宿主 Relay endpoint，安装凭据但不切换当前路径。
 * 所有 RPC 走逻辑客户端；失败保留 pending/升级 journal，等待下次重连/轮询重试。
 */
import { base64UrlEncode } from '../../core/crypto/pure-bytes';
import { sha256Utf8 } from '../../core/crypto/sha256';
import { ConnectionLogStore } from '../../core/diagnostics/ConnectionLogStore';
import {
  DeviceCredentialInstalled,
  MobileRelayEndpoint,
  PairingGetEndpointsParams,
  PairingGetEndpointsResult,
  buildPairingProvisionRelayParams,
  parseDeviceCredentialInstalled,
  parsePairingGetEndpointsResult
} from '../../core/relay/relay-contract';
import { RpcClientContract } from '../../core/transport/rpc-client-contract';
import { RpcResponse } from '../../core/transport/rpc-envelope';
import { HostCatalogStore } from '../../core/store/HostCatalogStore';
import { StoredHostProfile } from '../../core/store/HostProfile';
import {
  RelayCredential,
  RelayCredentialMetadata,
  RelayCredentialRef,
  RelayCredentialState,
  RelayCredentialStore,
  RelayDirectUpgrade,
  RelayPendingRef,
  relayOverlayFromEndpoint
} from '../../core/store/RelayCredentialStore';
import { PairingRandomSource, PairingTokenGenerator } from '../pairing/PairingService';

const ROTATION_WINDOW_MS: number = 7 * 24 * 3600 * 1000;
const MAINTENANCE_INTERVAL_MS: number = 60 * 60 * 1000;
const MAINTENANCE_REQUEST_TIMEOUT_MS: number = 10_000;

class ProvisionedRelay {
  installed: DeviceCredentialInstalled | null = null;
  endpoint: MobileRelayEndpoint | null = null;
}

export class RelayMaintenanceService {
  private relayStore: RelayCredentialStore;
  private hosts: HostCatalogStore;
  private tokenGenerator: PairingTokenGenerator;
  private randomSource: PairingRandomSource;
  private now: () => number;
  private lastRun: Map<string, number> = new Map<string, number>();
  private running: Set<string> = new Set<string>();

  constructor(
    relayStore: RelayCredentialStore,
    hosts: HostCatalogStore,
    tokenGenerator: PairingTokenGenerator,
    randomSource: PairingRandomSource,
    now: () => number = (): number => Date.now()
  ) {
    this.relayStore = relayStore;
    this.hosts = hosts;
    this.tokenGenerator = tokenGenerator;
    this.randomSource = randomSource;
    this.now = now;
  }

  /** 连接建立后立即检查；失败不向调用方抛出。 */
  async onConnected(hostId: string, client: RpcClientContract, path: string): Promise<void> {
    await this.run(hostId, client, path);
  }

  /** 轮询节流：同一主机最多每小时一次。 */
  async onPoll(hostId: string, client: RpcClientContract, path: string): Promise<void> {
    const last: number = this.lastRun.get(hostId) ?? 0;
    if (this.now() - last < MAINTENANCE_INTERVAL_MS) {
      return;
    }
    await this.run(hostId, client, path);
  }

  private async run(hostId: string, client: RpcClientContract, path: string): Promise<void> {
    if (this.running.has(hostId)) {
      return;
    }
    this.running.add(hostId);
    this.lastRun.set(hostId, this.now());
    try {
      if (path !== 'relay') {
        await this.maybeUpgrade(hostId, client);
      }
      await this.maybeRotate(hostId, client);
    } catch (error) {
      ConnectionLogStore.record(
        hostId, 'warn', 'Relay maintenance failed', (error as Error).message,
        'relay-credential-rotation');
    } finally {
      this.running.delete(hostId);
    }
  }

  private async maybeRotate(hostId: string, client: RpcClientContract): Promise<void> {
    const read = await this.relayStore.readCredential(hostId);
    if (read.state !== RelayCredentialState.OK || read.credential === null) {
      return;
    }
    const credential: RelayCredential = read.credential;
    const due: boolean = credential.pending !== undefined ||
      credential.current.expiresAt - this.now() <= ROTATION_WINDOW_MS;
    if (!due) {
      return;
    }
    let pendingToken: string = '';
    let pending: RelayPendingRef;
    if (credential.pending !== undefined) {
      if (credential.pendingToken === undefined) {
        // pending 元数据存在但 Asset 读不到：等待解锁/下次重试，不生成第二个 reqId。
        return;
      }
      pendingToken = credential.pendingToken;
      pending = credential.pending;
    } else {
      pendingToken = await this.randomBase64Url(32);
      pending = new RelayPendingRef();
      pending.hash = base64UrlEncode(sha256Utf8(pendingToken));
      pending.reqId = `rotate-${await this.randomBase64Url(16)}`;
      const metadata: RelayCredentialMetadata | null =
        await this.relayStore.readCredentialMetadata(hostId);
      if (metadata === null) {
        return;
      }
      metadata.pending = pending;
      await this.relayStore.writeCredentialToken(hostId, 'pending', pendingToken);
      await this.relayStore.updateCredentialMetadata(metadata);
    }

    const provisioned: ProvisionedRelay | null = await this.provisionAndConfirm(
      client, pending.reqId, pending.hash, credential.current.hash);
    if (provisioned === null || provisioned.installed === null) {
      ConnectionLogStore.record(
        hostId, 'warn', 'Relay credential rotation deferred', `v${credential.current.version}`,
        'relay-credential-rotation');
      return;
    }
    const metadata: RelayCredentialMetadata | null =
      await this.relayStore.readCredentialMetadata(hostId);
    if (metadata === null) {
      return;
    }
    const grace = new RelayCredentialRef();
    grace.hash = credential.current.hash;
    grace.version = credential.current.version;
    grace.expiresAt = provisioned.installed.graceExpiresAt === undefined
      ? credential.current.expiresAt : provisioned.installed.graceExpiresAt;
    const next = new RelayCredentialRef();
    next.hash = pending.hash;
    next.version = provisioned.installed.currentVersion;
    next.expiresAt = provisioned.installed.resumeExpiresAt;

    await this.relayStore.writeCredentialToken(hostId, 'grace', credential.currentToken);
    await this.relayStore.writeCredentialToken(hostId, 'current', pendingToken);
    await this.relayStore.deleteCredentialToken(hostId, 'pending');
    metadata.grace = grace;
    metadata.current = next;
    metadata.pending = undefined;
    await this.relayStore.updateCredentialMetadata(metadata);
    if (provisioned.endpoint !== null) {
      try {
        await this.relayStore.upsertOverlay(
          hostId, relayOverlayFromEndpoint(provisioned.endpoint));
      } catch (error) {
        // 路由缓存写入失败不影响凭据轮换。
      }
    }
    ConnectionLogStore.record(
      hostId, 'success', 'Relay credential rotated',
      `v${next.version}`, 'relay-credential-rotation');
  }

  private async maybeUpgrade(hostId: string, client: RpcClientContract): Promise<void> {
    const read = await this.relayStore.readCredential(hostId);
    if (read.state === RelayCredentialState.OK || read.state === RelayCredentialState.UNAVAILABLE) {
      return;
    }
    const overlay = await this.relayStore.readOverlayEntry(hostId);
    if (overlay !== null && overlay.relay !== undefined) {
      return;
    }
    let upgrade: RelayDirectUpgrade | null = await this.relayStore.readDirectUpgrade(hostId);
    let pendingToken: string | null = null;
    if (upgrade !== null) {
      pendingToken = await this.relayStore.readUpgradeToken(hostId);
      if (pendingToken === null) {
        await this.relayStore.clearDirectUpgrade(hostId).catch((): void => {});
        return;
      }
    } else {
      const endpoints: PairingGetEndpointsResult | null =
        await this.getEndpoints(client, undefined);
      if (endpoints === null || endpoints.relay === null) {
        ConnectionLogStore.record(
          hostId, 'info', 'Relay direct upgrade unavailable',
          endpoints === null ? 'pairing.getEndpoints failed' : 'relay endpoint not offered',
          'relay-direct-upgrade');
        return;
      }
      pendingToken = await this.randomBase64Url(32);
      upgrade = new RelayDirectUpgrade();
      upgrade.hostId = hostId;
      upgrade.reqId = `upgrade-${await this.randomBase64Url(16)}`;
      upgrade.pendingResumeTokenHash = base64UrlEncode(sha256Utf8(pendingToken));
      upgrade.createdAt = this.now();
      await this.relayStore.writeDirectUpgrade(upgrade, pendingToken);
    }

    const provisioned: ProvisionedRelay | null = await this.provisionAndConfirm(
      client, upgrade.reqId, upgrade.pendingResumeTokenHash, undefined);
    if (provisioned === null || provisioned.installed === null || provisioned.endpoint === null) {
      ConnectionLogStore.record(
        hostId, 'info', 'Relay direct upgrade deferred', '', 'relay-direct-upgrade');
      return;
    }
    const hosts: StoredHostProfile[] | null = await this.hosts.loadHosts();
    if (hosts === null) {
      // 主机列表暂时不可读：保留升级 journal，下次重试，不误清。
      return;
    }
    let exists: boolean = false;
    for (let i = 0; i < hosts.length; i++) {
      if (hosts[i].id === hostId) {
        exists = true;
        break;
      }
    }
    if (!exists) {
      await this.relayStore.clearDirectUpgrade(hostId).catch((): void => {});
      return;
    }
    await this.relayStore.writeInstalledCredential(
      hostId,
      pendingToken,
      upgrade.pendingResumeTokenHash,
      provisioned.installed.currentVersion,
      provisioned.installed.resumeExpiresAt,
      relayOverlayFromEndpoint(provisioned.endpoint)
    );
    await this.relayStore.clearDirectUpgrade(hostId).catch((): void => {});
    ConnectionLogStore.record(
      hostId, 'success', 'Relay credential installed from direct path',
      `v${provisioned.installed.currentVersion}`, 'relay-direct-upgrade');
  }

  private async provisionAndConfirm(
    client: RpcClientContract,
    reqId: string,
    hash: string,
    expectedCurrentHash: string | undefined
  ): Promise<ProvisionedRelay | null> {
    const params = buildPairingProvisionRelayParams(reqId, hash, expectedCurrentHash);
    if (params === null) {
      return null;
    }
    const provision: RpcResponse = await client.request(
      'pairing.provisionRelay', params, MAINTENANCE_REQUEST_TIMEOUT_MS);
    if (!provision.ok) {
      return null;
    }
    const installed: DeviceCredentialInstalled | null =
      parseDeviceCredentialInstalled(provision.result as Object);
    if (installed === null || installed.reqId !== reqId) {
      return null;
    }
    const endpoints: PairingGetEndpointsResult | null = await this.getEndpoints(client, reqId);
    if (endpoints === null || endpoints.installStatus === undefined ||
      endpoints.installStatus.state !== 'committed' ||
      endpoints.installStatus.result === undefined ||
      JSON.stringify(endpoints.installStatus.result) !== JSON.stringify(installed) ||
      endpoints.relay === null) {
      return null;
    }
    const result = new ProvisionedRelay();
    result.installed = installed;
    result.endpoint = endpoints.relay;
    return result;
  }

  private async getEndpoints(
    client: RpcClientContract,
    installReqId: string | undefined
  ): Promise<PairingGetEndpointsResult | null> {
    const params = new PairingGetEndpointsParams();
    if (installReqId !== undefined) {
      params.installReqId = installReqId;
    }
    const response: RpcResponse = await client.request(
      'pairing.getEndpoints', params, MAINTENANCE_REQUEST_TIMEOUT_MS);
    if (!response.ok) {
      return null;
    }
    return parsePairingGetEndpointsResult(response.result as Object);
  }

  private async randomBase64Url(length: number): Promise<string> {
    const bytes: Uint8Array = await this.randomSource.bytes(length);
    return base64UrlEncode(bytes);
  }
}

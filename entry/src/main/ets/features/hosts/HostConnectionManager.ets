/**
 * 主机连接管理器（M1-05；M4-03A 逻辑连接层与直连→Relay 回退）。
 * 启动自动连接最近 3 台（lastConnected 降序）；失败按指数退避重连；
 * 鉴权失败停止重试；协议不兼容进入 PROTOCOL_BLOCKED 并保留连接（F16）。
 * 直连不可达且存在 Relay 凭据时自动改走 Relay；逻辑客户端在路径切换时重建订阅、不重放在途请求。
 */
import {
  AuthRejectedError,
  DirectRpcClient,
  DirectRpcClientOptions
} from '../../core/transport/direct-rpc-client';
import { LatchGate } from '../../core/transport/handshake-policy';
import { RpcClientContract } from '../../core/transport/rpc-client-contract';
import { RpcResponse } from '../../core/transport/rpc-envelope';
import { LogicalPath, LogicalRpcClient } from '../../core/transport/logical-rpc-client';
import { announceClientCapabilities } from '../../core/transport/client-capabilities';
import {
  ConnectionPath,
  directPathForEndpoint,
  directProbeTimeoutMs
} from '../../core/transport/connection-path';
import { DeviceTokenStore } from '../../core/store/DeviceTokenStore';
import { HostCatalogStore } from '../../core/store/HostCatalogStore';
import { StoredHostProfile } from '../../core/store/HostProfile';
import { RelayCredentialState, RelayCredentialStore } from '../../core/store/RelayCredentialStore';
import { ConnectionLogStore } from '../../core/diagnostics/ConnectionLogStore';
import { RelayHandshakeCryptoFactory, RelayOuterError } from '../../core/relay/relay-link';
import { RelayHttpClient } from '../../core/relay/relay-director';
import { RelayCredentialMismatchError } from '../../core/relay/relay-rpc-client';
import { RelayCloseKind } from '../../core/relay/relay-contract';
import { RelaySocketFactory } from '../../core/relay/relay-socket';
import { RelayHostConnectionArgs, connectHostViaRelay } from './RelayHostConnection';
import { RelayMaintenanceService } from './RelayMaintenance';
import { connection } from '@kit.NetworkKit';
import { common } from '@kit.AbilityKit';
import {
  HostStatusInfo,
  blockKindLabel,
  isProtocolBlocked,
  parseHostStatus
} from './HostStatus';

export enum HostConnectionState {
  OFFLINE = 'offline',
  CONNECTING = 'connecting',
  ONLINE = 'online',
  AUTH_FAILED = 'auth-failed',
  PROTOCOL_BLOCKED = 'protocol-blocked',
  ERROR = 'error'
}

export class HostConnectionSnapshot {
  hostId: string = '';
  state: HostConnectionState = HostConnectionState.OFFLINE;
  path: string = '';
  appVersion?: string;
  machineName?: string;
  hostPlatform?: string;
  blockKind: string = '';
  statusReadable: boolean = false;
  lastError: string = '';
}

class HostConnectionEntry {
  host: StoredHostProfile;
  client: LogicalRpcClient | null = null;
  state: HostConnectionState = HostConnectionState.OFFLINE;
  snapshot: HostConnectionSnapshot = new HostConnectionSnapshot();
  generation: number = 0;
  retryCount: number = 0;
  retryTimer: number = 0;
  pollTimer: number = 0;
  directProbeTimer: number = 0;
  probeInFlight: boolean = false;
  relaySince: number = 0;
  manualDisconnect: boolean = false;

  constructor(host: StoredHostProfile) {
    this.host = host;
    this.snapshot.hostId = host.id;
  }
}

class PhysicalConnection {
  client: RpcClientContract | null = null;
  path: string = '';
  status: HostStatusInfo | null = null;
}

export type HostConnectionListener = () => void;

const AUTO_CONNECT_LIMIT: number = 3;
const POLL_INTERVAL_MS: number = 15_000;
const STATUS_TIMEOUT_MS: number = 5_000;
const DIRECT_RETURN_PROBE_INTERVAL_MS: number = 15_000;

export class HostConnectionManager {
  private hostsStore: HostCatalogStore;
  private tokens: DeviceTokenStore;
  private latch: LatchGate;
  private now: () => number;
  private relayStore: RelayCredentialStore | null;
  private relaySocketFactory: RelaySocketFactory | null;
  private relayCryptoFactory: RelayHandshakeCryptoFactory | null;
  private relayHttp: RelayHttpClient | null;
  private relayMaintenance: RelayMaintenanceService | null;
  private entries: Map<string, HostConnectionEntry> = new Map<string, HostConnectionEntry>();
  private listeners: HostConnectionListener[] = [];
  private netConnection: connection.NetConnection | null = null;
  private networkTimer: number = 0;

  constructor(
    hostsStore: HostCatalogStore,
    tokens: DeviceTokenStore,
    latch: LatchGate,
    now: () => number = (): number => Date.now(),
    relayStore: RelayCredentialStore | null = null,
    relaySocketFactory: RelaySocketFactory | null = null,
    relayCryptoFactory: RelayHandshakeCryptoFactory | null = null,
    relayHttp: RelayHttpClient | null = null,
    relayMaintenance: RelayMaintenanceService | null = null
  ) {
    this.hostsStore = hostsStore;
    this.tokens = tokens;
    this.latch = latch;
    this.now = now;
    this.relayStore = relayStore;
    this.relaySocketFactory = relaySocketFactory;
    this.relayCryptoFactory = relayCryptoFactory;
    this.relayHttp = relayHttp;
    this.relayMaintenance = relayMaintenance;
  }

  subscribe(listener: HostConnectionListener): void {
    if (this.listeners.indexOf(listener) < 0) {
      this.listeners.push(listener);
    }
  }

  unsubscribe(listener: HostConnectionListener): void {
    const index: number = this.listeners.indexOf(listener);
    if (index >= 0) {
      this.listeners.splice(index, 1);
    }
  }

  private notify(): void {
    const current: HostConnectionListener[] = this.listeners.slice();
    for (let i = 0; i < current.length; i++) {
      current[i]();
    }
  }

  /** 应用启动或主机列表变化时调用；只自动连接最近 3 台。 */
  start(hosts: StoredHostProfile[]): void {
    const sorted: StoredHostProfile[] = hosts.slice();
    sorted.sort((a: StoredHostProfile, b: StoredHostProfile): number =>
      b.lastConnected - a.lastConnected);
    for (let i = 0; i < sorted.length; i++) {
      const host: StoredHostProfile = sorted[i];
      let entry: HostConnectionEntry | undefined = this.entries.get(host.id);
      if (entry === undefined) {
        entry = new HostConnectionEntry(host);
        this.entries.set(host.id, entry);
        this.applySnapshot(entry);
      } else {
        entry.host = host;
      }
      if (i < AUTO_CONNECT_LIMIT && entry.state === HostConnectionState.OFFLINE &&
        entry.retryTimer === 0) {
        this.connectEntry(entry);
      }
    }
    this.notify();
  }

  getClient(hostId: string): LogicalRpcClient | null {
    const entry: HostConnectionEntry | undefined = this.entries.get(hostId);
    if (entry === undefined || entry.state !== HostConnectionState.ONLINE) {
      return null;
    }
    return entry.client;
  }

  getSnapshot(hostId: string): HostConnectionSnapshot | null {
    const entry: HostConnectionEntry | undefined = this.entries.get(hostId);
    return entry === undefined ? null : entry.snapshot;
  }

  getSnapshots(): HostConnectionSnapshot[] {
    const result: HostConnectionSnapshot[] = [];
    this.entries.forEach((entry: HostConnectionEntry): void => {
      result.push(entry.snapshot);
    });
    return result;
  }

  reconnect(hostId: string): void {
    const entry: HostConnectionEntry | undefined = this.entries.get(hostId);
    if (entry === undefined) {
      return;
    }
    entry.manualDisconnect = false;
    entry.retryCount = 0;
    this.connectEntry(entry);
  }

  disconnect(hostId: string): void {
    const entry: HostConnectionEntry | undefined = this.entries.get(hostId);
    if (entry === undefined) {
      return;
    }
    entry.manualDisconnect = true;
    entry.generation += 1;
    this.clearTimers(entry);
    this.closeLogical(entry);
    entry.state = HostConnectionState.OFFLINE;
    entry.snapshot.lastError = '';
    entry.snapshot.blockKind = '';
    entry.snapshot.path = '';
    this.applySnapshot(entry);
    this.notify();
  }

  remove(hostId: string): void {
    const entry: HostConnectionEntry | undefined = this.entries.get(hostId);
    if (entry === undefined) {
      return;
    }
    entry.generation += 1;
    this.clearTimers(entry);
    this.closeLogical(entry);
    this.entries.delete(hostId);
    this.notify();
  }

  /** 编辑保存后更新地址/名称并重连。 */
  updateHost(host: StoredHostProfile): void {
    const entry: HostConnectionEntry | undefined = this.entries.get(host.id);
    if (entry === undefined) {
      this.entries.set(host.id, new HostConnectionEntry(host));
      this.notify();
      return;
    }
    entry.host = host;
    entry.manualDisconnect = false;
    entry.retryCount = 0;
    this.connectEntry(entry);
  }

  /** M3-06：监听系统网络变化；变化后主动重连非手动/非鉴权失败/非协议拦截主机。 */
  startNetworkMonitoring(context: common.Context): void {
    if (this.netConnection !== null) {
      return;
    }
    try {
      const net = connection.createNetConnection();
      net.register((): void => {});
      net.on('netAvailable', (): void => { this.scheduleNetworkRecovery(); });
      net.on('netLost', (): void => { this.scheduleNetworkRecovery(); });
      net.on('netCapabilitiesChange', (): void => { this.scheduleNetworkRecovery(); });
      this.netConnection = net;
    } catch (error) {
      // 网络监听不可用时仍可前台重连。
    }
  }

  /** M3-06：回到前台立即检查；非保护状态重连，锁屏令牌不可读时保持可重试错误。 */
  onAppForeground(): void {
    ConnectionLogStore.record('app', 'info', 'App returned to foreground', '', 'app-resumed');
    this.entries.forEach((entry: HostConnectionEntry): void => {
      if (this.canRecover(entry)) {
        this.connectEntry(entry);
      }
    });
  }

  /** M3-06：后台不保活；只记录事件，释放由系统决定。 */
  onAppBackground(): void {
    ConnectionLogStore.record('app', 'info', 'App went to background', '', 'app-backgrounded');
    this.entries.forEach((entry: HostConnectionEntry): void => {
      this.clearDirectProbe(entry);
    });
  }

  private scheduleNetworkRecovery(): void {
    if (this.networkTimer !== 0) {
      clearTimeout(this.networkTimer);
    }
    this.networkTimer = setTimeout((): void => {
      this.networkTimer = 0;
      ConnectionLogStore.record('app', 'info', 'Network changed', '', 'network-changed');
      this.entries.forEach((entry: HostConnectionEntry): void => {
        if (this.canRecover(entry)) {
          this.connectEntry(entry);
        }
      });
    }, 500);
  }

  private canRecover(entry: HostConnectionEntry): boolean {
    if (entry.manualDisconnect || entry.state === HostConnectionState.AUTH_FAILED ||
      entry.state === HostConnectionState.PROTOCOL_BLOCKED) {
      return false;
    }
    return true;
  }

  private applySnapshot(entry: HostConnectionEntry): void {
    entry.snapshot.hostId = entry.host.id;
    entry.snapshot.state = entry.state;
  }

  private async connectEntry(entry: HostConnectionEntry): Promise<void> {
    entry.generation += 1;
    const generation: number = entry.generation;
    this.clearTimers(entry);
    entry.relaySince = 0;
    if (entry.client !== null) {
      entry.client.detach('reconnecting');
    }
    entry.state = HostConnectionState.CONNECTING;
    ConnectionLogStore.record(entry.host.id, 'info', 'Connecting', entry.host.endpoint, 'connect-started');
    entry.snapshot.lastError = '';
    entry.snapshot.blockKind = '';
    entry.snapshot.path = '';
    this.applySnapshot(entry);
    this.notify();

    let token: string | null;
    let tokenReadFailed: boolean = false;
    try {
      token = await this.tokens.readToken(entry.host.id);
    } catch (error) {
      token = null;
      tokenReadFailed = true;
    }
    if (generation !== entry.generation) {
      return;
    }
    if (tokenReadFailed) {
      // DEVICE_UNLOCKED：锁屏/暂时不可读，不当作重新配对，不在后台重试。
      entry.state = HostConnectionState.ERROR;
      ConnectionLogStore.record(entry.host.id, 'warn', 'Device credential temporarily unavailable', '', 'token-unavailable');
      entry.snapshot.lastError = '设备已锁定，解锁后重试';
      this.applySnapshot(entry);
      this.notify();
      return;
    }
    if (token === null || token.length === 0) {
      entry.state = HostConnectionState.AUTH_FAILED;
      ConnectionLogStore.record(entry.host.id, 'error', 'Pairing credentials missing', '', 'token-missing');
      entry.snapshot.lastError = '配对凭据不可用，请重新配对';
      this.applySnapshot(entry);
      this.notify();
      return;
    }

    let physical: PhysicalConnection | null = null;
    let directAuthFailed: boolean = false;
    try {
      physical = await this.connectDirect(entry, token);
    } catch (error) {
      if (error instanceof AuthRejectedError) {
        directAuthFailed = true;
      }
    }
    if (generation !== entry.generation) {
      this.closePhysical(physical);
      return;
    }
    if (directAuthFailed) {
      entry.state = HostConnectionState.AUTH_FAILED;
      ConnectionLogStore.record(entry.host.id, 'error', 'Authentication rejected', '', 'authentication-rejected');
      entry.snapshot.lastError = '配对失效，请重新配对';
      this.applySnapshot(entry);
      this.notify();
      return;
    }
    if (physical === null) {
      try {
        physical = await this.connectRelay(entry);
      } catch (error) {
        if (error instanceof AuthRejectedError) {
          entry.state = HostConnectionState.AUTH_FAILED;
          ConnectionLogStore.record(entry.host.id, 'error', 'Relay authentication rejected', '', 'authentication-rejected');
          entry.snapshot.lastError = '配对失效，请重新配对';
          this.applySnapshot(entry);
          this.notify();
          return;
        }
      }
      if (generation !== entry.generation) {
        this.closePhysical(physical);
        return;
      }
    }
    if (physical === null || physical.client === null || physical.status === null) {
      entry.state = HostConnectionState.ERROR;
      ConnectionLogStore.record(entry.host.id, 'warn', 'Could not connect host', '', 'socket-closed');
      entry.snapshot.lastError = '无法连接电脑';
      this.applySnapshot(entry);
      this.notify();
      this.scheduleRetry(entry);
      return;
    }

    const info: HostStatusInfo = physical.status;
    entry.snapshot.statusReadable = info.statusReadable;
    entry.snapshot.appVersion = info.appVersion;
    entry.snapshot.machineName = info.machineName;
    entry.snapshot.hostPlatform = info.hostPlatform;
    if (isProtocolBlocked(info)) {
      this.closePhysical(physical);
      entry.state = HostConnectionState.PROTOCOL_BLOCKED;
      ConnectionLogStore.record(entry.host.id, 'warn', 'Protocol blocked', blockKindLabel(info), 'protocol-blocked');
      entry.snapshot.blockKind = blockKindLabel(info);
      entry.snapshot.lastError = '';
      this.applySnapshot(entry);
      this.notify();
      return;
    }

    if (entry.client === null) {
      entry.client = new LogicalRpcClient();
    }
    const path: LogicalPath = physical.path === 'relay' ? LogicalPath.RELAY : LogicalPath.DIRECT;
    try {
      await entry.client.migrateTo(physical.client, path);
    } catch (error) {
      this.closePhysical(physical);
      if (generation !== entry.generation) {
        return;
      }
      entry.state = HostConnectionState.ERROR;
      entry.snapshot.lastError = '连接切换失败';
      this.applySnapshot(entry);
      this.notify();
      this.scheduleRetry(entry);
      return;
    }
    if (generation !== entry.generation) {
      return;
    }
    if (entry.client !== null) {
      await announceClientCapabilities(entry.client);
    }
    if (generation !== entry.generation) {
      return;
    }

    entry.state = HostConnectionState.ONLINE;
    entry.snapshot.path = physical.path;
    entry.retryCount = 0;
    entry.snapshot.lastError = '';
    entry.host.lastConnected = this.now();
    ConnectionLogStore.record(
      entry.host.id, 'success',
      physical.path === 'relay' ? 'Connected via Orca Relay' : 'Connected',
      physical.path === 'relay' ? 'relay' : physical.path,
      physical.path === 'relay' ? 'relay-connected' : 'direct-connected');
    this.applySnapshot(entry);
    this.notify();
    if (physical.path === 'relay') {
      entry.relaySince = this.now();
      this.scheduleDirectProbe(entry, generation);
    } else {
      this.clearDirectProbe(entry);
    }
    if (this.relayMaintenance !== null && entry.client !== null) {
      this.relayMaintenance.onConnected(
        entry.host.id, entry.client, physical.path).catch((): void => {});
    }
    try {
      await this.hostsStore.saveHost(entry.host);
    } catch (error) {
      // 时间戳保存失败不影响在线状态。
    }
    this.schedulePoll(entry);
  }

  /** 直连物理会话：连接 + status.get；鉴权失败抛 AuthRejectedError。 */
  private async connectDirect(
    entry: HostConnectionEntry,
    token: string,
    timeoutMs: number = 12_000
  ): Promise<PhysicalConnection> {
    const options = new DirectRpcClientOptions();
    options.endpoint = entry.host.endpoint;
    options.deviceToken = token;
    options.serverPublicKeyB64 = entry.host.publicKeyB64;
    options.connectTimeoutMs = timeoutMs;
    options.handshakeTimeoutMs = timeoutMs;
    options.requestTimeoutMs = Math.min(STATUS_TIMEOUT_MS, timeoutMs);
    const client = new DirectRpcClient(options, this.latch);
    try {
      await client.connect();
      const response: RpcResponse = await client.request(
        'status.get', undefined, Math.min(STATUS_TIMEOUT_MS, timeoutMs));
      if (!response.ok) {
        const code: string = response.error === undefined ? '' : response.error.code.toLowerCase();
        if (isAuthError(code)) {
          throw new AuthRejectedError('status.get rejected') as Error;
        }
        throw new Error(`status.get failed: ${code.length > 0 ? code : 'unknown'}`);
      }
      const physical = new PhysicalConnection();
      physical.client = client;
      physical.path = directPathForEndpoint(entry.host.endpoint) === ConnectionPath.TAILSCALE
        ? 'tailscale' : 'lan';
      physical.status = parseHostStatus(response);
      return physical;
    } catch (error) {
      client.close();
      throw error as Error;
    }
  }

  /** Relay 物理会话：仅当本地有可用 Relay 凭据时尝试；失败返回 null。 */
  private async connectRelay(entry: HostConnectionEntry): Promise<PhysicalConnection | null> {
    const relayStore: RelayCredentialStore | null = this.relayStore;
    const socketFactory: RelaySocketFactory | null = this.relaySocketFactory;
    const cryptoFactory: RelayHandshakeCryptoFactory | null = this.relayCryptoFactory;
    const http: RelayHttpClient | null = this.relayHttp;
    if (relayStore === null || socketFactory === null || cryptoFactory === null || http === null) {
      return null;
    }
    try {
      const credential = await relayStore.readCredential(entry.host.id);
      if (credential.state !== RelayCredentialState.OK) {
        return null;
      }
    } catch (error) {
      return null;
    }
    const args = new RelayHostConnectionArgs();
    args.hostId = entry.host.id;
    args.hosts = this.hostsStore;
    args.relayStore = relayStore;
    args.socketFactory = socketFactory;
    args.cryptoFactory = cryptoFactory;
    args.http = http;
    try {
      const result = await connectHostViaRelay(args);
      const client: RpcClientContract | null = result.client;
      if (client === null) {
        return null;
      }
      const response: RpcResponse = await client.request('status.get', undefined, STATUS_TIMEOUT_MS);
      if (!response.ok) {
        const code: string = response.error === undefined ? '' : response.error.code.toLowerCase();
        client.close();
        if (isAuthError(code)) {
          throw new AuthRejectedError('relay status.get rejected') as Error;
        }
        return null;
      }
      const physical = new PhysicalConnection();
      physical.client = client;
      physical.path = 'relay';
      physical.status = parseHostStatus(response);
      ConnectionLogStore.record(
        entry.host.id, 'info', 'Relay path selected',
        `epoch ${result.endpoint.assignmentEpoch}`, 'relay-path-switched');
      return physical;
    } catch (error) {
      if (error instanceof AuthRejectedError) {
        throw error as Error;
      }
      if (error instanceof RelayOuterError) {
        const outer = error as RelayOuterError;
        if (outer.authRejected || outer.kind === RelayCloseKind.CREDENTIAL_REFUSED) {
          throw new AuthRejectedError('relay authentication rejected') as Error;
        }
      }
      if (error instanceof RelayCredentialMismatchError) {
        throw new AuthRejectedError('relay credential version rejected') as Error;
      }
      return null;
    }
  }

  private scheduleDirectProbe(entry: HostConnectionEntry, generation: number): void {
    this.clearDirectProbe(entry);
    if (entry.state !== HostConnectionState.ONLINE || entry.snapshot.path !== 'relay' ||
      entry.manualDisconnect) {
      return;
    }
    entry.directProbeTimer = setTimeout((): void => {
      entry.directProbeTimer = 0;
      this.probeDirectReturn(entry, generation);
    }, DIRECT_RETURN_PROBE_INTERVAL_MS);
  }

  /** Relay 期间周期探测直连；只有鉴权成功后才迁移回直连。 */
  private async probeDirectReturn(entry: HostConnectionEntry, generation: number): Promise<void> {
    if (generation !== entry.generation || entry.state !== HostConnectionState.ONLINE ||
      entry.snapshot.path !== 'relay' || entry.manualDisconnect || entry.probeInFlight) {
      return;
    }
    entry.probeInFlight = true;
    let token: string | null = null;
    try {
      token = await this.tokens.readToken(entry.host.id);
    } catch (error) {
      token = null;
    }
    if (generation !== entry.generation || token === null || token.length === 0) {
      entry.probeInFlight = false;
      this.scheduleDirectProbe(entry, generation);
      return;
    }
    const timeoutMs: number = directProbeTimeoutMs(entry.host.endpoint);
    let physical: PhysicalConnection | null = null;
    try {
      physical = await this.connectDirect(entry, token, timeoutMs);
    } catch (error) {
      physical = null;
    }
    entry.probeInFlight = false;
    if (generation !== entry.generation || entry.state !== HostConnectionState.ONLINE ||
      entry.snapshot.path !== 'relay' || entry.client === null) {
      this.closePhysical(physical);
      return;
    }
    if (physical === null || physical.client === null || physical.status === null) {
      ConnectionLogStore.record(entry.host.id, 'info', 'Direct return probe failed', '', 'direct-return-probe');
      this.scheduleDirectProbe(entry, generation);
      return;
    }
    if (isProtocolBlocked(physical.status)) {
      this.closePhysical(physical);
      this.scheduleDirectProbe(entry, generation);
      return;
    }
    try {
      await entry.client.migrateTo(physical.client, LogicalPath.DIRECT);
    } catch (error) {
      this.closePhysical(physical);
      this.scheduleDirectProbe(entry, generation);
      return;
    }
    if (generation !== entry.generation) {
      return;
    }
    if (entry.client !== null) {
      await announceClientCapabilities(entry.client);
    }
    if (generation !== entry.generation) {
      return;
    }
    entry.snapshot.path = physical.path;
    entry.snapshot.statusReadable = physical.status.statusReadable;
    entry.snapshot.appVersion = physical.status.appVersion;
    entry.snapshot.machineName = physical.status.machineName;
    entry.snapshot.hostPlatform = physical.status.hostPlatform;
    entry.relaySince = 0;
    ConnectionLogStore.record(
      entry.host.id, 'success', 'Returned to direct path', physical.path, 'relay-path-switched');
    this.applySnapshot(entry);
    this.notify();
    if (this.relayMaintenance !== null && entry.client !== null) {
      this.relayMaintenance.onConnected(
        entry.host.id, entry.client, physical.path).catch((): void => {});
    }
    this.schedulePoll(entry);
  }

  private clearDirectProbe(entry: HostConnectionEntry): void {
    if (entry.directProbeTimer !== 0) {
      clearTimeout(entry.directProbeTimer);
      entry.directProbeTimer = 0;
    }
  }

  private scheduleRetry(entry: HostConnectionEntry): void {
    if (entry.manualDisconnect || entry.state === HostConnectionState.AUTH_FAILED ||
      entry.state === HostConnectionState.PROTOCOL_BLOCKED) {
      return;
    }
    this.clearRetry(entry);
    entry.retryCount += 1;
    ConnectionLogStore.record(entry.host.id, 'info', 'Retry scheduled', `attempt ${entry.retryCount}`, 'retry-scheduled');
    const delay: number = Math.min(1000 * Math.pow(2, Math.min(entry.retryCount - 1, 5)), 30_000);
    entry.retryTimer = setTimeout((): void => {
      entry.retryTimer = 0;
      this.connectEntry(entry);
    }, delay);
  }

  private schedulePoll(entry: HostConnectionEntry): void {
    this.clearPoll(entry);
    const generation: number = entry.generation;
    entry.pollTimer = setTimeout((): void => {
      entry.pollTimer = 0;
      this.poll(entry, generation);
    }, POLL_INTERVAL_MS);
  }

  private async poll(entry: HostConnectionEntry, generation: number): Promise<void> {
    if (generation !== entry.generation || entry.state !== HostConnectionState.ONLINE ||
      entry.client === null) {
      return;
    }
    try {
      const response: RpcResponse =
        await entry.client.request('status.get', undefined, STATUS_TIMEOUT_MS);
      if (generation !== entry.generation) {
        return;
      }
      if (!response.ok) {
        entry.state = HostConnectionState.ERROR;
        entry.snapshot.lastError = '连接已断开';
        entry.snapshot.path = '';
        this.applySnapshot(entry);
        if (entry.client !== null) {
          entry.client.detach('status.get failed');
        }
        this.notify();
        this.scheduleRetry(entry);
        return;
      }
      const info: HostStatusInfo = parseHostStatus(response);
      entry.snapshot.statusReadable = info.statusReadable;
      entry.snapshot.appVersion = info.appVersion;
      entry.snapshot.machineName = info.machineName;
      entry.snapshot.hostPlatform = info.hostPlatform;
      if (isProtocolBlocked(info)) {
        entry.state = HostConnectionState.PROTOCOL_BLOCKED;
        ConnectionLogStore.record(entry.host.id, 'warn', 'Protocol blocked', blockKindLabel(info), 'protocol-blocked');
        entry.snapshot.blockKind = blockKindLabel(info);
        entry.snapshot.path = '';
        this.applySnapshot(entry);
        this.notify();
        return;
      }
      this.applySnapshot(entry);
      this.notify();
      if (this.relayMaintenance !== null && entry.client !== null) {
        this.relayMaintenance.onPoll(
          entry.host.id, entry.client, entry.snapshot.path).catch((): void => {});
      }
      this.schedulePoll(entry);
    } catch (error) {
      if (generation !== entry.generation) {
        return;
      }
      entry.state = HostConnectionState.ERROR;
      entry.snapshot.lastError = '连接已断开';
      entry.snapshot.path = '';
      this.applySnapshot(entry);
      if (entry.client !== null) {
        entry.client.detach('poll failed');
      }
      this.notify();
      this.scheduleRetry(entry);
    }
  }

  private clearTimers(entry: HostConnectionEntry): void {
    this.clearRetry(entry);
    this.clearPoll(entry);
    this.clearDirectProbe(entry);
  }

  private clearRetry(entry: HostConnectionEntry): void {
    if (entry.retryTimer !== 0) {
      clearTimeout(entry.retryTimer);
      entry.retryTimer = 0;
    }
  }

  private clearPoll(entry: HostConnectionEntry): void {
    if (entry.pollTimer !== 0) {
      clearTimeout(entry.pollTimer);
      entry.pollTimer = 0;
    }
  }

  private closeLogical(entry: HostConnectionEntry): void {
    if (entry.client !== null) {
      entry.client.close();
      entry.client = null;
    }
  }

  private closePhysical(physical: PhysicalConnection | null): void {
    if (physical !== null && physical.client !== null) {
      physical.client.close();
    }
  }
}

function isAuthError(code: string): boolean {
  return code.indexOf('auth') >= 0 || code.indexOf('unauthor') >= 0 ||
    code === '401' || code === '403' || code.indexOf('forbidden') >= 0;
}

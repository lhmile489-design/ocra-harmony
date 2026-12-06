/**
 * 主机连接管理器（M1-05）。
 * 启动自动连接最近 3 台（lastConnected 降序）；失败按指数退避重连；
 * 鉴权失败停止重试；协议不兼容进入 PROTOCOL_BLOCKED 并保留连接（F16）。
 */
import {
  AuthRejectedError,
  DirectRpcClient,
  DirectRpcClientOptions
} from '../../core/transport/direct-rpc-client';
import { LatchGate } from '../../core/transport/handshake-policy';
import { RpcResponse } from '../../core/transport/rpc-envelope';
import { DeviceTokenStore } from '../../core/store/DeviceTokenStore';
import { HostCatalogStore } from '../../core/store/HostCatalogStore';
import { StoredHostProfile } from '../../core/store/HostProfile';
import { ConnectionLogStore } from '../../core/diagnostics/ConnectionLogStore';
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
  appVersion?: string;
  machineName?: string;
  hostPlatform?: string;
  blockKind: string = '';
  statusReadable: boolean = false;
  lastError: string = '';
}

class HostConnectionEntry {
  host: StoredHostProfile;
  client: DirectRpcClient | null = null;
  state: HostConnectionState = HostConnectionState.OFFLINE;
  snapshot: HostConnectionSnapshot = new HostConnectionSnapshot();
  generation: number = 0;
  retryCount: number = 0;
  retryTimer: number = 0;
  pollTimer: number = 0;
  manualDisconnect: boolean = false;

  constructor(host: StoredHostProfile) {
    this.host = host;
    this.snapshot.hostId = host.id;
  }
}

export type HostConnectionListener = () => void;

const AUTO_CONNECT_LIMIT: number = 3;
const POLL_INTERVAL_MS: number = 15_000;
const STATUS_TIMEOUT_MS: number = 5_000;

export class HostConnectionManager {
  private hostsStore: HostCatalogStore;
  private tokens: DeviceTokenStore;
  private latch: LatchGate;
  private now: () => number;
  private entries: Map<string, HostConnectionEntry> = new Map<string, HostConnectionEntry>();
  private listeners: HostConnectionListener[] = [];
  private netConnection: connection.NetConnection | null = null;
  private networkTimer: number = 0;

  constructor(
    hostsStore: HostCatalogStore,
    tokens: DeviceTokenStore,
    latch: LatchGate,
    now: () => number = (): number => Date.now()
  ) {
    this.hostsStore = hostsStore;
    this.tokens = tokens;
    this.latch = latch;
    this.now = now;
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

  getClient(hostId: string): DirectRpcClient | null {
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
    this.closeClient(entry);
    entry.state = HostConnectionState.OFFLINE;
    entry.snapshot.lastError = '';
    entry.snapshot.blockKind = '';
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
    this.closeClient(entry);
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
    this.closeClient(entry);
    entry.state = HostConnectionState.CONNECTING;
    ConnectionLogStore.record(entry.host.id, 'info', 'Connecting', entry.host.endpoint, 'connect-started');
    entry.snapshot.lastError = '';
    entry.snapshot.blockKind = '';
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

    const options = new DirectRpcClientOptions();
    options.endpoint = entry.host.endpoint;
    options.deviceToken = token;
    options.serverPublicKeyB64 = entry.host.publicKeyB64;
    options.connectTimeoutMs = 12_000;
    options.handshakeTimeoutMs = 10_000;
    options.requestTimeoutMs = STATUS_TIMEOUT_MS;
    const client = new DirectRpcClient(options, this.latch);
    entry.client = client;

    try {
      await client.connect();
      if (generation !== entry.generation) {
        client.close();
        return;
      }
      const response: RpcResponse = await client.request('status.get', undefined, STATUS_TIMEOUT_MS);
      if (generation !== entry.generation) {
        client.close();
        return;
      }
      if (!response.ok) {
        const code: string = response.error === undefined ? '' : response.error.code.toLowerCase();
        if (code.indexOf('auth') >= 0 || code.indexOf('unauthor') >= 0 ||
          code === '401' || code === '403') {
          entry.state = HostConnectionState.AUTH_FAILED;
          ConnectionLogStore.record(entry.host.id, 'error', 'Authentication rejected', '', 'authentication-rejected');
          entry.snapshot.lastError = '配对失效，请重新配对';
          this.applySnapshot(entry);
          client.close();
          entry.client = null;
          this.notify();
          return;
        }
        entry.state = HostConnectionState.ERROR;
        ConnectionLogStore.record(entry.host.id, 'warn', 'Status read failed', '', 'socket-closed');
        entry.snapshot.lastError = '状态读取失败';
        this.applySnapshot(entry);
        this.closeClient(entry);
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
        entry.snapshot.lastError = '';
        this.applySnapshot(entry);
        this.notify();
        return;
      }
      entry.state = HostConnectionState.ONLINE;
      ConnectionLogStore.record(entry.host.id, 'success', 'Connected', '', 'direct-connected');
      entry.retryCount = 0;
      entry.snapshot.lastError = '';
      entry.host.lastConnected = this.now();
      this.applySnapshot(entry);
      this.notify();
      try {
        await this.hostsStore.saveHost(entry.host);
      } catch (error) {
        // 时间戳保存失败不影响在线状态。
      }
      this.schedulePoll(entry);
    } catch (error) {
      if (generation !== entry.generation) {
        return;
      }
      this.closeClient(entry);
      if (error instanceof AuthRejectedError) {
        entry.state = HostConnectionState.AUTH_FAILED;
        entry.snapshot.lastError = '配对失效，请重新配对';
      } else {
        entry.state = HostConnectionState.ERROR;
        entry.snapshot.lastError = '无法连接电脑';
        this.scheduleRetry(entry);
      }
      this.applySnapshot(entry);
      this.notify();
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
        this.applySnapshot(entry);
        this.closeClient(entry);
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
        this.applySnapshot(entry);
        this.notify();
        return;
      }
      this.applySnapshot(entry);
      this.notify();
      this.schedulePoll(entry);
    } catch (error) {
      if (generation !== entry.generation) {
        return;
      }
      entry.state = HostConnectionState.ERROR;
      entry.snapshot.lastError = '连接已断开';
      this.applySnapshot(entry);
      this.closeClient(entry);
      this.notify();
      this.scheduleRetry(entry);
    }
  }

  private clearTimers(entry: HostConnectionEntry): void {
    this.clearRetry(entry);
    this.clearPoll(entry);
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

  private closeClient(entry: HostConnectionEntry): void {
    if (entry.client !== null) {
      entry.client.close();
      entry.client = null;
    }
  }
}

/**
 * 跨主机工作区/agent 数据（M1-06）。
 * worktree.ps 全量读取 + 3s 轮询兜底；事件流订阅留后续，契约允许无事件宿主轮询。
 */
import { LogicalRpcClient } from '../../core/transport/logical-rpc-client';
import { RpcResponse } from '../../core/transport/rpc-envelope';
import { StoredHostProfile } from '../../core/store/HostProfile';
import { HostConnectionManager } from '../hosts/HostConnectionManager';
import {
  WorktreeAgentItem,
  WorktreeAgentRow,
  WorktreeRow,
  parseWorktreePsResponse
} from './WorktreeModels';

class WorktreePsParams {
  includeAgentWait: boolean = true;
}

class WorktreeActivateParams {
  worktree: string = '';
  notifyClients: boolean = true;
}

class HostWorktreeState {
  hostId: string = '';
  rows: WorktreeRow[] = [];
  loading: boolean = false;
  error: boolean = false;
  loadedOnce: boolean = false;
}

export type WorktreeListener = () => void;

const POLL_INTERVAL_MS: number = 3000;
const REQUEST_TIMEOUT_MS: number = 5000;

export class WorktreeStore {
  private connections: HostConnectionManager;
  private hosts: StoredHostProfile[] = [];
  private states: Map<string, HostWorktreeState> = new Map<string, HostWorktreeState>();
  private listeners: WorktreeListener[] = [];
  private pollTimer: number = 0;
  private started: boolean = false;
  private refreshing: boolean = false;
  private now: () => number;

  constructor(connections: HostConnectionManager, now: () => number = (): number => Date.now()) {
    this.connections = connections;
    this.now = now;
  }

  subscribe(listener: WorktreeListener): void {
    if (this.listeners.indexOf(listener) < 0) {
      this.listeners.push(listener);
    }
  }

  unsubscribe(listener: WorktreeListener): void {
    const index: number = this.listeners.indexOf(listener);
    if (index >= 0) {
      this.listeners.splice(index, 1);
    }
  }

  private notify(): void {
    const current: WorktreeListener[] = this.listeners.slice();
    for (let i = 0; i < current.length; i++) {
      current[i]();
    }
  }

  start(hosts: StoredHostProfile[]): void {
    this.hosts = hosts.slice();
    const keep: Set<string> = new Set<string>();
    for (let i = 0; i < hosts.length; i++) {
      keep.add(hosts[i].id);
      if (!this.states.has(hosts[i].id)) {
        const state = new HostWorktreeState();
        state.hostId = hosts[i].id;
        this.states.set(hosts[i].id, state);
      }
    }
    const remove: string[] = [];
    this.states.forEach((state: HostWorktreeState, hostId: string): void => {
      if (!keep.has(hostId)) {
        remove.push(hostId);
      }
    });
    for (let i = 0; i < remove.length; i++) {
      this.states.delete(remove[i]);
    }
    this.started = true;
    this.refresh();
    this.schedulePoll();
  }

  stop(): void {
    this.started = false;
    if (this.pollTimer !== 0) {
      clearTimeout(this.pollTimer);
      this.pollTimer = 0;
    }
  }

  getRows(hostId: string): WorktreeRow[] {
    const state: HostWorktreeState | undefined = this.states.get(hostId);
    return state === undefined ? [] : state.rows;
  }

  getAllRows(): WorktreeRow[] {
    const result: WorktreeRow[] = [];
    this.states.forEach((state: HostWorktreeState): void => {
      for (let i = 0; i < state.rows.length; i++) {
        result.push(state.rows[i]);
      }
    });
    return result;
  }

  getAgents(): WorktreeAgentItem[] {
    const result: WorktreeAgentItem[] = [];
    this.getAllRows().forEach((row: WorktreeRow): void => {
      for (let i = 0; i < row.agents.length; i++) {
        const item = new WorktreeAgentItem();
        item.hostId = row.hostId;
        item.worktreeId = row.worktreeId;
        item.workspaceName = row.displayName;
        item.repo = row.repo;
        item.branch = row.branch;
        item.agent = row.agents[i];
        result.push(item);
      }
    });
    return result;
  }

  isLoading(): boolean {
    let loading: boolean = false;
    this.states.forEach((state: HostWorktreeState): void => {
      if (state.loading && !state.loadedOnce) {
        loading = true;
      }
    });
    return loading;
  }

  hasLoadedAny(): boolean {
    let loaded: boolean = false;
    this.states.forEach((state: HostWorktreeState): void => {
      if (state.loadedOnce) {
        loaded = true;
      }
    });
    return loaded;
  }

  hostError(hostId: string): boolean {
    const state: HostWorktreeState | undefined = this.states.get(hostId);
    return state !== undefined && state.error;
  }

  async activate(hostId: string, worktreeId: string): Promise<boolean> {
    const client: LogicalRpcClient | null = this.connections.getClient(hostId);
    if (client === null) {
      return false;
    }
    const params = new WorktreeActivateParams();
    params.worktree = worktreeId;
    try {
      const response: RpcResponse =
        await client.request('worktree.activate', params, REQUEST_TIMEOUT_MS);
      return response.ok;
    } catch (error) {
      return false;
    }
  }

  nowMs(): number {
    return this.now();
  }

  async refresh(): Promise<void> {
    if (this.refreshing) {
      return;
    }
    this.refreshing = true;
    for (let i = 0; i < this.hosts.length; i++) {
      const host: StoredHostProfile = this.hosts[i];
      const client: LogicalRpcClient | null = this.connections.getClient(host.id);
      if (client === null) {
        continue;
      }
      const state: HostWorktreeState | undefined = this.states.get(host.id);
      if (state === undefined) {
        continue;
      }
      state.loading = true;
      this.notify();
      const params = new WorktreePsParams();
      try {
        const response: RpcResponse =
          await client.request('worktree.ps', params, REQUEST_TIMEOUT_MS);
        const rows: WorktreeRow[] | null = parseWorktreePsResponse(host.id, response);
        if (rows !== null) {
          state.rows = rows;
          state.error = false;
          state.loadedOnce = true;
        } else {
          state.error = true;
        }
      } catch (error) {
        state.error = true;
      }
      state.loading = false;
      this.notify();
    }
    this.refreshing = false;
    this.notify();
  }

  private schedulePoll(): void {
    if (this.pollTimer !== 0) {
      clearTimeout(this.pollTimer);
    }
    if (!this.started) {
      return;
    }
    this.pollTimer = setTimeout((): void => {
      this.pollTimer = 0;
      if (!this.started) {
        return;
      }
      this.refresh().finally((): void => {
        this.schedulePoll();
      });
    }, POLL_INTERVAL_MS);
  }
}

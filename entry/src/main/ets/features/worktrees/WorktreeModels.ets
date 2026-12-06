/**
 * worktree.ps 行与 agent 行模型（M1-06）。
 * 契约：docs/API.md 2.8.1；只解析 M1 列表需要的字段，未知字段忽略。
 */
import { AppI18n } from '../../core/i18n/AppI18n';
import { RpcResponse } from '../../core/transport/rpc-envelope';

export class WorktreeAgentRow {
  paneKey: string = '';
  parentPaneKey?: string;
  state: string = '';
  workingMode?: string;
  agentType: string = '';
  prompt?: string;
  taskTitle?: string;
  displayName?: string;
  lastAssistantMessage?: string;
  interrupted: boolean = false;
  stateStartedAt?: number;
  updatedAt?: number;
}

export class WorktreeLinkedPr {
  number: number = 0;
  state: string = '';
}

export class WorktreeRow {
  hostId: string = '';
  worktreeId: string = '';
  repoId: string = '';
  repo: string = '';
  branch: string = '';
  path: string = '';
  displayName: string = '';
  isArchived: boolean = false;
  isMainWorktree: boolean = false;
  isActive: boolean = false;
  isPinned: boolean = false;
  unread: boolean = false;
  workspaceStatus: string = '';
  status: string = '';
  sidebarStatus: string = '';
  liveTerminalCount: number = 0;
  preview: string = '';
  lastOutputAt?: number;
  sortOrder: number = 0;
  linkedPR?: WorktreeLinkedPr;
  agents: WorktreeAgentRow[] = [];
}

export class WorktreeAgentItem {
  hostId: string = '';
  worktreeId: string = '';
  workspaceName: string = '';
  repo: string = '';
  branch: string = '';
  agent: WorktreeAgentRow = new WorktreeAgentRow();
}

function asRecord(value: Object): Record<string, Object> | null {
  if (value === null || typeof value !== 'object' || Array.isArray(value)) {
    return null;
  }
  return value as Record<string, Object>;
}

function readString(record: Record<string, Object>, key: string): string | undefined {
  const value: Object = record[key];
  return typeof value === 'string' && (value as string).length > 0
    ? value as string
    : undefined;
}

function readNumber(record: Record<string, Object>, key: string): number | undefined {
  const value: Object = record[key];
  return typeof value === 'number' && Number.isFinite(value as number)
    ? value as number
    : undefined;
}

function readBoolean(record: Record<string, Object>, key: string): boolean {
  return record[key] === true;
}

function parseAgent(value: Object): WorktreeAgentRow | null {
  const record: Record<string, Object> | null = asRecord(value);
  if (record === null) {
    return null;
  }
  const paneKey: string | undefined = readString(record, 'paneKey');
  if (paneKey === undefined) {
    return null;
  }
  const agent = new WorktreeAgentRow();
  agent.paneKey = paneKey;
  agent.parentPaneKey = readString(record, 'parentPaneKey');
  agent.state = readString(record, 'state') ?? 'idle';
  agent.workingMode = readString(record, 'workingMode');
  agent.agentType = readString(record, 'agentType') ?? '';
  agent.prompt = readString(record, 'prompt');
  agent.taskTitle = readString(record, 'taskTitle');
  agent.displayName = readString(record, 'displayName');
  agent.lastAssistantMessage = readString(record, 'lastAssistantMessage');
  agent.interrupted = readBoolean(record, 'interrupted');
  agent.stateStartedAt = readNumber(record, 'stateStartedAt');
  agent.updatedAt = readNumber(record, 'updatedAt');
  return agent;
}

function parsePr(value: Object): WorktreeLinkedPr | undefined {
  const record: Record<string, Object> | null = asRecord(value);
  if (record === null) {
    return undefined;
  }
  const number: number | undefined = readNumber(record, 'number');
  if (number === undefined) {
    return undefined;
  }
  const pr = new WorktreeLinkedPr();
  pr.number = number;
  pr.state = readString(record, 'state') ?? '';
  return pr;
}

function parseWorktree(hostId: string, value: Object): WorktreeRow | null {
  const record: Record<string, Object> | null = asRecord(value);
  if (record === null) {
    return null;
  }
  const worktreeId: string | undefined = readString(record, 'worktreeId');
  if (worktreeId === undefined) {
    return null;
  }
  const row = new WorktreeRow();
  row.hostId = hostId;
  row.worktreeId = worktreeId;
  row.repoId = readString(record, 'repoId') ?? '';
  row.repo = readString(record, 'repo') ?? '';
  row.branch = readString(record, 'branch') ?? '';
  row.path = readString(record, 'path') ?? '';
  row.displayName = readString(record, 'displayName') ?? row.branch;
  row.isArchived = readBoolean(record, 'isArchived');
  row.isMainWorktree = readBoolean(record, 'isMainWorktree');
  row.isActive = readBoolean(record, 'isActive');
  row.isPinned = readBoolean(record, 'isPinned');
  row.unread = readBoolean(record, 'unread');
  row.workspaceStatus = readString(record, 'workspaceStatus') ?? '';
  row.status = readString(record, 'status') ?? '';
  row.sidebarStatus = readString(record, 'sidebarStatus') ?? '';
  row.liveTerminalCount = readNumber(record, 'liveTerminalCount') ?? 0;
  row.preview = readString(record, 'preview') ?? '';
  row.lastOutputAt = readNumber(record, 'lastOutputAt');
  row.sortOrder = readNumber(record, 'sortOrder') ?? 0;
  row.linkedPR = record['linkedPR'] === undefined
    ? undefined
    : parsePr(record['linkedPR'] as Object);
  const agentsValue: Object = record['agents'];
  if (Array.isArray(agentsValue)) {
    const items: Object[] = agentsValue as Object[];
    for (let i = 0; i < items.length; i++) {
      const agent: WorktreeAgentRow | null = parseAgent(items[i]);
      if (agent !== null) {
        row.agents.push(agent);
      }
    }
  }
  return row;
}

export function parseWorktreePsResponse(hostId: string, response: RpcResponse): WorktreeRow[] | null {
  if (!response.ok || response.result === undefined) {
    return null;
  }
  const record: Record<string, Object> | null = asRecord(response.result as Object);
  if (record === null) {
    return null;
  }
  const value: Object = record['worktrees'];
  if (!Array.isArray(value)) {
    return null;
  }
  const items: Object[] = value as Object[];
  const rows: WorktreeRow[] = [];
  for (let i = 0; i < items.length; i++) {
    const row: WorktreeRow | null = parseWorktree(hostId, items[i]);
    if (row !== null && !row.isArchived) {
      rows.push(row);
    }
  }
  return rows;
}

export function agentNeedsYou(agent: WorktreeAgentRow): boolean {
  return !agent.interrupted && (agent.state === 'blocked' || agent.state === 'waiting');
}

export function agentIsWorking(agent: WorktreeAgentRow): boolean {
  return agent.state === 'working';
}

export function agentIsDone(agent: WorktreeAgentRow): boolean {
  return agent.state === 'done';
}

export function worktreeNeedsYou(row: WorktreeRow): boolean {
  if (row.status === 'permission') {
    return true;
  }
  for (let i = 0; i < row.agents.length; i++) {
    if (agentNeedsYou(row.agents[i])) {
      return true;
    }
  }
  return false;
}

export function worktreeIsActive(row: WorktreeRow): boolean {
  if (row.status === 'working' || row.isActive) {
    return true;
  }
  for (let i = 0; i < row.agents.length; i++) {
    if (agentIsWorking(row.agents[i])) {
      return true;
    }
  }
  return false;
}

export function worktreeGroup(row: WorktreeRow): string {
  if (row.isPinned) {
    return 'pinned';
  }
  if (row.workspaceStatus === 'in-review' || row.status === 'done') {
    return 'review';
  }
  return 'progress';
}

export function agentTitle(agent: WorktreeAgentRow): string {
  if (agent.displayName !== undefined && agent.displayName.length > 0) {
    return agent.displayName;
  }
  if (agent.taskTitle !== undefined && agent.taskTitle.length > 0) {
    return agent.taskTitle;
  }
  if (agent.prompt !== undefined && agent.prompt.length > 0) {
    return agent.prompt;
  }
  return agent.agentType;
}

export function agentDetail(agent: WorktreeAgentRow): string {
  if (agent.lastAssistantMessage !== undefined && agent.lastAssistantMessage.length > 0) {
    return agent.lastAssistantMessage;
  }
  if (agent.state === 'waiting') {
    return AppI18n.text('m3_137');
  }
  if (agent.state === 'blocked') {
    return AppI18n.text('m3_138');
  }
  if (agent.state === 'working') {
    return agent.workingMode === 'monitoring' ? AppI18n.text('m3_139') : AppI18n.text('m3_140');
  }
  if (agent.state === 'done') {
    return AppI18n.text('m3_141');
  }
  return AppI18n.text('m3_142');
}

export function formatRelativeTime(at: number | undefined, now: number): string {
  if (at === undefined || at <= 0) {
    return '';
  }
  const diff: number = Math.max(0, now - at);
  if (diff < 60_000) {
    return AppI18n.text('m3_143');
  }
  if (diff < 3_600_000) {
    return AppI18n.text('m3d_minutes', Math.floor(diff / 60_000));
  }
  if (diff < 86_400_000) {
    return AppI18n.text('m3d_hours', Math.floor(diff / 3_600_000));
  }
  return AppI18n.text('m3d_days', Math.floor(diff / 86_400_000));
}

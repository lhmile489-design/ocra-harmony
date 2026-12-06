/**
 * 状态边沿检测（M5-02 降级来源）：旧宿主无 notifications.subscribe 时，
 * 基于 WorktreeStore 的 3 s 快照检测 agent 进入 needs-input / finished。
 * 首次快照只建基线，不误报；同一状态不重复触发。
 */
import { WorktreeAgentRow, WorktreeRow } from '../worktrees/WorktreeModels';

export class NotificationTrigger {
  hostId: string = '';
  worktreeId: string = '';
  worktreeName: string = '';
  paneKey: string = '';
  kind: string = 'needs-input';
}

function needsYouState(state: string): boolean {
  return state === 'waiting' || state === 'blocked';
}

export class StateEdgeDetector {
  private states: Map<string, string> = new Map<string, string>();

  update(hostId: string, rows: WorktreeRow[]): NotificationTrigger[] {
    const triggers: NotificationTrigger[] = [];
    const seen: Set<string> = new Set<string>();
    for (let i = 0; i < rows.length; i++) {
      const row: WorktreeRow = rows[i];
      const worktreeName: string = row.displayName.length > 0
        ? row.displayName
        : (row.branch.length > 0 ? row.branch : row.worktreeId);
      for (let j = 0; j < row.agents.length; j++) {
        const agent: WorktreeAgentRow = row.agents[j];
        const key: string = `${hostId}:${row.worktreeId}:${agent.paneKey}`;
        seen.add(key);
        const previous: string | undefined = this.states.get(key);
        this.states.set(key, agent.state);
        if (previous === undefined || previous === agent.state) {
          continue;
        }
        if (!agent.interrupted && needsYouState(agent.state) && !needsYouState(previous)) {
          triggers.push(this.trigger(hostId, row.worktreeId, worktreeName, agent.paneKey,
            'needs-input'));
        } else if (previous === 'working' && agent.state === 'done') {
          triggers.push(this.trigger(hostId, row.worktreeId, worktreeName, agent.paneKey,
            'finished'));
        }
      }
    }
    const stale: string[] = [];
    this.states.forEach((state: string, key: string): void => {
      if (key.startsWith(`${hostId}:`) && !seen.has(key)) {
        stale.push(key);
      }
    });
    for (let i = 0; i < stale.length; i++) {
      this.states.delete(stale[i]);
    }
    return triggers;
  }

  resetHost(hostId: string): void {
    const keys: string[] = [];
    this.states.forEach((state: string, key: string): void => {
      if (key.startsWith(`${hostId}:`)) {
        keys.push(key);
      }
    });
    for (let i = 0; i < keys.length; i++) {
      this.states.delete(keys[i]);
    }
  }

  reset(): void {
    this.states.clear();
  }

  private trigger(
    hostId: string,
    worktreeId: string,
    worktreeName: string,
    paneKey: string,
    kind: string
  ): NotificationTrigger {
    const trigger = new NotificationTrigger();
    trigger.hostId = hostId;
    trigger.worktreeId = worktreeId;
    trigger.worktreeName = worktreeName;
    trigger.paneKey = paneKey;
    trigger.kind = kind;
    return trigger;
  }
}

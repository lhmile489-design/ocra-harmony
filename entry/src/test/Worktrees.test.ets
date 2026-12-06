import { describe, it, expect } from '@ohos/hypium';
import { RpcResponse } from '../main/ets/core/transport/rpc-envelope';
import {
  agentNeedsYou,
  agentIsWorking,
  formatRelativeTime,
  parseWorktreePsResponse,
  WorktreeRow,
  worktreeGroup,
  worktreeNeedsYou
} from '../main/ets/features/worktrees/WorktreeModels';

function responseWith(worktrees: Object[]): RpcResponse {
  const response = new RpcResponse();
  response.id = '1';
  response.ok = true;
  const result: Record<string, Object> = { 'worktrees': worktrees };
  response.result = result;
  return response;
}

export default function worktreesTest() {
  describe('worktrees', () => {
    it('parses-worktree-and-agent-rows', 0, () => {
      const agent: Record<string, Object> = {
        'paneKey': 'agent-1',
        'state': 'waiting',
        'agentType': 'claude',
        'displayName': 'Mobile lag 1',
        'lastAssistantMessage': 'Running focused checks',
        'updatedAt': 1000
      };
      const pr: Record<string, Object> = { 'number': 1003, 'state': 'open' };
      const row: Record<string, Object> = {
        'worktreeId': 'repo::path',
        'repoId': 'repo',
        'repo': 'orca',
        'branch': 'feature/mobile-lag-1',
        'displayName': 'manta-1',
        'isPinned': true,
        'status': 'working',
        'workspaceStatus': 'in-progress',
        'lastOutputAt': 900,
        'preview': '$ pnpm test',
        'linkedPR': pr,
        'agents': [agent]
      };
      const rows = parseWorktreePsResponse('host-1', responseWith([row])) as WorktreeRow[];
      expect(rows.length).assertEqual(1);
      expect(rows[0].displayName).assertEqual('manta-1');
      expect(rows[0].agents.length).assertEqual(1);
      expect(rows[0].agents[0].paneKey).assertEqual('agent-1');
      expect(rows[0].linkedPR?.number).assertEqual(1003);
      expect(agentNeedsYou(rows[0].agents[0])).assertEqual(true);
      expect(worktreeNeedsYou(rows[0])).assertEqual(true);
      expect(worktreeGroup(rows[0])).assertEqual('pinned');
    });

    it('groups-review-and-formats-time', 0, () => {
      const row: Record<string, Object> = {
        'worktreeId': 'w1',
        'repoId': 'r',
        'repo': 'orca',
        'branch': 'main',
        'displayName': 'turtle-6',
        'workspaceStatus': 'in-review',
        'status': 'done',
        'agents': []
      };
      const rows = parseWorktreePsResponse('host-1', responseWith([row])) as WorktreeRow[];
      expect(rows[0].isPinned).assertEqual(false);
      expect(worktreeGroup(rows[0])).assertEqual('review');
      expect(rows[0].agents.length).assertEqual(0);
      expect(formatRelativeTime(1000, 1000)).assertEqual('刚刚');
      expect(formatRelativeTime(1000, 1000 + 120_000)).assertEqual('2 分钟');
    });

    it('filters-archived-and-rejects-bad-result', 0, () => {
      const archived: Record<string, Object> = {
        'worktreeId': 'w-old',
        'isArchived': true,
        'displayName': 'old'
      };
      const rows = parseWorktreePsResponse('host-1', responseWith([archived])) as WorktreeRow[];
      expect(rows.length).assertEqual(0);
      const bad = new RpcResponse();
      bad.id = '2';
      bad.ok = false;
      expect(parseWorktreePsResponse('host-1', bad)).assertNull();
    });
  });
}

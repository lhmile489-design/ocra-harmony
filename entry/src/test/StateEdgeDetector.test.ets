import { describe, it, expect } from '@ohos/hypium';
import {
  NotificationTrigger,
  StateEdgeDetector
} from '../main/ets/features/notifications/StateEdgeDetector';
import {
  WorktreeAgentRow,
  WorktreeRow
} from '../main/ets/features/worktrees/WorktreeModels';

// M5-02：旧宿主降级状态边沿（首次基线、needs-input、finished、去重）。

function agent(paneKey: string, state: string, interrupted: boolean = false): WorktreeAgentRow {
  const value = new WorktreeAgentRow();
  value.paneKey = paneKey;
  value.state = state;
  value.interrupted = interrupted;
  return value;
}

function row(worktreeId: string, name: string, agents: WorktreeAgentRow[]): WorktreeRow {
  const value = new WorktreeRow();
  value.worktreeId = worktreeId;
  value.displayName = name;
  value.agents = agents;
  return value;
}

export default function stateEdgeDetectorTest() {
  describe('stateEdgeDetector', () => {
    it('first-snapshot-is-baseline', 0, () => {
      const detector = new StateEdgeDetector();
      const triggers = detector.update('host-1', [row('w1', 'Workspace', [agent('p1', 'waiting')])]);
      expect(triggers.length).assertEqual(0);
    });

    it('working-to-waiting-triggers-needs-input', 0, () => {
      const detector = new StateEdgeDetector();
      detector.update('host-1', [row('w1', 'Workspace', [agent('p1', 'working')])]);
      const triggers = detector.update(
        'host-1', [row('w1', 'Workspace', [agent('p1', 'waiting')])]);
      expect(triggers.length).assertEqual(1);
      expect(triggers[0].kind).assertEqual('needs-input');
      expect(triggers[0].worktreeName).assertEqual('Workspace');
      expect(triggers[0].worktreeId).assertEqual('w1');
    });

    it('waiting-to-blocked-does-not-duplicate', 0, () => {
      const detector = new StateEdgeDetector();
      detector.update('host-1', [row('w1', 'Workspace', [agent('p1', 'working')])]);
      detector.update('host-1', [row('w1', 'Workspace', [agent('p1', 'waiting')])]);
      const triggers = detector.update(
        'host-1', [row('w1', 'Workspace', [agent('p1', 'blocked')])]);
      expect(triggers.length).assertEqual(0);
    });

    it('working-to-done-triggers-finished', 0, () => {
      const detector = new StateEdgeDetector();
      detector.update('host-1', [row('w1', 'Workspace', [agent('p1', 'working')])]);
      const triggers = detector.update(
        'host-1', [row('w1', 'Workspace', [agent('p1', 'done')])]);
      expect(triggers.length).assertEqual(1);
      expect(triggers[0].kind).assertEqual('finished');
    });

    it('interrupted-waiting-does-not-trigger', 0, () => {
      const detector = new StateEdgeDetector();
      detector.update('host-1', [row('w1', 'Workspace', [agent('p1', 'working')])]);
      const triggers = detector.update(
        'host-1', [row('w1', 'Workspace', [agent('p1', 'waiting', true)])]);
      expect(triggers.length).assertEqual(0);
    });

    it('reset-host-requires-new-baseline', 0, () => {
      const detector = new StateEdgeDetector();
      detector.update('host-1', [row('w1', 'Workspace', [agent('p1', 'working')])]);
      detector.resetHost('host-1');
      const triggers = detector.update(
        'host-1', [row('w1', 'Workspace', [agent('p1', 'waiting')])]);
      expect(triggers.length).assertEqual(0);
    });

    it('multiple-agents-trigger-independently', 0, () => {
      const detector = new StateEdgeDetector();
      detector.update('host-1', [
        row('w1', 'One', [agent('p1', 'working'), agent('p2', 'working')])
      ]);
      const triggers = detector.update('host-1', [
        row('w1', 'One', [agent('p1', 'waiting'), agent('p2', 'done')])
      ]);
      expect(triggers.length).assertEqual(2);
    });
  });
}

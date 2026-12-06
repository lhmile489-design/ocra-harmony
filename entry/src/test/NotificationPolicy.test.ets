import { describe, it, expect } from '@ohos/hypium';
import {
  NotificationDedupe,
  NotificationDeliveryPreferences,
  NotificationEvent,
  allowsNotification,
  localIdForDismiss,
  localIdForEvent,
  notificationIdentity,
  notificationLocalId,
  parseNotificationDeliveryPreferences,
  parseNotificationRoute,
  serializeNotificationDeliveryPreferences
} from '../main/ets/core/notifications/NotificationPolicy';
import { NotificationDismiss } from '../main/ets/core/notifications/NotificationPolicy';

// M5-02：通知过滤、去重/冷却、路由与稳定 ID。

function event(
  seq: number,
  state: string,
  worktreeId: string,
  source: string = 'agent-task-complete'
): NotificationEvent {
  const value = new NotificationEvent();
  value.hostId = 'host-1';
  value.source = source;
  value.agentState = state;
  value.title = 'title';
  value.body = 'body';
  value.worktreeId = worktreeId;
  value.notificationEpoch = 'epoch-1';
  value.notificationSeq = seq;
  return value;
}

function prefs(): NotificationDeliveryPreferences {
  return NotificationDeliveryPreferences.defaults();
}

export default function notificationPolicyTest() {
  describe('notificationPolicy', () => {
    it('delivery-preferences-defaults-and-partial', 0, () => {
      const defaults = parseNotificationDeliveryPreferences(null);
      expect(defaults.onlyWhenDesktopAway).assertTrue();
      expect(defaults.onlyWhenAgentNeedsInput).assertFalse();
      expect(defaults.sound).assertTrue();
      expect(defaults.suppressWhileViewing).assertTrue();

      const partial = parseNotificationDeliveryPreferences('{"sound":false}');
      expect(partial.sound).assertFalse();
      expect(partial.onlyWhenDesktopAway).assertTrue();

      const corrupt = parseNotificationDeliveryPreferences('garbage');
      expect(corrupt.sound).assertTrue();

      const custom = new NotificationDeliveryPreferences();
      custom.onlyWhenDesktopAway = false;
      custom.onlyWhenAgentNeedsInput = true;
      custom.sound = false;
      custom.suppressWhileViewing = false;
      const roundtrip = parseNotificationDeliveryPreferences(
        serializeNotificationDeliveryPreferences(custom));
      expect(roundtrip.onlyWhenDesktopAway).assertFalse();
      expect(roundtrip.onlyWhenAgentNeedsInput).assertTrue();
      expect(roundtrip.sound).assertFalse();
      expect(roundtrip.suppressWhileViewing).assertFalse();
    });

    it('filters-desktop-suppressed-away-and-needs-input', 0, () => {
      const delivery = prefs();
      const finished = event(1, 'finished', 'w1');
      const needs = event(2, 'needs-input', 'w1');

      expect(allowsNotification(finished, delivery, '', '', true)).assertTrue();

      const suppressed = event(3, 'finished', 'w1');
      suppressed.desktopAllowed = false;
      expect(allowsNotification(suppressed, delivery, '', '', true)).assertFalse();

      delivery.onlyWhenDesktopAway = true;
      const away = event(4, 'needs-input', 'w1');
      away.desktopAway = false;
      expect(allowsNotification(away, delivery, '', '', true)).assertFalse();
      expect(allowsNotification(away, delivery, '', '', false)).assertTrue();

      delivery.onlyWhenAgentNeedsInput = true;
      expect(allowsNotification(finished, delivery, '', '', false)).assertFalse();
      expect(allowsNotification(needs, delivery, '', '', false)).assertTrue();

      delivery.onlyWhenAgentNeedsInput = false;
      delivery.suppressWhileViewing = true;
      expect(allowsNotification(needs, delivery, 'host-1', 'w1', false)).assertFalse();
      expect(allowsNotification(needs, delivery, 'host-1', 'w2', false)).assertTrue();
    });

    it('dedupe-and-cooldown', 0, () => {
      const dedupe = new NotificationDedupe();
      const first = event(1, 'needs-input', 'w1');
      expect(dedupe.accept(first, 1_000)).assertTrue();
      expect(dedupe.accept(first, 2_000)).assertFalse();

      const second = event(2, 'needs-input', 'w1');
      expect(dedupe.accept(second, 3_000)).assertFalse();
      expect(dedupe.accept(second, 7_001)).assertTrue();

      const other = event(3, 'needs-input', 'w2');
      expect(dedupe.accept(other, 3_000)).assertTrue();
    });

    it('identity-and-local-id-consistency', 0, () => {
      const value = event(7, 'needs-input', 'w1');
      expect(notificationIdentity(value)).assertEqual('epoch-1:7');
      const id = localIdForEvent(value);
      expect(id > 0).assertTrue();
      expect(notificationLocalId('epoch-1:7')).assertEqual(id);

      const dismiss = new NotificationDismiss();
      dismiss.hostId = 'host-1';
      dismiss.notificationId = 'n-7';
      dismiss.notificationEpoch = 'epoch-1';
      dismiss.notificationSeq = 7;
      expect(localIdForDismiss(dismiss)).assertEqual(id);
    });

    it('route-parse-requires-marker-and-ids', 0, () => {
      const params: Record<string, Object> = {};
      params['orcaNotification'] = true;
      params['hostId'] = 'host-1';
      params['worktreeId'] = 'w1';
      const route = parseNotificationRoute(params);
      expect(route === null ? '' : route.hostId).assertEqual('host-1');
      expect(route === null ? '' : route.worktreeId).assertEqual('w1');

      const noMarker: Record<string, Object> = {};
      noMarker['hostId'] = 'host-1';
      noMarker['worktreeId'] = 'w1';
      expect(parseNotificationRoute(noMarker) === null).assertTrue();

      const missing: Record<string, Object> = {};
      missing['orcaNotification'] = true;
      missing['hostId'] = 'host-1';
      expect(parseNotificationRoute(missing) === null).assertTrue();
    });
  });
}

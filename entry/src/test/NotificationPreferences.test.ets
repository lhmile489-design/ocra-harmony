import { describe, it, expect } from '@ohos/hypium';
import {
  NOTIFICATION_CONSENT_KEY,
  NOTIFICATION_DELIVERY_KEY,
  NOTIFICATION_WATERMARK_PREFIX,
  NotificationConsent,
  NotificationPreferences
} from '../main/ets/core/notifications/NotificationPreferences';
import {
  NotificationDeliveryPreferences,
  NotificationWatermark
} from '../main/ets/core/notifications/NotificationPolicy';
import { MemoryKeyValueStore } from './StoreTestFakes';

// M5-02：通知偏好、watermark 与已投递 ID 的读写/损坏回退。

export default function notificationPreferencesTest() {
  describe('notificationPreferences', () => {
    it('consent-default-and-roundtrip', 0, async () => {
      const kv = new MemoryKeyValueStore();
      const prefs = new NotificationPreferences(kv);
      expect(await prefs.loadConsent()).assertEqual(NotificationConsent.UNSET);
      await prefs.saveConsent(NotificationConsent.ENABLED);
      expect(await prefs.loadConsent()).assertEqual(NotificationConsent.ENABLED);
      await prefs.saveConsent(NotificationConsent.DISABLED);
      expect(await prefs.loadConsent()).assertEqual(NotificationConsent.DISABLED);
      kv.strings.set(NOTIFICATION_CONSENT_KEY, 'garbage');
      expect(await prefs.loadConsent()).assertEqual(NotificationConsent.UNSET);
    });

    it('delivery-default-custom-and-corrupt', 0, async () => {
      const kv = new MemoryKeyValueStore();
      const prefs = new NotificationPreferences(kv);
      const defaults = await prefs.loadDelivery();
      expect(defaults.onlyWhenDesktopAway).assertTrue();
      expect(defaults.onlyWhenAgentNeedsInput).assertFalse();

      const custom = new NotificationDeliveryPreferences();
      custom.onlyWhenDesktopAway = false;
      custom.onlyWhenAgentNeedsInput = true;
      custom.sound = false;
      custom.suppressWhileViewing = false;
      await prefs.saveDelivery(custom);
      const loaded = await prefs.loadDelivery();
      expect(loaded.onlyWhenDesktopAway).assertFalse();
      expect(loaded.onlyWhenAgentNeedsInput).assertTrue();
      expect(loaded.sound).assertFalse();

      kv.strings.set(NOTIFICATION_DELIVERY_KEY, '{bad');
      const corrupt = await prefs.loadDelivery();
      expect(corrupt.onlyWhenDesktopAway).assertTrue();
      expect(corrupt.sound).assertTrue();
    });

    it('watermark-roundtrip-and-corrupt', 0, async () => {
      const kv = new MemoryKeyValueStore();
      const prefs = new NotificationPreferences(kv);
      expect(await prefs.loadWatermark('host-1') === null).assertTrue();
      const watermark = new NotificationWatermark();
      watermark.epoch = 'e1';
      watermark.seq = 42;
      await prefs.saveWatermark('host-1', watermark);
      const loaded = await prefs.loadWatermark('host-1');
      expect(loaded === null ? '' : loaded.epoch).assertEqual('e1');
      expect(loaded === null ? -1 : loaded.seq).assertEqual(42);

      kv.strings.set(`${NOTIFICATION_WATERMARK_PREFIX}host-1`, 'garbage');
      expect(await prefs.loadWatermark('host-1') === null).assertTrue();
      await prefs.clearWatermark('host-1');
      expect(await prefs.loadWatermark('host-1') === null).assertTrue();
    });

    it('delivered-ids-roundtrip-and-corrupt', 0, async () => {
      const kv = new MemoryKeyValueStore();
      const prefs = new NotificationPreferences(kv);
      expect((await prefs.loadDeliveredIds('host-1')).length).assertEqual(0);
      await prefs.saveDeliveredIds('host-1', [1, 2, 3]);
      const ids = await prefs.loadDeliveredIds('host-1');
      expect(ids.length).assertEqual(3);
      expect(ids[1]).assertEqual(2);
      kv.strings.set('orca:notificationDelivered.v1.host-1', 'garbage');
      expect((await prefs.loadDeliveredIds('host-1')).length).assertEqual(0);
      await prefs.clearDeliveredIds('host-1');
    });
  });
}

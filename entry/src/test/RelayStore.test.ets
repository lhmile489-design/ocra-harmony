import { describe, it, expect } from '@ohos/hypium';
import { HostCatalogStore } from '../main/ets/core/store/HostCatalogStore';
import { StoredHostProfile } from '../main/ets/core/store/HostProfile';
import {
  RELAY_CREDENTIAL_META_PREFIX,
  RELAY_JOURNAL_KEY,
  RELAY_OVERLAY_KEY,
  RELAY_SLOT_CURRENT,
  RelayCredentialMetadata,
  RelayCredentialRef,
  RelayCredentialState,
  RelayCredentialStore,
  RelayJournalReadResult,
  RelayJournalState,
  RelayPairingJournal,
  RelayPairingJournalMetadata,
  RelayPairingJournalSecrets,
  RelayOverlayEntry,
  RelayOverlayRelay,
  parseRelayCredentialMetadata,
  parseRelayOverlay
} from '../main/ets/core/store/RelayCredentialStore';
import {
  RELAY_CREDENTIAL_ALIAS_PREFIX,
  relayCredentialAlias
} from '../main/ets/core/store/RelaySecretStore';
import {
  readPendingHostCleanups,
  removeHostWithIntent,
  retryPendingHostCleanups
} from '../main/ets/features/hosts/HostRemoval';
import { MemoryKeyValueStore, MemoryRelaySecretStore, MemoryTokenStore } from './StoreTestFakes';

// M4-02A：Relay 凭据/journal/overlay 存储与移除清理（内存替身）。

const HOST_ID: string = 'host-1';
const OTHER_HOST_ID: string = 'host-2';
const KEY_B64: string = 'AAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8=';
const RELAY_HOST_ID: string = 'Yw3NKWbEM2aRElRI';
const TOKEN_A: string = 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA';
const TOKEN_B: string = 'BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB';
const TOKEN_C: string = 'CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC';
const TOKEN_P: string = 'PPPPPPPPPPPPPPPPPPPPPPPPPPPPPPPPPPPPPPPPPPP';
const INVITE_TOKEN: string = 'IIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIII';
const NOW: number = 1_800_000_000_000;

function overlayRelay(): RelayOverlayRelay {
  const relay = new RelayOverlayRelay();
  relay.directorUrl = 'https://relay.onorca.dev';
  relay.cellUrl = 'https://relay-c1.onorca.dev';
  relay.assignmentEpoch = 7;
  relay.relayHostId = RELAY_HOST_ID;
  return relay;
}

function makeJournal(): RelayPairingJournal {
  const metadata = new RelayPairingJournalMetadata();
  metadata.journalId = 'journal-1';
  metadata.offerFingerprint = TOKEN_A;
  metadata.host.id = HOST_ID;
  metadata.host.name = 'Host One';
  metadata.host.endpoint = 'ws://192.168.1.10:6768';
  metadata.host.publicKeyB64 = KEY_B64;
  metadata.host.lastConnected = NOW;
  metadata.relay.directorUrl = 'https://relay.onorca.dev';
  metadata.relay.cellUrl = 'https://relay-c1.onorca.dev';
  metadata.relay.assignmentEpoch = 7;
  metadata.relay.relayHostId = RELAY_HOST_ID;
  metadata.relay.inviteExpiresAt = NOW + 5 * 60 * 1000;
  metadata.installReqId = 'install-1';
  metadata.resumeConfirmReqId = 'confirm-1';
  metadata.pendingResumeTokenHash = TOKEN_C;
  metadata.createdAt = NOW;
  const secrets = new RelayPairingJournalSecrets();
  secrets.journalId = 'journal-1';
  secrets.deviceToken = 'device-token-value';
  secrets.inviteToken = INVITE_TOKEN;
  secrets.pendingResumeToken = TOKEN_P;
  const journal = new RelayPairingJournal();
  journal.metadata = metadata;
  journal.secrets = secrets;
  return journal;
}

function makeStore(): RelayCredentialStore {
  return new RelayCredentialStore(
    new MemoryKeyValueStore(),
    new MemoryRelaySecretStore(),
    (): number => NOW
  );
}

export default function relayStoreTest() {
  describe('relayStore', () => {
    it('installed-credential-roundtrip-and-overlay', 0, async () => {
      const kv = new MemoryKeyValueStore();
      const secrets = new MemoryRelaySecretStore();
      const store = new RelayCredentialStore(kv, secrets, (): number => NOW);
      await store.writeInstalledCredential(HOST_ID, TOKEN_C, TOKEN_A, 1, NOW + 3600_000, overlayRelay());

      const read = await store.readCredential(HOST_ID);
      expect(read.state).assertEqual(RelayCredentialState.OK);
      expect(read.credential === null ? '' : read.credential.currentToken).assertEqual(TOKEN_C);
      expect(secrets.secrets.get(relayCredentialAlias(HOST_ID, RELAY_SLOT_CURRENT)))
        .assertEqual(TOKEN_C);

      const overlay: RelayOverlayEntry | null = await store.readOverlayEntry(HOST_ID);
      expect(overlay === null ? false : overlay.endpoints[0].url.indexOf('/v1/connect/') > 0)
        .assertTrue();
      expect(overlay === null ? '' : overlay.relayHostId).assertEqual(RELAY_HOST_ID);
    });

    it('metadata-without-token-is-unavailable', 0, async () => {
      const kv = new MemoryKeyValueStore();
      const secrets = new MemoryRelaySecretStore();
      const store = new RelayCredentialStore(kv, secrets, (): number => NOW);
      await store.writeInstalledCredential(HOST_ID, TOKEN_C, TOKEN_A, 1, NOW + 3600_000, overlayRelay());
      await secrets.deleteSecret(relayCredentialAlias(HOST_ID, RELAY_SLOT_CURRENT));
      const read = await store.readCredential(HOST_ID);
      expect(read.state).assertEqual(RelayCredentialState.UNAVAILABLE);
    });

    it('corrupt-metadata-is-fail-closed', 0, async () => {
      const kv = new MemoryKeyValueStore();
      const secrets = new MemoryRelaySecretStore();
      kv.strings.set(`${RELAY_CREDENTIAL_META_PREFIX}${HOST_ID}`, 'not-json');
      const store = new RelayCredentialStore(kv, secrets, (): number => NOW);
      const read = await store.readCredential(HOST_ID);
      expect(read.state).assertEqual(RelayCredentialState.NONE);
      expect(parseRelayCredentialMetadata('{"v":1}', HOST_ID) === null).assertTrue();
      const ref = new RelayCredentialRef();
      ref.hash = TOKEN_A;
      ref.version = 1;
      ref.expiresAt = NOW;
      const metadata = new RelayCredentialMetadata();
      metadata.hostId = HOST_ID;
      metadata.current = ref;
      metadata.updatedAt = NOW;
      expect(parseRelayCredentialMetadata(
        JSON.stringify(metadata), OTHER_HOST_ID) === null).assertTrue();
    });

    it('journal-write-read-update-clear', 0, async () => {
      const kv = new MemoryKeyValueStore();
      const secrets = new MemoryRelaySecretStore();
      const store = new RelayCredentialStore(kv, secrets, (): number => NOW);
      const journal = makeJournal();
      await store.writeJournal(journal);
      const rawJournal: string | null = kv.strings.get(RELAY_JOURNAL_KEY) ?? null;
      expect(rawJournal === null ? true : rawJournal.indexOf(INVITE_TOKEN) >= 0).assertFalse();
      expect(rawJournal === null ? true : rawJournal.indexOf(TOKEN_P) >= 0).assertFalse();

      const read: RelayJournalReadResult = await store.readJournal();
      expect(read.state).assertEqual(RelayJournalState.OK);
      expect(read.journal === null ? '' : read.journal.secrets.pendingResumeToken).assertEqual(TOKEN_P);

      const metadata = read.journal === null ? null : read.journal.metadata;
      if (metadata !== null) {
        metadata.winner = 'relay';
        metadata.authorizationMode = 'relay-basis';
        await store.updateJournal(metadata);
      }
      const updated = await store.readJournal();
      expect(updated.journal === null ? '' : (updated.journal.metadata.winner ?? ''))
        .assertEqual('relay');

      await store.clearJournal('journal-1');
      expect((await store.readJournal()).state).assertEqual(RelayJournalState.NONE);
      expect(secrets.secrets.size).assertEqual(0);
    });

    it('unreadable-journal-is-not-overwritten', 0, async () => {
      const kv = new MemoryKeyValueStore();
      const store = new RelayCredentialStore(kv, new MemoryRelaySecretStore(), (): number => NOW);
      kv.strings.set(RELAY_JOURNAL_KEY, 'garbage');
      let threw: boolean = false;
      try {
        await store.writeJournal(makeJournal());
      } catch (error) {
        threw = true;
      }
      expect(threw).assertTrue();
      expect(kv.strings.get(RELAY_JOURNAL_KEY)).assertEqual('garbage');
    });

    it('journal-expiry-grace', 0, () => {
      const store = makeStore();
      const journal = makeJournal();
      expect(store.isJournalExpired(journal.metadata, NOW + 5 * 60 * 1000 + 10 * 60 * 1000 - 1))
        .assertFalse();
      expect(store.isJournalExpired(journal.metadata, NOW + 5 * 60 * 1000 + 10 * 60 * 1000))
        .assertTrue();
    });

    it('overlay-upsert-preserves-other-hosts', 0, async () => {
      const kv = new MemoryKeyValueStore();
      const store = new RelayCredentialStore(kv, new MemoryRelaySecretStore(), (): number => NOW);
      await store.upsertOverlay(HOST_ID, overlayRelay());
      await store.upsertOverlay(OTHER_HOST_ID, overlayRelay());
      expect((await store.readOverlay()).length).assertEqual(2);

      const entries: RelayOverlayEntry[] = parseRelayOverlay(kv.strings.get(RELAY_OVERLAY_KEY) ?? null);
      const invalid: Record<string, Object> = {};
      invalid['v'] = 2;
      invalid['hostId'] = 'bad';
      invalid['endpoints'] = [];
      const mixed: string = JSON.stringify([entries[0], invalid]);
      expect(parseRelayOverlay(mixed).length).assertEqual(1);

      await store.removeOverlay(HOST_ID);
      const remaining = await store.readOverlay();
      expect(remaining.length).assertEqual(1);
      expect(remaining[0].hostId).assertEqual(OTHER_HOST_ID);
    });

    it('corrupt-overlay-blocks-upsert-but-removal-drops-cache', 0, async () => {
      const kv = new MemoryKeyValueStore();
      const store = new RelayCredentialStore(kv, new MemoryRelaySecretStore(), (): number => NOW);
      kv.strings.set(RELAY_OVERLAY_KEY, 'garbage');
      let upsertThrew: boolean = false;
      try {
        await store.upsertOverlay(HOST_ID, overlayRelay());
      } catch (error) {
        upsertThrew = true;
      }
      expect(upsertThrew).assertTrue();
      expect(kv.strings.get(RELAY_OVERLAY_KEY)).assertEqual('garbage');
      // 主机移除不能被损坏 overlay 永久阻塞：整段不可解析时丢弃缓存。
      await store.removeOverlay(HOST_ID);
      expect(kv.strings.has(RELAY_OVERLAY_KEY)).assertFalse();
    });

    it('remove-host-relay-data-scoped-and-complete', 0, async () => {
      const kv = new MemoryKeyValueStore();
      const secrets = new MemoryRelaySecretStore();
      const store = new RelayCredentialStore(kv, secrets, (): number => NOW);
      await store.writeInstalledCredential(HOST_ID, TOKEN_C, TOKEN_A, 1, NOW + 3600_000, overlayRelay());
      await store.writeInstalledCredential(OTHER_HOST_ID, TOKEN_B, TOKEN_A, 1, NOW + 3600_000, overlayRelay());
      await store.writeJournal(makeJournal());
      await store.removeHostRelayData(HOST_ID);

      expect((await store.readCredential(HOST_ID)).state).assertEqual(RelayCredentialState.NONE);
      expect((await store.readCredential(OTHER_HOST_ID)).state).assertEqual(RelayCredentialState.OK);
      expect((await store.readOverlay()).length).assertEqual(1);
      expect((await store.readJournal()).state).assertEqual(RelayJournalState.NONE);
      expect(secrets.secrets.has(relayCredentialAlias(HOST_ID, RELAY_SLOT_CURRENT))).assertFalse();
      expect(secrets.secrets.has(
        `${RELAY_CREDENTIAL_ALIAS_PREFIX}${HOST_ID}.current`)).assertFalse();
    });

    it('host-removal-integrates-relay-cleanup', 0, async () => {
      const kv = new MemoryKeyValueStore();
      const tokens = new MemoryTokenStore();
      const hosts = new HostCatalogStore(kv, tokens);
      const secrets = new MemoryRelaySecretStore();
      const relay = new RelayCredentialStore(kv, secrets, (): number => NOW);
      const host = new StoredHostProfile();
      host.id = HOST_ID;
      host.name = 'Host One';
      host.endpoint = 'ws://192.168.1.10:6768';
      host.publicKeyB64 = KEY_B64;
      host.lastConnected = NOW;
      await hosts.saveHost(host);
      await hosts.writeToken(HOST_ID, 'device-token-value');
      await relay.writeInstalledCredential(HOST_ID, TOKEN_C, TOKEN_A, 1, NOW + 3600_000, overlayRelay());

      await removeHostWithIntent(kv, hosts, HOST_ID, relay);
      const remaining = await hosts.loadHosts();
      expect(remaining === null ? -1 : remaining.length).assertEqual(0);
      expect(await hosts.readToken(HOST_ID)).assertEqual(null);
      expect((await relay.readCredential(HOST_ID)).state).assertEqual(RelayCredentialState.NONE);
      expect((await readPendingHostCleanups(kv)).length).assertEqual(0);
    });

    it('host-removal-keeps-intent-on-relay-cleanup-failure', 0, async () => {
      const kv = new MemoryKeyValueStore();
      const tokens = new MemoryTokenStore();
      const hosts = new HostCatalogStore(kv, tokens);
      const secrets = new MemoryRelaySecretStore();
      const relay = new RelayCredentialStore(kv, secrets, (): number => NOW);
      const host = new StoredHostProfile();
      host.id = HOST_ID;
      host.name = 'Host One';
      host.endpoint = 'ws://192.168.1.10:6768';
      host.publicKeyB64 = KEY_B64;
      host.lastConnected = NOW;
      await hosts.saveHost(host);
      await hosts.writeToken(HOST_ID, 'device-token-value');
      await relay.writeInstalledCredential(HOST_ID, TOKEN_C, TOKEN_A, 1, NOW + 3600_000, overlayRelay());

      secrets.failWrites = true;
      let threw: boolean = false;
      try {
        await removeHostWithIntent(kv, hosts, HOST_ID, relay);
      } catch (error) {
        threw = true;
      }
      expect(threw).assertTrue();
      const kept = await hosts.loadHosts();
      expect(kept === null ? -1 : kept.length).assertEqual(1);
      expect((await readPendingHostCleanups(kv)).indexOf(HOST_ID) >= 0).assertTrue();

      secrets.failWrites = false;
      await retryPendingHostCleanups(kv, hosts, relay);
      const cleaned = await hosts.loadHosts();
      expect(cleaned === null ? -1 : cleaned.length).assertEqual(0);
      expect((await readPendingHostCleanups(kv)).length).assertEqual(0);
      expect((await relay.readCredential(HOST_ID)).state).assertEqual(RelayCredentialState.NONE);
    });
  });
}

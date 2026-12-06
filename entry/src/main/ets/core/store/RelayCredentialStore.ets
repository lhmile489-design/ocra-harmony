/**
 * Relay 凭据、配对 journal、路由 overlay 与直连升级存储（M4-02A）。
 * 契约：docs/数据库设计.md §3.2。秘密只进 RelaySecretStore（Asset）；
 * 元数据/hash/version/expiry 进 Preferences；overlay 最后发布。
 */
import { KeyValueStore } from './KeyValueStore';
import {
  MobileRelayEndpoint,
  RELAY_HOST_ID_PATTERN,
  RELAY_TOKEN_PATTERN,
  isCanonicalHttpsOrigin,
  isOpaqueId,
  isSafeNonNegativeInteger,
  relayConnectWebSocketUrl
} from '../relay/relay-contract';
import {
  RelaySecretStore,
  relayCredentialAlias,
  relayPairingAlias,
  relayUpgradeAlias
} from './RelaySecretStore';

export const RELAY_CREDENTIAL_META_PREFIX: string = 'orca:relayCredential.v1.';
export const RELAY_JOURNAL_KEY: string = 'orca:relayPairingJournal.v1';
export const RELAY_UPGRADE_META_PREFIX: string = 'orca:relayDirectUpgrade.v1.';
export const RELAY_OVERLAY_KEY: string = 'orca:mobile-relay:host-overlays:v2';
export const RELAY_JOURNAL_ABANDON_GRACE_MS: number = 10 * 60 * 1000;

export const RELAY_SLOT_CURRENT: string = 'current';
export const RELAY_SLOT_GRACE: string = 'grace';
export const RELAY_SLOT_PENDING: string = 'pending';

export class RelayCredentialRef {
  hash: string = '';
  version: number = 0;
  expiresAt: number = 0;
}

export class RelayPendingRef {
  hash: string = '';
  reqId: string = '';
}

export class RelayCredentialMetadata {
  v: number = 1;
  hostId: string = '';
  current: RelayCredentialRef = new RelayCredentialRef();
  grace?: RelayCredentialRef;
  pending?: RelayPendingRef;
  updatedAt: number = 0;
}

export class RelayCredential {
  hostId: string = '';
  currentToken: string = '';
  current: RelayCredentialRef = new RelayCredentialRef();
  graceToken?: string;
  grace?: RelayCredentialRef;
  pendingToken?: string;
  pending?: RelayPendingRef;
}

export enum RelayCredentialState {
  NONE = 'none',
  OK = 'ok',
  UNAVAILABLE = 'unavailable'
}

export class RelayCredentialReadResult {
  state: RelayCredentialState = RelayCredentialState.NONE;
  credential: RelayCredential | null = null;
}

export class RelayJournalHost {
  id: string = '';
  name: string = '';
  endpoint: string = '';
  publicKeyB64: string = '';
  lastConnected: number = 0;
}

export class RelayJournalRelay {
  v: number = 1;
  directorUrl: string = '';
  cellUrl: string = '';
  assignmentEpoch: number = 0;
  relayHostId: string = '';
  inviteExpiresAt: number = 0;
  e2eeFraming: number = 2;
}

export class RelayPairingJournalMetadata {
  v: number = 1;
  journalId: string = '';
  offerFingerprint: string = '';
  host: RelayJournalHost = new RelayJournalHost();
  relay: RelayJournalRelay = new RelayJournalRelay();
  installReqId: string = '';
  resumeConfirmReqId: string = '';
  pendingResumeTokenHash: string = '';
  winner?: string;
  authorizationMode?: string;
  createdAt: number = 0;
}

export class RelayPairingJournalSecrets {
  v: number = 1;
  journalId: string = '';
  deviceToken: string = '';
  inviteToken: string = '';
  pendingResumeToken: string = '';
}

export class RelayPairingJournal {
  metadata: RelayPairingJournalMetadata = new RelayPairingJournalMetadata();
  secrets: RelayPairingJournalSecrets = new RelayPairingJournalSecrets();
}

export enum RelayJournalState {
  NONE = 'none',
  OK = 'ok',
  UNREADABLE = 'unreadable'
}

export class RelayJournalReadResult {
  state: RelayJournalState = RelayJournalState.NONE;
  journal: RelayPairingJournal | null = null;
}

export class RelayOverlayRelay {
  v: number = 1;
  directorUrl: string = '';
  cellUrl: string = '';
  assignmentEpoch: number = 0;
  relayHostId: string = '';
  e2eeFraming: number = 2;
}

export class RelayOverlayEndpoint {
  id: string = 'relay';
  kind: string = 'relay';
  url: string = '';
}

export class RelayOverlayEntry {
  v: number = 2;
  hostId: string = '';
  endpoints: RelayOverlayEndpoint[] = [];
  relayHostId?: string;
  relay?: RelayOverlayRelay;
}

export class RelayDirectUpgrade {
  v: number = 1;
  hostId: string = '';
  reqId: string = '';
  pendingResumeTokenHash: string = '';
  createdAt: number = 0;
}

export class RelayJournalUnreadableError extends Error {
  constructor() {
    super('relay pairing journal is unreadable');
    this.name = 'RelayJournalUnreadableError';
  }
}

export class RelayJournalMismatchError extends Error {
  constructor() {
    super('relay pairing journal does not match');
    this.name = 'RelayJournalMismatchError';
  }
}


function asError(value: Object): Error {
  return value instanceof Error ? value as Error : new Error(String(value));
}

function asRecord(value: Object): Record<string, Object> | null {
  if (value === null || typeof value !== 'object' || Array.isArray(value)) {
    return null;
  }
  return value as Record<string, Object>;
}

function parseJson(text: string): Object | null {
  try {
    return JSON.parse(text) as Object;
  } catch (error) {
    return null;
  }
}

function readString(record: Record<string, Object>, key: string): string | null {
  const value: Object = record[key];
  return typeof value === 'string' ? value as string : null;
}

function readNumber(record: Record<string, Object>, key: string): number | null {
  const value: Object = record[key];
  return typeof value === 'number' ? value as number : null;
}

function parseCredentialRef(value: Object): RelayCredentialRef | null {
  const record: Record<string, Object> | null = asRecord(value);
  if (record === null) {
    return null;
  }
  const hash: string | null = readString(record, 'hash');
  const version: number | null = readNumber(record, 'version');
  const expiresAt: number | null = readNumber(record, 'expiresAt');
  if (hash === null || !RELAY_TOKEN_PATTERN.test(hash) ||
    version === null || !Number.isInteger(version) || version <= 0 ||
    expiresAt === null || !isSafeNonNegativeInteger(expiresAt)) {
    return null;
  }
  const ref = new RelayCredentialRef();
  ref.hash = hash;
  ref.version = version;
  ref.expiresAt = expiresAt;
  return ref;
}

function parsePendingRef(value: Object): RelayPendingRef | null {
  const record: Record<string, Object> | null = asRecord(value);
  if (record === null) {
    return null;
  }
  const hash: string | null = readString(record, 'hash');
  const reqId: string | null = readString(record, 'reqId');
  if (hash === null || !RELAY_TOKEN_PATTERN.test(hash) ||
    reqId === null || !isOpaqueId(reqId)) {
    return null;
  }
  const ref = new RelayPendingRef();
  ref.hash = hash;
  ref.reqId = reqId;
  return ref;
}

export function parseRelayCredentialMetadata(
  raw: string | null,
  expectedHostId: string
): RelayCredentialMetadata | null {
  if (raw === null || raw.length === 0) {
    return null;
  }
  const parsed: Object | null = parseJson(raw);
  const record: Record<string, Object> | null = parsed === null ? null : asRecord(parsed);
  if (record === null) {
    return null;
  }
  const hostId: string | null = readString(record, 'hostId');
  const updatedAt: number | null = readNumber(record, 'updatedAt');
  const current: RelayCredentialRef | null = parseCredentialRef(record['current']);
  if (readNumber(record, 'v') !== 1 || hostId === null || hostId !== expectedHostId ||
    updatedAt === null || !isSafeNonNegativeInteger(updatedAt) || current === null) {
    return null;
  }
  const metadata = new RelayCredentialMetadata();
  metadata.hostId = hostId;
  metadata.current = current;
  metadata.updatedAt = updatedAt;
  const graceValue: Object = record['grace'];
  if (graceValue !== undefined) {
    const grace: RelayCredentialRef | null = parseCredentialRef(graceValue);
    if (grace === null) {
      return null;
    }
    metadata.grace = grace;
  }
  const pendingValue: Object = record['pending'];
  if (pendingValue !== undefined) {
    const pending: RelayPendingRef | null = parsePendingRef(pendingValue);
    if (pending === null) {
      return null;
    }
    metadata.pending = pending;
  }
  return metadata;
}

function credentialRefRecord(ref: RelayCredentialRef): Record<string, Object> {
  const record: Record<string, Object> = {};
  record['hash'] = ref.hash;
  record['version'] = ref.version;
  record['expiresAt'] = ref.expiresAt;
  return record;
}

export function serializeRelayCredentialMetadata(metadata: RelayCredentialMetadata): string {
  const record: Record<string, Object> = {};
  record['v'] = 1;
  record['hostId'] = metadata.hostId;
  record['current'] = credentialRefRecord(metadata.current);
  if (metadata.grace !== undefined) {
    record['grace'] = credentialRefRecord(metadata.grace);
  }
  if (metadata.pending !== undefined) {
    const pending: Record<string, Object> = {};
    pending['hash'] = metadata.pending.hash;
    pending['reqId'] = metadata.pending.reqId;
    record['pending'] = pending;
  }
  record['updatedAt'] = metadata.updatedAt;
  return JSON.stringify(record);
}

function parseJournalHost(value: Object): RelayJournalHost | null {
  const record: Record<string, Object> | null = asRecord(value);
  if (record === null) {
    return null;
  }
  const id: string | null = readString(record, 'id');
  const name: string | null = readString(record, 'name');
  const endpoint: string | null = readString(record, 'endpoint');
  const publicKeyB64: string | null = readString(record, 'publicKeyB64');
  const lastConnected: number | null = readNumber(record, 'lastConnected');
  if (id === null || name === null || endpoint === null || publicKeyB64 === null ||
    lastConnected === null || !isSafeNonNegativeInteger(lastConnected)) {
    return null;
  }
  const host = new RelayJournalHost();
  host.id = id;
  host.name = name;
  host.endpoint = endpoint;
  host.publicKeyB64 = publicKeyB64;
  host.lastConnected = lastConnected;
  return host;
}

function parseJournalRelay(value: Object): RelayJournalRelay | null {
  const record: Record<string, Object> | null = asRecord(value);
  if (record === null) {
    return null;
  }
  const directorUrl: string | null = readString(record, 'directorUrl');
  const cellUrl: string | null = readString(record, 'cellUrl');
  const epoch: number | null = readNumber(record, 'assignmentEpoch');
  const relayHostId: string | null = readString(record, 'relayHostId');
  const inviteExpiresAt: number | null = readNumber(record, 'inviteExpiresAt');
  if (readNumber(record, 'v') !== 1 || readNumber(record, 'e2eeFraming') !== 2 ||
    directorUrl === null || cellUrl === null || relayHostId === null || inviteExpiresAt === null ||
    !isCanonicalHttpsOrigin(directorUrl) || !isCanonicalHttpsOrigin(cellUrl) ||
    epoch === null || !isSafeNonNegativeInteger(epoch) ||
    !RELAY_HOST_ID_PATTERN.test(relayHostId) ||
    !isSafeNonNegativeInteger(inviteExpiresAt) || inviteExpiresAt <= 0) {
    return null;
  }
  const relay = new RelayJournalRelay();
  relay.directorUrl = directorUrl;
  relay.cellUrl = cellUrl;
  relay.assignmentEpoch = epoch;
  relay.relayHostId = relayHostId;
  relay.inviteExpiresAt = inviteExpiresAt;
  return relay;
}

export function parseRelayJournalMetadata(raw: string | null): RelayPairingJournalMetadata | null {
  if (raw === null || raw.length === 0) {
    return null;
  }
  const parsed: Object | null = parseJson(raw);
  const record: Record<string, Object> | null = parsed === null ? null : asRecord(parsed);
  if (record === null) {
    return null;
  }
  const journalId: string | null = readString(record, 'journalId');
  const fingerprint: string | null = readString(record, 'offerFingerprint');
  const installReqId: string | null = readString(record, 'installReqId');
  const resumeConfirmReqId: string | null = readString(record, 'resumeConfirmReqId');
  const pendingHash: string | null = readString(record, 'pendingResumeTokenHash');
  const createdAt: number | null = readNumber(record, 'createdAt');
  const host: RelayJournalHost | null = parseJournalHost(record['host']);
  const relay: RelayJournalRelay | null = parseJournalRelay(record['relay']);
  if (readNumber(record, 'v') !== 1 || journalId === null || !isOpaqueId(journalId) ||
    fingerprint === null || !RELAY_TOKEN_PATTERN.test(fingerprint) ||
    installReqId === null || !isOpaqueId(installReqId) ||
    resumeConfirmReqId === null || !isOpaqueId(resumeConfirmReqId) ||
    pendingHash === null || !RELAY_TOKEN_PATTERN.test(pendingHash) ||
    createdAt === null || !isSafeNonNegativeInteger(createdAt) ||
    host === null || relay === null) {
    return null;
  }
  const metadata = new RelayPairingJournalMetadata();
  metadata.journalId = journalId;
  metadata.offerFingerprint = fingerprint;
  metadata.host = host;
  metadata.relay = relay;
  metadata.installReqId = installReqId;
  metadata.resumeConfirmReqId = resumeConfirmReqId;
  metadata.pendingResumeTokenHash = pendingHash;
  metadata.createdAt = createdAt;
  const winner: string | null = readString(record, 'winner');
  if (winner !== null) {
    if (winner !== 'direct' && winner !== 'relay') {
      return null;
    }
    metadata.winner = winner;
  }
  const mode: string | null = readString(record, 'authorizationMode');
  if (mode !== null) {
    if (mode !== 'authenticated-direct' && mode !== 'relay-basis') {
      return null;
    }
    metadata.authorizationMode = mode;
  }
  return metadata;
}

export function serializeRelayJournalMetadata(metadata: RelayPairingJournalMetadata): string {
  const host: Record<string, Object> = {};
  host['id'] = metadata.host.id;
  host['name'] = metadata.host.name;
  host['endpoint'] = metadata.host.endpoint;
  host['publicKeyB64'] = metadata.host.publicKeyB64;
  host['lastConnected'] = metadata.host.lastConnected;
  const relay: Record<string, Object> = {};
  relay['v'] = 1;
  relay['directorUrl'] = metadata.relay.directorUrl;
  relay['cellUrl'] = metadata.relay.cellUrl;
  relay['assignmentEpoch'] = metadata.relay.assignmentEpoch;
  relay['relayHostId'] = metadata.relay.relayHostId;
  relay['inviteExpiresAt'] = metadata.relay.inviteExpiresAt;
  relay['e2eeFraming'] = 2;
  const record: Record<string, Object> = {};
  record['v'] = 1;
  record['journalId'] = metadata.journalId;
  record['offerFingerprint'] = metadata.offerFingerprint;
  record['host'] = host;
  record['relay'] = relay;
  record['installReqId'] = metadata.installReqId;
  record['resumeConfirmReqId'] = metadata.resumeConfirmReqId;
  record['pendingResumeTokenHash'] = metadata.pendingResumeTokenHash;
  if (metadata.winner !== undefined) {
    record['winner'] = metadata.winner;
  }
  if (metadata.authorizationMode !== undefined) {
    record['authorizationMode'] = metadata.authorizationMode;
  }
  record['createdAt'] = metadata.createdAt;
  return JSON.stringify(record);
}

export function parseRelayJournalSecrets(raw: string | null): RelayPairingJournalSecrets | null {
  if (raw === null || raw.length === 0) {
    return null;
  }
  const parsed: Object | null = parseJson(raw);
  const record: Record<string, Object> | null = parsed === null ? null : asRecord(parsed);
  if (record === null) {
    return null;
  }
  const journalId: string | null = readString(record, 'journalId');
  const deviceToken: string | null = readString(record, 'deviceToken');
  const inviteToken: string | null = readString(record, 'inviteToken');
  const pendingResumeToken: string | null = readString(record, 'pendingResumeToken');
  if (readNumber(record, 'v') !== 1 || journalId === null || !isOpaqueId(journalId) ||
    deviceToken === null || deviceToken.length === 0 ||
    inviteToken === null || !RELAY_TOKEN_PATTERN.test(inviteToken) ||
    pendingResumeToken === null || !RELAY_TOKEN_PATTERN.test(pendingResumeToken)) {
    return null;
  }
  const secrets = new RelayPairingJournalSecrets();
  secrets.journalId = journalId;
  secrets.deviceToken = deviceToken;
  secrets.inviteToken = inviteToken;
  secrets.pendingResumeToken = pendingResumeToken;
  return secrets;
}

export function serializeRelayJournalSecrets(secrets: RelayPairingJournalSecrets): string {
  const record: Record<string, Object> = {};
  record['v'] = 1;
  record['journalId'] = secrets.journalId;
  record['deviceToken'] = secrets.deviceToken;
  record['inviteToken'] = secrets.inviteToken;
  record['pendingResumeToken'] = secrets.pendingResumeToken;
  return JSON.stringify(record);
}

function parseOverlayRelay(value: Object): RelayOverlayRelay | null {
  const record: Record<string, Object> | null = asRecord(value);
  if (record === null) {
    return null;
  }
  const directorUrl: string | null = readString(record, 'directorUrl');
  const cellUrl: string | null = readString(record, 'cellUrl');
  const epoch: number | null = readNumber(record, 'assignmentEpoch');
  const relayHostId: string | null = readString(record, 'relayHostId');
  if (readNumber(record, 'v') !== 1 || readNumber(record, 'e2eeFraming') !== 2 ||
    directorUrl === null || cellUrl === null || relayHostId === null ||
    !isCanonicalHttpsOrigin(directorUrl) || !isCanonicalHttpsOrigin(cellUrl) ||
    epoch === null || !isSafeNonNegativeInteger(epoch) || !RELAY_HOST_ID_PATTERN.test(relayHostId)) {
    return null;
  }
  const relay = new RelayOverlayRelay();
  relay.directorUrl = directorUrl;
  relay.cellUrl = cellUrl;
  relay.assignmentEpoch = epoch;
  relay.relayHostId = relayHostId;
  return relay;
}

function parseOverlayEntry(value: Object): RelayOverlayEntry | null {
  const record: Record<string, Object> | null = asRecord(value);
  if (record === null || readNumber(record, 'v') !== 2) {
    return null;
  }
  const hostId: string | null = readString(record, 'hostId');
  const endpointsValue: Object = record['endpoints'];
  if (hostId === null || hostId.length === 0 || !Array.isArray(endpointsValue)) {
    return null;
  }
  const rawEndpoints: Object[] = endpointsValue as Object[];
  if (rawEndpoints.length !== 1) {
    return null;
  }
  const endpointRecord: Record<string, Object> | null = asRecord(rawEndpoints[0]);
  if (endpointRecord === null) {
    return null;
  }
  const id: string | null = readString(endpointRecord, 'id');
  const kind: string | null = readString(endpointRecord, 'kind');
  const url: string | null = readString(endpointRecord, 'url');
  if (id !== 'relay' || kind !== 'relay' || url === null ||
    url.substring(0, 6) !== 'wss://' || url.indexOf('/v1/connect/') < 0) {
    return null;
  }
  const relayHostId: string | null = readString(record, 'relayHostId');
  const relayValue: Object = record['relay'];
  let relay: RelayOverlayRelay | undefined = undefined;
  if (relayHostId === null || relayValue === undefined) {
    if (relayHostId !== null || relayValue !== undefined) {
      return null;
    }
  } else {
    if (!RELAY_HOST_ID_PATTERN.test(relayHostId)) {
      return null;
    }
    const parsedRelay: RelayOverlayRelay | null = parseOverlayRelay(relayValue);
    if (parsedRelay === null || parsedRelay.relayHostId !== relayHostId) {
      return null;
    }
    relay = parsedRelay;
  }
  const entry = new RelayOverlayEntry();
  entry.hostId = hostId;
  const endpoint = new RelayOverlayEndpoint();
  endpoint.url = url;
  entry.endpoints = [endpoint];
  if (relay !== undefined && relayHostId !== null) {
    entry.relayHostId = relayHostId;
    entry.relay = relay;
  }
  return entry;
}

export function parseRelayOverlay(raw: string | null): RelayOverlayEntry[] {
  if (raw === null || raw.length === 0) {
    return [];
  }
  const parsed: Object | null = parseJson(raw);
  if (parsed === null || !Array.isArray(parsed)) {
    return [];
  }
  const items: Object[] = parsed as Object[];
  const entries: RelayOverlayEntry[] = [];
  for (let i = 0; i < items.length; i++) {
    const entry: RelayOverlayEntry | null = parseOverlayEntry(items[i]);
    if (entry !== null) {
      entries.push(entry);
    }
  }
  return entries;
}

function overlayEntryRecord(entry: RelayOverlayEntry): Record<string, Object> {
  const endpoint: Record<string, Object> = {};
  endpoint['id'] = 'relay';
  endpoint['kind'] = 'relay';
  endpoint['url'] = entry.endpoints[0].url;
  const record: Record<string, Object> = {};
  record['v'] = 2;
  record['hostId'] = entry.hostId;
  record['endpoints'] = [endpoint];
  if (entry.relayHostId !== undefined && entry.relay !== undefined) {
    record['relayHostId'] = entry.relayHostId;
    const relay: Record<string, Object> = {};
    relay['v'] = 1;
    relay['directorUrl'] = entry.relay.directorUrl;
    relay['cellUrl'] = entry.relay.cellUrl;
    relay['assignmentEpoch'] = entry.relay.assignmentEpoch;
    relay['relayHostId'] = entry.relay.relayHostId;
    relay['e2eeFraming'] = 2;
    record['relay'] = relay;
  }
  return record;
}

export function serializeRelayOverlay(entries: RelayOverlayEntry[]): string {
  const records: Record<string, Object>[] = [];
  for (let i = 0; i < entries.length; i++) {
    records.push(overlayEntryRecord(entries[i]));
  }
  return JSON.stringify(records);
}

export function parseRelayDirectUpgrade(raw: string | null, hostId: string): RelayDirectUpgrade | null {
  if (raw === null || raw.length === 0) {
    return null;
  }
  const parsed: Object | null = parseJson(raw);
  const record: Record<string, Object> | null = parsed === null ? null : asRecord(parsed);
  if (record === null) {
    return null;
  }
  const recordHostId: string | null = readString(record, 'hostId');
  const reqId: string | null = readString(record, 'reqId');
  const hash: string | null = readString(record, 'pendingResumeTokenHash');
  const createdAt: number | null = readNumber(record, 'createdAt');
  if (readNumber(record, 'v') !== 1 || recordHostId === null || recordHostId !== hostId ||
    reqId === null || !isOpaqueId(reqId) || hash === null || !RELAY_TOKEN_PATTERN.test(hash) ||
    createdAt === null || !isSafeNonNegativeInteger(createdAt)) {
    return null;
  }
  const upgrade = new RelayDirectUpgrade();
  upgrade.hostId = recordHostId;
  upgrade.reqId = reqId;
  upgrade.pendingResumeTokenHash = hash;
  upgrade.createdAt = createdAt;
  return upgrade;
}

export function serializeRelayDirectUpgrade(upgrade: RelayDirectUpgrade): string {
  const record: Record<string, Object> = {};
  record['v'] = 1;
  record['hostId'] = upgrade.hostId;
  record['reqId'] = upgrade.reqId;
  record['pendingResumeTokenHash'] = upgrade.pendingResumeTokenHash;
  record['createdAt'] = upgrade.createdAt;
  return JSON.stringify(record);
}

export function relayOverlayFromEndpoint(endpoint: MobileRelayEndpoint): RelayOverlayRelay {
  const relay = new RelayOverlayRelay();
  relay.directorUrl = endpoint.directorUrl;
  relay.cellUrl = endpoint.cellUrl;
  relay.assignmentEpoch = endpoint.assignmentEpoch;
  relay.relayHostId = endpoint.relayHostId;
  relay.e2eeFraming = 2;
  return relay;
}

export class RelayCredentialStore {
  private kv: KeyValueStore;
  private secrets: RelaySecretStore;
  private now: () => number;

  constructor(
    kv: KeyValueStore,
    secrets: RelaySecretStore,
    now: () => number = (): number => Date.now()
  ) {
    this.kv = kv;
    this.secrets = secrets;
    this.now = now;
  }

  readCredentialMetadata(hostId: string): Promise<RelayCredentialMetadata | null> {
    return this.kv.getString(this.credentialMetaKey(hostId)).then(
      (raw: string | null): RelayCredentialMetadata | null =>
        parseRelayCredentialMetadata(raw, hostId)
    );
  }

  /**
   * 只有 metadata 与 current token 同时存在才算可用。
   * 存储读失败/锁屏读不到按 unavailable（不清理任何键）。
   */
  async readCredential(hostId: string): Promise<RelayCredentialReadResult> {
    const result = new RelayCredentialReadResult();
    let metadata: RelayCredentialMetadata | null;
    try {
      metadata = await this.readCredentialMetadata(hostId);
    } catch (error) {
      result.state = RelayCredentialState.UNAVAILABLE;
      return result;
    }
    if (metadata === null) {
      result.state = RelayCredentialState.NONE;
      return result;
    }
    let currentToken: string | null;
    try {
      currentToken = await this.secrets.readSecret(relayCredentialAlias(hostId, RELAY_SLOT_CURRENT));
    } catch (error) {
      result.state = RelayCredentialState.UNAVAILABLE;
      return result;
    }
    if (currentToken === null) {
      result.state = RelayCredentialState.UNAVAILABLE;
      return result;
    }
    const credential = new RelayCredential();
    credential.hostId = hostId;
    credential.currentToken = currentToken;
    credential.current = metadata.current;
    credential.grace = metadata.grace;
    credential.pending = metadata.pending;
    if (metadata.grace !== undefined) {
      try {
        const graceToken: string | null =
          await this.secrets.readSecret(relayCredentialAlias(hostId, RELAY_SLOT_GRACE));
        if (graceToken !== null) {
          credential.graceToken = graceToken;
        }
      } catch (error) {
        // grace 缺失不影响 current 可用。
      }
    }
    if (metadata.pending !== undefined) {
      try {
        const pendingToken: string | null =
          await this.secrets.readSecret(relayCredentialAlias(hostId, RELAY_SLOT_PENDING));
        if (pendingToken !== null) {
          credential.pendingToken = pendingToken;
        }
      } catch (error) {
        // pending 缺失不影响 current 可用。
      }
    }
    result.state = RelayCredentialState.OK;
    result.credential = credential;
    return result;
  }

  /** 安装/轮换确认后的发布顺序：metadata → current Asset → overlay（最后）。 */
  async writeInstalledCredential(
    hostId: string,
    token: string,
    hash: string,
    version: number,
    expiresAt: number,
    relay: RelayOverlayRelay
  ): Promise<void> {
    const metadata = new RelayCredentialMetadata();
    metadata.hostId = hostId;
    metadata.updatedAt = this.now();
    const ref = new RelayCredentialRef();
    ref.hash = hash;
    ref.version = version;
    ref.expiresAt = expiresAt;
    metadata.current = ref;
    await this.kv.putString(this.credentialMetaKey(hostId), serializeRelayCredentialMetadata(metadata));
    try {
      await this.secrets.writeSecret(relayCredentialAlias(hostId, RELAY_SLOT_CURRENT), token);
    } catch (error) {
      try {
        await this.kv.deleteKey(this.credentialMetaKey(hostId));
      } catch (cleanupError) {
        // 元数据残留但没有 token：读取时按 unavailable，不宣称 Relay 可用。
      }
      throw asError(error);
    }
    // 新安装覆盖旧 metadata 后，旧 grace/pending 已无引用；尽力清理避免孤儿秘密。
    const staleSlots: string[] = [RELAY_SLOT_GRACE, RELAY_SLOT_PENDING];
    for (let i = 0; i < staleSlots.length; i++) {
      try {
        await this.secrets.deleteSecret(relayCredentialAlias(hostId, staleSlots[i]));
      } catch (cleanupError) {
        // 孤儿秘密不可达；移除主机时兜底。
      }
    }
    await this.upsertOverlay(hostId, relay);
  }

  updateCredentialMetadata(metadata: RelayCredentialMetadata): Promise<void> {
    metadata.updatedAt = this.now();
    return this.kv.putString(
      this.credentialMetaKey(metadata.hostId),
      serializeRelayCredentialMetadata(metadata)
    );
  }

  deleteCredentialMetadata(hostId: string): Promise<void> {
    return this.kv.deleteKey(this.credentialMetaKey(hostId));
  }

  readCredentialToken(hostId: string, slot: string): Promise<string | null> {
    return this.secrets.readSecret(relayCredentialAlias(hostId, slot));
  }

  writeCredentialToken(hostId: string, slot: string, token: string): Promise<void> {
    return this.secrets.writeSecret(relayCredentialAlias(hostId, slot), token);
  }

  deleteCredentialToken(hostId: string, slot: string): Promise<void> {
    return this.secrets.deleteSecret(relayCredentialAlias(hostId, slot));
  }

  async readJournal(): Promise<RelayJournalReadResult> {
    const result = new RelayJournalReadResult();
    let raw: string | null;
    try {
      raw = await this.kv.getString(RELAY_JOURNAL_KEY);
    } catch (error) {
      result.state = RelayJournalState.UNREADABLE;
      return result;
    }
    if (raw === null || raw.length === 0) {
      result.state = RelayJournalState.NONE;
      return result;
    }
    const metadata: RelayPairingJournalMetadata | null = parseRelayJournalMetadata(raw);
    if (metadata === null) {
      result.state = RelayJournalState.UNREADABLE;
      return result;
    }
    const secrets = new RelayPairingJournalSecrets();
    secrets.journalId = metadata.journalId;
    let deviceToken: string | null;
    let inviteToken: string | null;
    let pendingResumeToken: string | null;
    try {
      deviceToken = await this.secrets.readSecret(
        relayPairingAlias(metadata.journalId, 'deviceToken'));
      inviteToken = await this.secrets.readSecret(
        relayPairingAlias(metadata.journalId, 'inviteToken'));
      pendingResumeToken = await this.secrets.readSecret(
        relayPairingAlias(metadata.journalId, 'pendingResumeToken'));
    } catch (error) {
      result.state = RelayJournalState.UNREADABLE;
      return result;
    }
    if (deviceToken === null || inviteToken === null || pendingResumeToken === null ||
      !RELAY_TOKEN_PATTERN.test(inviteToken) || !RELAY_TOKEN_PATTERN.test(pendingResumeToken)) {
      result.state = RelayJournalState.UNREADABLE;
      return result;
    }
    secrets.deviceToken = deviceToken;
    secrets.inviteToken = inviteToken;
    secrets.pendingResumeToken = pendingResumeToken;
    const journal = new RelayPairingJournal();
    journal.metadata = metadata;
    journal.secrets = secrets;
    result.state = RelayJournalState.OK;
    result.journal = journal;
    return result;
  }

  /**
   * 写 journal：秘密先落盘，元数据最后；已存在但不可解析的 journal 不得覆盖。
   * 新 journal 覆盖旧的有效 journal 时，旧秘密在元数据写入成功后清理。
   */
  async writeJournal(journal: RelayPairingJournal): Promise<void> {
    const existing: RelayJournalReadResult = await this.readJournal();
    if (existing.state === RelayJournalState.UNREADABLE) {
      throw new RelayJournalUnreadableError();
    }
    const journalId: string = journal.metadata.journalId;
    try {
      await this.secrets.writeSecret(
        relayPairingAlias(journalId, 'deviceToken'), journal.secrets.deviceToken);
      await this.secrets.writeSecret(
        relayPairingAlias(journalId, 'inviteToken'), journal.secrets.inviteToken);
      await this.secrets.writeSecret(
        relayPairingAlias(journalId, 'pendingResumeToken'), journal.secrets.pendingResumeToken);
    } catch (error) {
      await this.clearJournalSecrets(journalId);
      throw asError(error);
    }
    try {
      await this.kv.putString(RELAY_JOURNAL_KEY, serializeRelayJournalMetadata(journal.metadata));
    } catch (error) {
      await this.clearJournalSecrets(journalId);
      throw asError(error);
    }
    if (existing.state === RelayJournalState.OK && existing.journal !== null &&
      existing.journal.metadata.journalId !== journalId) {
      await this.clearJournalSecrets(existing.journal.metadata.journalId);
    }
  }

  async updateJournal(metadata: RelayPairingJournalMetadata): Promise<void> {
    let raw: string | null;
    try {
      raw = await this.kv.getString(RELAY_JOURNAL_KEY);
    } catch (error) {
      throw new RelayJournalUnreadableError();
    }
    const existing: RelayPairingJournalMetadata | null = parseRelayJournalMetadata(raw);
    if (existing === null) {
      throw new RelayJournalUnreadableError();
    }
    if (existing.journalId !== metadata.journalId) {
      throw new RelayJournalMismatchError();
    }
    await this.kv.putString(RELAY_JOURNAL_KEY, serializeRelayJournalMetadata(metadata));
  }

  /** 换票成功后更新 journal 的 device token；journal 不匹配/不可读时拒绝。 */
  async updateJournalDeviceToken(journalId: string, deviceToken: string): Promise<void> {
    const journal: RelayJournalReadResult = await this.readJournal();
    if (journal.state !== RelayJournalState.OK || journal.journal === null ||
      journal.journal.metadata.journalId !== journalId) {
      throw new RelayJournalMismatchError();
    }
    await this.secrets.writeSecret(
      relayPairingAlias(journalId, 'deviceToken'), deviceToken);
  }

  /** 只清除匹配 journalId 的 journal；不可解析时保留原文。 */
  async clearJournal(journalId: string): Promise<void> {
    let raw: string | null;
    try {
      raw = await this.kv.getString(RELAY_JOURNAL_KEY);
    } catch (error) {
      return;
    }
    if (raw === null || raw.length === 0) {
      return;
    }
    const metadata: RelayPairingJournalMetadata | null = parseRelayJournalMetadata(raw);
    if (metadata === null || metadata.journalId !== journalId) {
      return;
    }
    await this.kv.deleteKey(RELAY_JOURNAL_KEY);
    await this.clearJournalSecrets(journalId);
  }

  private async clearJournalSecrets(journalId: string): Promise<void> {
    const fields: string[] = ['deviceToken', 'inviteToken', 'pendingResumeToken'];
    for (let i = 0; i < fields.length; i++) {
      try {
        await this.secrets.deleteSecret(relayPairingAlias(journalId, fields[i]));
      } catch (error) {
        // 尽力清理；残留秘密不影响 journal 语义（无元数据即不可用）。
      }
    }
  }

  isJournalExpired(metadata: RelayPairingJournalMetadata, now: number = this.now()): boolean {
    return metadata.relay.inviteExpiresAt + RELAY_JOURNAL_ABANDON_GRACE_MS <= now;
  }

  async readOverlay(): Promise<RelayOverlayEntry[]> {
    try {
      return parseRelayOverlay(await this.kv.getString(RELAY_OVERLAY_KEY));
    } catch (error) {
      return [];
    }
  }

  async readOverlayEntry(hostId: string): Promise<RelayOverlayEntry | null> {
    const entries: RelayOverlayEntry[] = await this.readOverlay();
    for (let i = 0; i < entries.length; i++) {
      if (entries[i].hostId === hostId) {
        return entries[i];
      }
    }
    return null;
  }

  async upsertOverlay(hostId: string, relay: RelayOverlayRelay): Promise<void> {
    const entries: RelayOverlayEntry[] = await this.readOverlayForMutation();
    const next: RelayOverlayEntry[] = [];
    for (let i = 0; i < entries.length; i++) {
      if (entries[i].hostId !== hostId) {
        next.push(entries[i]);
      }
    }
    const entry = new RelayOverlayEntry();
    entry.hostId = hostId;
    const endpoint = new RelayOverlayEndpoint();
    endpoint.url = relayConnectWebSocketUrl(relay.cellUrl, relay.relayHostId);
    entry.endpoints = [endpoint];
    entry.relayHostId = relay.relayHostId;
    entry.relay = relay;
    next.push(entry);
    await this.kv.putString(RELAY_OVERLAY_KEY, serializeRelayOverlay(next));
  }

  /** 修改前读取：JSON 不可读时抛错，避免用空数组覆盖其他主机。 */
  private async readOverlayForMutation(): Promise<RelayOverlayEntry[]> {
    let raw: string | null;
    try {
      raw = await this.kv.getString(RELAY_OVERLAY_KEY);
    } catch (error) {
      throw asError(error);
    }
    if (raw === null || raw.length === 0) {
      return [];
    }
    const parsed: Object | null = parseJson(raw);
    if (parsed === null || !Array.isArray(parsed)) {
      throw new Error('relay overlay is unreadable');
    }
    return parseRelayOverlay(raw);
  }

  /**
   * 删除 overlay 条目。整段 JSON 不可解析时直接删除该缓存键（无法恢复任何条目），
   * 避免损坏 overlay 永久阻塞主机移除；可解析但个别元素非法时保留其余条目。
   */
  async removeOverlay(hostId: string): Promise<void> {
    let raw: string | null;
    try {
      raw = await this.kv.getString(RELAY_OVERLAY_KEY);
    } catch (error) {
      throw asError(error);
    }
    if (raw === null || raw.length === 0) {
      return;
    }
    const parsed: Object | null = parseJson(raw);
    if (parsed === null || !Array.isArray(parsed)) {
      await this.kv.deleteKey(RELAY_OVERLAY_KEY);
      return;
    }
    const entries: RelayOverlayEntry[] = parseRelayOverlay(raw);
    const next: RelayOverlayEntry[] = [];
    for (let i = 0; i < entries.length; i++) {
      if (entries[i].hostId !== hostId) {
        next.push(entries[i]);
      }
    }
    if (next.length === entries.length) {
      return;
    }
    await this.kv.putString(RELAY_OVERLAY_KEY, serializeRelayOverlay(next));
  }

  readDirectUpgrade(hostId: string): Promise<RelayDirectUpgrade | null> {
    return this.kv.getString(this.upgradeMetaKey(hostId)).then(
      (raw: string | null): RelayDirectUpgrade | null => parseRelayDirectUpgrade(raw, hostId)
    );
  }

  readUpgradeToken(hostId: string): Promise<string | null> {
    return this.secrets.readSecret(relayUpgradeAlias(hostId));
  }

  async writeDirectUpgrade(upgrade: RelayDirectUpgrade, pendingToken: string): Promise<void> {
    await this.kv.putString(this.upgradeMetaKey(upgrade.hostId), serializeRelayDirectUpgrade(upgrade));
    try {
      await this.secrets.writeSecret(relayUpgradeAlias(upgrade.hostId), pendingToken);
    } catch (error) {
      try {
        await this.kv.deleteKey(this.upgradeMetaKey(upgrade.hostId));
      } catch (cleanupError) {
        // 无 token 的升级元数据不可用；由清理重试兜底。
      }
      throw asError(error);
    }
  }

  async clearDirectUpgrade(hostId: string): Promise<void> {
    await this.kv.deleteKey(this.upgradeMetaKey(hostId));
    try {
      await this.secrets.deleteSecret(relayUpgradeAlias(hostId));
    } catch (error) {
      // 元数据已删；残留 token 不可达。
    }
  }

  /**
   * 移除主机时的 Relay 清理：overlay → metadata → journal/upgrade → Assets。
   * 尽力执行全部步骤，最后抛出第一个错误，让主机移除保留意图并重试。
   */
  async removeHostRelayData(hostId: string): Promise<void> {
    let firstError: Error | null = null;
    const capture = async (operation: () => Promise<void>): Promise<void> => {
      try {
        await operation();
      } catch (error) {
        if (firstError === null) {
          firstError = error as Error;
        }
      }
    };
    await capture((): Promise<void> => this.removeOverlay(hostId));
    await capture((): Promise<void> => this.kv.deleteKey(this.credentialMetaKey(hostId)));
    await capture((): Promise<void> => this.kv.deleteKey(this.upgradeMetaKey(hostId)));
    try {
      const journal: RelayJournalReadResult = await this.readJournal();
      if (journal.state === RelayJournalState.OK && journal.journal !== null) {
        const journalId: string = journal.journal.metadata.journalId;
        if (journal.journal.metadata.host.id === hostId) {
          await capture((): Promise<void> => this.clearJournal(journalId));
        }
      }
    } catch (error) {
      // journal 不可读时保留原文，不当作本主机所有。
    }
    const slots: string[] = [RELAY_SLOT_CURRENT, RELAY_SLOT_GRACE, RELAY_SLOT_PENDING];
    for (let i = 0; i < slots.length; i++) {
      const slot: string = slots[i];
      await capture((): Promise<void> =>
        this.secrets.deleteSecret(relayCredentialAlias(hostId, slot)));
    }
    await capture((): Promise<void> => this.secrets.deleteSecret(relayUpgradeAlias(hostId)));
    if (firstError !== null) {
      throw asError(firstError);
    }
  }

  private credentialMetaKey(hostId: string): string {
    return `${RELAY_CREDENTIAL_META_PREFIX}${hostId}`;
  }

  private upgradeMetaKey(hostId: string): string {
    return `${RELAY_UPGRADE_META_PREFIX}${hostId}`;
  }
}

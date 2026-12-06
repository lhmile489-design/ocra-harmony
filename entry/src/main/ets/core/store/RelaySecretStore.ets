/**
 * Relay 秘密存储抽象（只进 Asset；不进 Preferences/日志）。
 * 契约：docs/数据库设计.md §3.2.1。单条目标 ≤256 B，硬上限 1024 B。
 */
export const RELAY_SECRET_MAX_BYTES: number = 1024;

export const RELAY_CREDENTIAL_ALIAS_PREFIX: string = 'orca.relay.credential.';
export const RELAY_PAIRING_ALIAS_PREFIX: string = 'orca.relay.pairing.';
export const RELAY_UPGRADE_ALIAS_PREFIX: string = 'orca.relay.upgrade.';

export function relayCredentialAlias(hostId: string, slot: string): string {
  return `${RELAY_CREDENTIAL_ALIAS_PREFIX}${hostId}.${slot}`;
}

export function relayPairingAlias(journalId: string, field: string): string {
  return `${RELAY_PAIRING_ALIAS_PREFIX}${journalId}.${field}`;
}

export function relayUpgradeAlias(hostId: string): string {
  return `${RELAY_UPGRADE_ALIAS_PREFIX}${hostId}.pendingToken`;
}

export interface RelaySecretStore {
  readSecret(alias: string): Promise<string | null>;
  writeSecret(alias: string, value: string): Promise<void>;
  deleteSecret(alias: string): Promise<void>;
}

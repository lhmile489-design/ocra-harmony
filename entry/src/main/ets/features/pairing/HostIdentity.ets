/**
 * 配对主机身份解析（M1-03）。
 * 契约：docs/数据库设计.md §2.1、§4；mobile/src/host-catalog/host-names.ts、
 * host-store.ts（resolvePairingHostIdentity）。
 * 同一 pinned 公钥复用 host id/名称；否则使用 host-<毫秒时间戳> 与下一个 Host <n>。
 */
import { StoredHostProfile } from '../../core/store/HostProfile';

export const GENERATED_HOST_NAME_PATTERN: RegExp = /^Host (\d+)$/;

export class PairingHostIdentity {
  id: string = '';
  name: string = '';
  existing: boolean = false;
}

export function getNextHostName(hosts: StoredHostProfile[]): string {
  let largest: number = 0;
  for (let i = 0; i < hosts.length; i++) {
    const match: RegExpExecArray | null = GENERATED_HOST_NAME_PATTERN.exec(hosts[i].name);
    if (match === null) {
      continue;
    }
    const value: number = Number.parseInt(match[1], 10);
    if (value > largest) {
      largest = value;
    }
  }
  return `Host ${largest + 1}`;
}

export function resolvePairingHostIdentity(
  hosts: StoredHostProfile[],
  publicKeyB64: string,
  newHostId: string
): PairingHostIdentity {
  const identity = new PairingHostIdentity();
  for (let i = 0; i < hosts.length; i++) {
    if (hosts[i].publicKeyB64 === publicKeyB64) {
      identity.id = hosts[i].id;
      identity.name = hosts[i].name;
      identity.existing = true;
      return identity;
    }
  }
  identity.id = newHostId;
  identity.name = getNextHostName(hosts);
  identity.existing = false;
  return identity;
}

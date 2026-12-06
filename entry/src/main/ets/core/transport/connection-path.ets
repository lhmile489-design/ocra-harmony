/**
 * 连接路径分类（M4-03B）：relay / 直连 LAN / 直连 Tailscale。
 * 依据（只读）：src/shared/remote-runtime/remote-runtime-tailscale-hint.ts、
 * mobile/src/transport/relay/mobile-direct-endpoint-probe.ts。
 */

export enum ConnectionPath {
  NONE = 'none',
  LAN = 'lan',
  TAILSCALE = 'tailscale',
  RELAY = 'relay'
}

const TAILSCALE_MAGIC_DNS_SUFFIX: RegExp = /(?:^|\.)ts\.net$/i;
const IPV4_LITERAL: RegExp =
  /^(?:25[0-5]|2[0-4]\d|1\d\d|[1-9]?\d)(?:\.(?:25[0-5]|2[0-4]\d|1\d\d|[1-9]?\d)){3}$/;
const TAILSCALE_CGNAT: RegExp = /^100\.(?:6[4-9]|[7-9]\d|1[01]\d|12[0-7])\./;
const TAILSCALE_IPV6: RegExp = /^fd7a:115c:a1e0:/i;

/** 从 ws://host:port、wss://host、host:port 中提取主机名（IPv6 去括号）。 */
export function endpointHost(endpoint: string): string | null {
  if (endpoint.length === 0) {
    return null;
  }
  let rest: string = endpoint.trim();
  const scheme: number = rest.indexOf('://');
  if (scheme >= 0) {
    rest = rest.slice(scheme + 3);
  }
  const end: number = rest.search(/[/?#]/);
  if (end >= 0) {
    rest = rest.slice(0, end);
  }
  if (rest.startsWith('[')) {
    const close: number = rest.indexOf(']');
    return close > 0 ? rest.slice(1, close).toLowerCase() : null;
  }
  const colon: number = rest.lastIndexOf(':');
  if (colon > 0) {
    rest = rest.slice(0, colon);
  }
  const host: string = rest.toLowerCase().replace(/\.$/, '');
  return host.length === 0 ? null : host;
}

export function isTailscaleEndpoint(endpoint: string): boolean {
  const host: string | null = endpointHost(endpoint);
  if (host === null) {
    return false;
  }
  return TAILSCALE_MAGIC_DNS_SUFFIX.test(host) ||
    (IPV4_LITERAL.test(host) && TAILSCALE_CGNAT.test(host)) ||
    TAILSCALE_IPV6.test(host);
}

export function directPathForEndpoint(endpoint: string): ConnectionPath {
  return isTailscaleEndpoint(endpoint) ? ConnectionPath.TAILSCALE : ConnectionPath.LAN;
}

export function connectionPathFromString(value: string): ConnectionPath {
  if (value === ConnectionPath.RELAY) {
    return ConnectionPath.RELAY;
  }
  if (value === ConnectionPath.TAILSCALE) {
    return ConnectionPath.TAILSCALE;
  }
  if (value === ConnectionPath.LAN) {
    return ConnectionPath.LAN;
  }
  return ConnectionPath.NONE;
}

function isLanLikeHost(host: string): boolean {
  if (host === 'localhost' || host === '127.0.0.1' || host === '10.0.2.2') {
    return true;
  }
  if (host.endsWith('.local')) {
    return true;
  }
  return /^192\.168\./.test(host) || /^10\./.test(host) ||
    /^172\.(?:1[6-9]|2\d|3[01])\./.test(host);
}

/** 回切探测超时：LAN/loopback 4 s，其他 12 s（Tailscale/公网）。 */
export function directProbeTimeoutMs(endpoint: string): number {
  const host: string | null = endpointHost(endpoint);
  if (host !== null && isLanLikeHost(host)) {
    return 4_000;
  }
  return 12_000;
}

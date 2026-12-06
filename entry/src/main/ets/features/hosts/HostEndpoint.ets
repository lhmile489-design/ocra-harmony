import { AppI18n } from '../../core/i18n/AppI18n';

/**
 * 主机地址规范化（M1-05）。
 * 契约：docs/API.md 2.7.5、docs/数据库设计.md §4；
 * mobile/src/transport/hosts/host-endpoint.ts、host-endpoint-edit.ts。
 * 接受 host[:port] 或 ws(s)://，默认端口 6768；禁止路径/查询/用户信息。
 */

export const DEFAULT_HOST_PORT: string = '6768';

export class EndpointNormalizeResult {
  ok: boolean = false;
  endpoint: string = '';
  error: string = '';
}

const HOST_PATTERN: RegExp =
  /^[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?(?:\.[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?)*$/;
const IPV4_PATTERN: RegExp = /^(?:0|[1-9]\d{0,2})(?:\.(?:0|[1-9]\d{0,2})){3}$/;

function fail(error: string): EndpointNormalizeResult {
  const result = new EndpointNormalizeResult();
  result.error = error;
  return result;
}

function isValidPort(port: string): boolean {
  if (!/^\d{1,5}$/.test(port)) {
    return false;
  }
  const value: number = Number.parseInt(port, 10);
  return value >= 1 && value <= 65535;
}

function validateHost(host: string): string {
  if (host.length === 0) {
    return AppI18n.text('m3_048');
  }
  if (/[\s/?#@[\]]/.test(host)) {
    return AppI18n.text('m3_049');
  }
  if (IPV4_PATTERN.test(host)) {
    const octets: string[] = host.split('.');
    for (let i = 0; i < octets.length; i++) {
      if (Number.parseInt(octets[i], 10) > 255) {
        return AppI18n.text('m3_050');
      }
    }
    return '';
  }
  if (host.includes(':')) {
    if (host.includes('.')) {
      return AppI18n.text('m3_049');
    }
    return AppI18n.text('m3_051');
  }
  if (!HOST_PATTERN.test(host)) {
    return AppI18n.text('m3_052');
  }
  return '';
}

function formatHost(host: string): string {
  return host.includes(':') ? `[${host}]` : host;
}

/** 规范化输入；fallbackPort/fallbackScheme 用于编辑现有 wss 主机。 */
export function normalizeHostEndpoint(
  input: string,
  fallbackPort: string = DEFAULT_HOST_PORT,
  fallbackScheme: string = 'ws'
): EndpointNormalizeResult {
  const trimmed: string = input.trim();
  if (trimmed.length === 0) {
    return fail(AppI18n.text('m3_048'));
  }
  const scheme: string = fallbackScheme === 'wss' ? 'wss' : 'ws';
  if (/^[a-zA-Z][a-zA-Z0-9+.-]*:\/\//.test(trimmed)) {
    const schemeMatch: RegExpExecArray | null =
      /^([a-zA-Z][a-zA-Z0-9+.-]*):\/\//.exec(trimmed);
    if (schemeMatch === null) {
      return fail(AppI18n.text('m3_049'));
    }
    const rawScheme: string = schemeMatch[1].toLowerCase();
    if (rawScheme !== 'ws' && rawScheme !== 'wss') {
      return fail(AppI18n.text('m3_053'));
    }
    const rest: string = trimmed.slice(schemeMatch[0].length);
    if (rest.length === 0) {
      return fail(AppI18n.text('m3_048'));
    }
    if (rest.indexOf('/') >= 0 || rest.indexOf('?') >= 0 || rest.indexOf('#') >= 0) {
      return fail(AppI18n.text('m3_054'));
    }
    if (rest.indexOf('@') >= 0) {
      return fail(AppI18n.text('m3_055'));
    }
    let host: string = rest;
    let port: string = rawScheme === 'wss' ? '443' : DEFAULT_HOST_PORT;
    if (rest.startsWith('[')) {
      const close: number = rest.indexOf(']');
      if (close < 0) {
        return fail(AppI18n.text('m3_056'));
      }
      host = rest.slice(1, close);
      const tail: string = rest.slice(close + 1);
      if (tail.length > 0) {
        if (!tail.startsWith(':')) {
          return fail(AppI18n.text('m3_049'));
        }
        port = tail.slice(1);
      }
      if (!/^[0-9a-fA-F:]+$/.test(host)) {
        return fail(AppI18n.text('m3_056'));
      }
    } else {
      const colon: number = rest.lastIndexOf(':');
      if (colon >= 0) {
        host = rest.slice(0, colon);
        port = rest.slice(colon + 1);
      }
    }
    const hostError: string = validateHost(host);
    if (hostError.length > 0) {
      return fail(hostError);
    }
    if (!isValidPort(port)) {
      return fail(AppI18n.text('m3_057'));
    }
    const result = new EndpointNormalizeResult();
    result.ok = true;
    result.endpoint = `${rawScheme}://${formatHost(host)}:${port}`;
    return result;
  }

  if (trimmed.indexOf('/') >= 0 || trimmed.indexOf('?') >= 0 ||
    trimmed.indexOf('#') >= 0 || trimmed.indexOf('@') >= 0) {
    return fail(AppI18n.text('m3_058'));
  }
  let host: string = trimmed;
  let port: string = fallbackPort;
  if (trimmed.startsWith('[')) {
    const close: number = trimmed.indexOf(']');
    if (close < 0) {
      return fail(AppI18n.text('m3_056'));
    }
    host = trimmed.slice(1, close);
    const tail: string = trimmed.slice(close + 1);
    if (tail.length > 0) {
      if (!tail.startsWith(':')) {
        return fail(AppI18n.text('m3_049'));
      }
      port = tail.slice(1);
    }
  } else {
    const colon: number = trimmed.lastIndexOf(':');
    if (colon >= 0) {
      host = trimmed.slice(0, colon);
      port = trimmed.slice(colon + 1);
    }
  }
  const hostError: string = validateHost(host);
  if (hostError.length > 0) {
    return fail(hostError);
  }
  if (!isValidPort(port)) {
    return fail(AppI18n.text('m3_057'));
  }
  const result = new EndpointNormalizeResult();
  result.ok = true;
  result.endpoint = `${scheme}://${formatHost(host)}:${port}`;
  return result;
}

/** 展示用地址：去掉 ws(s)://，保留端口。 */
export function displayHostEndpoint(endpoint: string): string {
  const match: RegExpExecArray | null =
    /^(ws|wss):\/\/([^/?#:]+)(?::(\d+))?$/i.exec(endpoint);
  if (match === null) {
    return endpoint;
  }
  const host: string = match[2];
  const port: string = match[3] === undefined
    ? (match[1].toLowerCase() === 'wss' ? '443' : DEFAULT_HOST_PORT)
    : match[3];
  return `${host}:${port}`;
}

export function endpointScheme(endpoint: string): string {
  return /^wss:\/\//i.test(endpoint) ? 'wss' : 'ws';
}

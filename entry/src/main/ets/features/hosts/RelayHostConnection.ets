/**
 * 通过 Relay 恢复主机连接（M4-02B）：overlay + current/grace resume token →
 * Director /v1/resolve → RelayRpcClient（E2EE v2）→ 返回已鉴权客户端。
 * 自动路径选择/回切/轮换由 M4-03 负责；本文件只提供显式 Relay 连接能力。
 */
import { ConnectionLogStore } from '../../core/diagnostics/ConnectionLogStore';
import {
  MobileRelayEndpoint,
  RelayCloseKind
} from '../../core/relay/relay-contract';
import {
  RelayDirectorHttpError,
  RelayHttpClient,
  RelayResolveResult,
  RelayResolveTimeoutBudget,
  resolveResumeEndpoint
} from '../../core/relay/relay-director';
import { RelayHandshakeCryptoFactory, RelayHelloInfo, RelayOuterError } from '../../core/relay/relay-link';
import {
  RelayCredentialMismatchError,
  RelayRpcClient,
  RelayRpcClientOptions
} from '../../core/relay/relay-rpc-client';
import { RelaySocketFactory } from '../../core/relay/relay-socket';
import { HostCatalogStore } from '../../core/store/HostCatalogStore';
import { StoredHostProfile } from '../../core/store/HostProfile';
import {
  RelayCredential,
  RelayCredentialState,
  RelayCredentialStore,
  RelayOverlayEntry,
  RelayOverlayRelay,
  relayOverlayFromEndpoint
} from '../../core/store/RelayCredentialStore';

const RELAY_STATUS_TIMEOUT_MS: number = 5_000;

export class RelayHostConnectionResult {
  hostId: string = '';
  client: RelayRpcClient | null = null;
  endpoint: MobileRelayEndpoint = new MobileRelayEndpoint();
  hello: RelayHelloInfo | null = null;
  credentialVersion: number = 0;
  acceptedAs: string = '';
}

export class RelayHostConnectionArgs {
  hostId: string = '';
  hosts: HostCatalogStore | null = null;
  relayStore: RelayCredentialStore | null = null;
  socketFactory: RelaySocketFactory | null = null;
  cryptoFactory: RelayHandshakeCryptoFactory | null = null;
  http: RelayHttpClient | null = null;
}

class DialCredential {
  token: string = '';
  version: number = 0;
}

function overlayEndpoint(entry: RelayOverlayEntry): MobileRelayEndpoint | null {
  if (entry.relay === undefined) {
    return null;
  }
  const relay: RelayOverlayRelay = entry.relay;
  const endpoint = new MobileRelayEndpoint();
  endpoint.directorUrl = relay.directorUrl;
  endpoint.cellUrl = relay.cellUrl;
  endpoint.assignmentEpoch = relay.assignmentEpoch;
  endpoint.relayHostId = relay.relayHostId;
  endpoint.e2eeFraming = 2;
  return endpoint;
}

function hostLabel(origin: string): string {
  return origin.substring(origin.indexOf('://') + 3);
}

function credentialCandidates(credential: RelayCredential, now: number): DialCredential[] {
  const candidates: DialCredential[] = [];
  if (credential.current.expiresAt > now) {
    const current = new DialCredential();
    current.token = credential.currentToken;
    current.version = credential.current.version;
    candidates.push(current);
  }
  if (credential.graceToken !== undefined && credential.grace !== undefined &&
    credential.grace.expiresAt > now) {
    const grace = new DialCredential();
    grace.token = credential.graceToken;
    grace.version = credential.grace.version;
    candidates.push(grace);
  }
  return candidates;
}

/**
 * 连接指定主机的 Relay 路径。调用方负责在使用后 close() 返回的 client。
 * 失败时抛出最后一次错误；日志只记录 host/epoch/code，不含 token。
 */
export async function connectHostViaRelay(
  args: RelayHostConnectionArgs
): Promise<RelayHostConnectionResult> {
  const hosts: HostCatalogStore | null = args.hosts;
  const relayStore: RelayCredentialStore | null = args.relayStore;
  const socketFactory: RelaySocketFactory | null = args.socketFactory;
  const cryptoFactory: RelayHandshakeCryptoFactory | null = args.cryptoFactory;
  const http: RelayHttpClient | null = args.http;
  if (hosts === null || relayStore === null || socketFactory === null ||
    cryptoFactory === null || http === null) {
    throw new Error('relay connection dependencies are incomplete');
  }
  const hostId: string = args.hostId;
  const storedHosts: StoredHostProfile[] | null = await hosts.loadHosts();
  if (storedHosts === null) {
    throw new Error('host list is unreadable');
  }
  let host: StoredHostProfile | null = null;
  for (let i = 0; i < storedHosts.length; i++) {
    if (storedHosts[i].id === hostId) {
      host = storedHosts[i];
      break;
    }
  }
  if (host === null) {
    throw new Error('host not found');
  }
  const overlay: RelayOverlayEntry | null = await relayStore.readOverlayEntry(hostId);
  if (overlay === null) {
    throw new Error('relay routing is not available for this host');
  }
  const endpoint: MobileRelayEndpoint | null = overlayEndpoint(overlay);
  if (endpoint === null) {
    throw new Error('relay endpoint is missing');
  }
  const credentialResult = await relayStore.readCredential(hostId);
  if (credentialResult.state !== RelayCredentialState.OK || credentialResult.credential === null) {
    throw new Error('relay credential is unavailable');
  }
  const deviceToken: string | null = await hosts.readToken(hostId);
  if (deviceToken === null || deviceToken.length === 0) {
    throw new Error('device token is unavailable');
  }
  const candidates: DialCredential[] = credentialCandidates(credentialResult.credential, Date.now());
  if (candidates.length === 0) {
    throw new Error('relay credential is expired');
  }
  const budget = new RelayResolveTimeoutBudget();
  let lastError: Error = new Error('relay connection failed');
  let currentEndpoint: MobileRelayEndpoint = endpoint;

  for (let i = 0; i < candidates.length; i++) {
    const candidate: DialCredential = candidates[i];
    ConnectionLogStore.record(
      hostId, 'info', 'Relay resolve started',
      hostLabel(currentEndpoint.directorUrl), 'relay-resolve-start');
    let resolved: RelayResolveResult;
    try {
      resolved = await resolveResumeEndpoint(currentEndpoint, candidate.token, http, budget);
    } catch (error) {
      lastError = error as Error;
      ConnectionLogStore.record(
        hostId, 'warn', 'Relay resolve failed',
        error instanceof RelayDirectorHttpError
          ? `status ${(error as RelayDirectorHttpError).status}`
          : (error as Error).message,
        'relay-resolve-fail');
      if (error instanceof RelayDirectorHttpError &&
        (error as RelayDirectorHttpError).status === 401) {
        continue;
      }
      throw error as Error;
    }
    ConnectionLogStore.record(
      hostId, 'info', 'Relay resolve succeeded',
      `${hostLabel(resolved.endpoint.cellUrl)} epoch ${resolved.endpoint.assignmentEpoch}`,
      'relay-resolve-ok');
    if (resolved.endpoint.cellUrl !== currentEndpoint.cellUrl ||
      resolved.endpoint.assignmentEpoch !== currentEndpoint.assignmentEpoch) {
      currentEndpoint = resolved.endpoint;
      try {
        await relayStore.upsertOverlay(hostId, relayOverlayFromEndpoint(currentEndpoint));
      } catch (error) {
        // 路由缓存写入失败不阻断本次连接；下次解析会重试。
      }
    }

    const options = new RelayRpcClientOptions();
    options.cellUrl = currentEndpoint.cellUrl;
    options.relayHostId = currentEndpoint.relayHostId;
    options.credential = candidate.token;
    options.expectedCredentialKind = 'resume';
    options.deviceToken = deviceToken;
    options.desktopPublicKeyB64 = host.publicKeyB64;
    options.expectedCredentialVersion = candidate.version;
    options.requestTimeoutMs = RELAY_STATUS_TIMEOUT_MS;
    const client = new RelayRpcClient(options, socketFactory, cryptoFactory);
    try {
      const hello: RelayHelloInfo = await client.connect();
      ConnectionLogStore.record(
        hostId, 'success', 'Relay connected',
        `v${hello.acceptedCredentialVersion} ${hello.acceptedAs}`, 'relay-connected');
      const result = new RelayHostConnectionResult();
      result.hostId = hostId;
      result.client = client;
      result.endpoint = currentEndpoint;
      result.hello = hello;
      result.credentialVersion = hello.acceptedCredentialVersion;
      result.acceptedAs = hello.acceptedAs;
      return result;
    } catch (error) {
      client.close();
      lastError = error as Error;
      if (error instanceof RelayOuterError) {
        if ((error as RelayOuterError).authRejected) {
          ConnectionLogStore.record(
            hostId, 'error', 'Device authentication rejected', '', 'authentication-rejected');
          throw error as Error;
        }
        if (error.kind === RelayCloseKind.CREDENTIAL_REFUSED) {
          ConnectionLogStore.record(
            hostId, 'warn', 'Relay credential refused',
            `v${candidate.version}`, 'relay-credential-refused');
          continue;
        }
        if (error.kind === RelayCloseKind.HOST_OFFLINE) {
          ConnectionLogStore.record(hostId, 'warn', 'Relay host offline', '', 'relay-host-offline');
        } else if (error.kind === RelayCloseKind.SIGNED_OUT) {
          ConnectionLogStore.record(hostId, 'warn', 'Relay desktop signed out', '', 'relay-signed-out');
        } else {
          ConnectionLogStore.record(
            hostId, 'warn', 'Relay connection closed', `code ${(error as RelayOuterError).code}`,
            'relay-hello-rejected');
        }
        throw error as Error;
      }
      if (error instanceof RelayCredentialMismatchError) {
        ConnectionLogStore.record(
          hostId, 'warn', 'Relay credential version mismatch', '', 'relay-credential-refused');
        throw error as Error;
      }
      throw error as Error;
    }
  }
  throw lastError;
}

/** 连接后执行一次 status.get 并关闭；供设备自检/排障使用。 */
export async function probeHostViaRelay(
  args: RelayHostConnectionArgs
): Promise<RelayHostConnectionResult> {
  const result: RelayHostConnectionResult = await connectHostViaRelay(args);
  try {
    if (result.client !== null) {
      await result.client.request('status.get', undefined, RELAY_STATUS_TIMEOUT_MS);
    }
    return result;
  } finally {
    if (result.client !== null) {
      result.client.close();
      result.client = null;
    }
  }
}

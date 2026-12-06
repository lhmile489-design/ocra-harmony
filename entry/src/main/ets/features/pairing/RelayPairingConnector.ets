/**
 * Relay 配对候选连接器（M4-02B）。
 * 使用 RelayRpcClient 完成外层 relay-auth / relay-hello 与内层 E2EE v2，再执行 status.get。
 * socket/crypto 注入；生产装配使用 WebSocketRelaySocket + V2HandshakeCrypto。
 */
import { RpcResponse } from '../../core/transport/rpc-envelope';
import {
  PairingRelay,
  RelayCloseKind,
  RelayPairingCredential
} from '../../core/relay/relay-contract';
import {
  RelayCredentialMismatchError,
  RelayMovedError,
  RelayRpcClient,
  RelayRpcClientOptions
} from '../../core/relay/relay-rpc-client';
import { RelayHandshakeCryptoFactory, RelayOuterError } from '../../core/relay/relay-link';
import {
  RelayDirectorMoveNotNewerError,
  resolveInviteThroughDirector
} from '../../core/relay/relay-director';
import { RelaySocketFactory } from '../../core/relay/relay-socket';
import { PairingOffer } from './PairingOffer';
import {
  PairingConnector,
  PairingErrorCode,
  PairingFailure,
  PairingSession,
  PairingStatusInfo
} from './PairingService';
import { parseStatus } from './DirectPairingConnector';

const STATUS_TIMEOUT_MS: number = 5_000;
const EXCHANGE_TIMEOUT_MS: number = 5_000;

class ExchangeTicketParams {
  deviceToken: string = '';
}

/** PairingSession 的 Relay 实现；request 供 provision/getEndpoints 使用。 */
export class RelayPairingSession implements PairingSession {
  private client: RelayRpcClient;
  private statusInfo: PairingStatusInfo;

  constructor(client: RelayRpcClient, statusInfo: PairingStatusInfo) {
    this.client = client;
    this.statusInfo = statusInfo;
  }

  status(): PairingStatusInfo {
    return this.statusInfo;
  }

  request(method: string, params?: Object, timeoutMs?: number): Promise<RpcResponse> {
    return this.client.request(method, params, timeoutMs);
  }

  async exchangeTicket(deviceToken: string): Promise<boolean> {
    const params = new ExchangeTicketParams();
    params.deviceToken = deviceToken;
    const response: RpcResponse =
      await this.client.request('pairing.exchangeTicket', params, EXCHANGE_TIMEOUT_MS);
    if (!response.ok || response.result === undefined) {
      return false;
    }
    const result = response.result as Record<string, Object>;
    const deviceId: Object = result['deviceId'];
    return typeof deviceId === 'string' && (deviceId as string).length > 0;
  }

  close(): void {
    this.client.close();
  }
}

export class RelayPairingConnector implements PairingConnector {
  private relay: PairingRelay;
  private credential: RelayPairingCredential;
  private socketFactory: RelaySocketFactory;
  private cryptoFactory: RelayHandshakeCryptoFactory;
  private onRelayMoved: ((relay: PairingRelay) => Promise<void>) | null;

  constructor(
    relay: PairingRelay,
    credential: RelayPairingCredential,
    socketFactory: RelaySocketFactory,
    cryptoFactory: RelayHandshakeCryptoFactory,
    onRelayMoved: ((relay: PairingRelay) => Promise<void>) | null = null
  ) {
    this.relay = relay;
    this.credential = credential;
    this.socketFactory = socketFactory;
    this.cryptoFactory = cryptoFactory;
    this.onRelayMoved = onRelayMoved;
  }

  async connect(offer: PairingOffer, timeoutMs: number): Promise<PairingSession> {
    try {
      return await this.dial(offer, timeoutMs);
    } catch (error) {
      if (!isDirectorRecoverable(error as Object)) {
        throw this.toPairingFailure(error as Object);
      }
      let moved: PairingRelay;
      try {
        moved = await resolveInviteThroughDirector(this.relay, this.socketFactory, 5_000);
      } catch (resolveError) {
        if (resolveError instanceof RelayDirectorMoveNotNewerError) {
          // director 确认当前分配仍有效；退避后对当前 cell 再拨一次。
          await new Promise<void>((resolve: () => void): void => {
            setTimeout(resolve, 250);
          });
          try {
            return await this.dial(offer, timeoutMs);
          } catch (retryError) {
            throw this.toPairingFailure(retryError as Object);
          }
        }
        throw this.toPairingFailure(error as Object);
      }
      if (this.onRelayMoved !== null) {
        try {
          await this.onRelayMoved(moved);
        } catch (persistError) {
          throw this.toPairingFailure(error as Object);
        }
      }
      this.relay = moved;
      try {
        return await this.dial(offer, timeoutMs);
      } catch (retryError) {
        throw this.toPairingFailure(retryError as Object);
      }
    }
  }

  private async dial(offer: PairingOffer, timeoutMs: number): Promise<PairingSession> {
    const options = new RelayRpcClientOptions();
    options.cellUrl = this.relay.cellUrl;
    options.relayHostId = this.relay.relayHostId;
    options.credential = this.credential.token;
    options.expectedCredentialKind = this.credential.kind;
    options.deviceToken = offer.deviceToken;
    options.desktopPublicKeyB64 = offer.publicKeyB64;
    options.expectedCredentialVersion = this.credential.version;
    options.connectTimeoutMs = Math.min(8_000, timeoutMs);
    options.requestTimeoutMs = STATUS_TIMEOUT_MS;
    const client = new RelayRpcClient(options, this.socketFactory, this.cryptoFactory);
    try {
      await client.connect();
      const response: RpcResponse = await client.request('status.get', undefined, STATUS_TIMEOUT_MS);
      const info: PairingStatusInfo = parseStatus(response);
      return new RelayPairingSession(client, info);
    } catch (error) {
      client.close();
      throw error as Error;
    }
  }

  private toPairingFailure(error: Object): Error {
    if (error instanceof PairingFailure) {
      return error as Error;
    }
    if (error instanceof RelayOuterError) {
      if ((error as RelayOuterError).authRejected) {
        return new PairingFailure(
          PairingErrorCode.UNAUTHORIZED, 'Pairing device token was not accepted') as Error;
      }
      if (error.kind === RelayCloseKind.CREDENTIAL_REFUSED) {
        return new PairingFailure(
          PairingErrorCode.UNAUTHORIZED, 'Relay rejected the pairing credential') as Error;
      }
      if (error.kind === RelayCloseKind.SIGNED_OUT) {
        return new PairingFailure(
          PairingErrorCode.CONNECT_FAILED, 'Desktop is signed out of Orca cloud') as Error;
      }
      if (error.kind === RelayCloseKind.HOST_OFFLINE) {
        return new PairingFailure(
          PairingErrorCode.CONNECT_FAILED, 'Desktop is offline on Orca Relay') as Error;
      }
      return new PairingFailure(
        PairingErrorCode.CONNECT_FAILED,
        `Relay connection failed (${(error as RelayOuterError).code})`) as Error;
    }
    if (error instanceof RelayCredentialMismatchError) {
      return new PairingFailure(
        PairingErrorCode.UNAUTHORIZED, 'Relay rejected the credential version') as Error;
    }
    if (error instanceof RelayMovedError) {
      return new PairingFailure(
        PairingErrorCode.CONNECT_FAILED, 'Relay moved the host to another cell') as Error;
    }
    const message: string = error instanceof Error ? (error as Error).message : String(error);
    if (message.toLowerCase().indexOf('timeout') >= 0) {
      return new PairingFailure(
        PairingErrorCode.TIMEOUT, 'Relay connection timed out') as Error;
    }
    return new PairingFailure(
      PairingErrorCode.CONNECT_FAILED, 'Could not connect through Orca Relay') as Error;
  }
}

function isDirectorRecoverable(error: Object): boolean {
  if (error instanceof RelayMovedError) {
    return true;
  }
  if (error instanceof RelayOuterError) {
    const outer = error as RelayOuterError;
    if (outer.authRejected) {
      return false;
    }
    return outer.kind === RelayCloseKind.WRONG_CELL ||
      outer.kind === RelayCloseKind.DRAINING ||
      (outer.kind === RelayCloseKind.TRANSPORT && outer.code === 1006);
  }
  if (error instanceof Error) {
    // cell 拨号/握手超时也交给 director 解析一次；鉴权拒绝不在此列。
    return (error as Error).message.toLowerCase().indexOf('timeout') >= 0;
  }
  return false;
}

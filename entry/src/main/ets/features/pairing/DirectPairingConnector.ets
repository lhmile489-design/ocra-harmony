/**
 * 真实直连配对连接器（M1-03）。
 * 复用 M0-06 DirectRpcClient：v2 优先、4001 且未锁定时回退 legacy；
 * status.get 读取主机状态；pairing.exchangeTicket 换本机令牌。
 */
import {
  AuthRejectedError,
  DirectRpcClient,
  DirectRpcClientOptions
} from '../../core/transport/direct-rpc-client';
import { LatchGate } from '../../core/transport/handshake-policy';
import { RpcResponse } from '../../core/transport/rpc-envelope';
import { PairingOffer } from './PairingOffer';
import {
  PairingConnector,
  PairingErrorCode,
  PairingFailure,
  PairingSession,
  PairingStatusInfo
} from './PairingService';

const STATUS_TIMEOUT_MS: number = 5_000;
const EXCHANGE_TIMEOUT_MS: number = 5_000;

class ExchangeTicketParams {
  deviceToken: string = '';
}

function asRecord(value: Object): Record<string, Object> | null {
  if (value === null || typeof value !== 'object' || Array.isArray(value)) {
    return null;
  }
  return value as Record<string, Object>;
}

function readString(record: Record<string, Object>, key: string): string | undefined {
  const value: Object = record[key];
  if (typeof value !== 'string' || (value as string).length === 0) {
    return undefined;
  }
  return value as string;
}

function isUnauthorized(code: string): boolean {
  const lower: string = code.toLowerCase();
  return lower.indexOf('auth') >= 0 || lower.indexOf('unauthorized') >= 0 ||
    lower === '401' || lower === '403' || lower.indexOf('forbidden') >= 0;
}

export function parseStatus(response: RpcResponse): PairingStatusInfo {
  if (!response.ok) {
    const code: string = response.error === undefined ? '' : response.error.code;
    if (isUnauthorized(code)) {
      throw new PairingFailure(PairingErrorCode.UNAUTHORIZED, 'Pairing code was not accepted');
    }
    throw new PairingFailure(PairingErrorCode.CONNECT_FAILED,
      `status.get failed: ${code.length > 0 ? code : 'unknown'}`);
  }
  const info = new PairingStatusInfo();
  const result: Record<string, Object> | null =
    response.result === undefined ? null : asRecord(response.result as Object);
  if (result === null) {
    return info;
  }
  const capabilitiesValue: Object = result['capabilities'];
  if (Array.isArray(capabilitiesValue)) {
    const items: Object[] = capabilitiesValue as Object[];
    let valid: boolean = true;
    for (let i = 0; i < items.length; i++) {
      if (typeof items[i] !== 'string') {
        valid = false;
        break;
      }
    }
    if (valid) {
      for (let i = 0; i < items.length; i++) {
        info.capabilities.push(items[i] as string);
      }
    }
  }
  const machineName: string | undefined = readString(result, 'machineName');
  if (machineName !== undefined) {
    info.machineName = machineName;
  }
  const platform: string | undefined = readString(result, 'hostPlatform');
  if (platform !== undefined) {
    info.hostPlatform = platform;
  }
  const machine: Record<string, Object> | null =
    result['hostMachine'] === undefined ? null : asRecord(result['hostMachine'] as Object);
  if (machine !== null) {
    const kind: string | undefined = readString(machine, 'kind');
    if (kind !== undefined) {
      info.machineKind = kind;
      const model: Object = machine['model'];
      if (typeof model === 'string' && (model as string).trim().length > 0) {
        info.machineModel = (model as string).trim();
      }
    }
  }
  const descriptor: Record<string, Object> | null =
    result['hostDescriptor'] === undefined ? null : asRecord(result['hostDescriptor'] as Object);
  if (descriptor !== null) {
    const installationId: string | undefined = readString(descriptor, 'installationId');
    if (installationId !== undefined) {
      info.installationId = installationId;
    }
  }
  return info;
}

class DirectPairingSession implements PairingSession {
  private client: DirectRpcClient;
  private statusInfo: PairingStatusInfo;

  constructor(client: DirectRpcClient, statusInfo: PairingStatusInfo) {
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
    const result: Record<string, Object> | null = asRecord(response.result as Object);
    if (result === null) {
      return false;
    }
    const deviceId: string | undefined = readString(result, 'deviceId');
    return deviceId !== undefined;
  }

  close(): void {
    this.client.close();
  }
}

export class DirectPairingConnector implements PairingConnector {
  private latch: LatchGate;

  constructor(latch: LatchGate) {
    this.latch = latch;
  }

  async connect(offer: PairingOffer, timeoutMs: number): Promise<PairingSession> {
    const options = new DirectRpcClientOptions();
    options.endpoint = offer.endpoint;
    options.deviceToken = offer.deviceToken;
    options.serverPublicKeyB64 = offer.publicKeyB64;
    options.connectTimeoutMs = Math.min(12_000, timeoutMs);
    options.handshakeTimeoutMs = Math.min(10_000, timeoutMs);
    options.requestTimeoutMs = STATUS_TIMEOUT_MS;
    const client = new DirectRpcClient(options, this.latch);
    try {
      await client.connect();
      const response: RpcResponse = await client.request('status.get', undefined, STATUS_TIMEOUT_MS);
      const info: PairingStatusInfo = parseStatus(response);
      return new DirectPairingSession(client, info);
    } catch (error) {
      client.close();
      if (error instanceof PairingFailure) {
        throw error;
      }
      if (error instanceof AuthRejectedError) {
        throw new PairingFailure(PairingErrorCode.UNAUTHORIZED, 'Pairing code was not accepted');
      }
      const message: string = error instanceof Error ? error.message : String(error);
      if (message.toLowerCase().indexOf('timeout') >= 0 ||
        message.toLowerCase().indexOf('timed out') >= 0) {
        throw new PairingFailure(PairingErrorCode.TIMEOUT, 'Pairing connection timed out');
      }
      throw new PairingFailure(PairingErrorCode.CONNECT_FAILED, 'Could not connect to the computer');
    }
  }
}

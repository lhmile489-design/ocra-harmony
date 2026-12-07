/**
 * 物理 RPC 客户端契约（M4-03A）：DirectRpcClient / RelayRpcClient / LogicalRpcClient 共用。
 * 只包含页面与工作区实际使用的请求/订阅/关闭能力。
 */
import { RpcResponse } from './rpc-envelope';

export interface RpcClientContract {
  request(method: string, params?: Object, timeoutMs?: number): Promise<RpcResponse>;
  subscribe(
    method: string,
    params: Object | undefined,
    onEvent: (response: RpcResponse) => void,
    onError: (error: Error) => void,
    timeoutMs?: number
  ): string;
  unsubscribe(id: string): void;
  /** 注册/注销入站明文二进制帧回调（终端/附件/浏览器画面等共用）。 */
  onBinaryFrame(callback: ((bytes: Uint8Array) => void) | null): void;
  close(): void;
  isConnected(): boolean;
}

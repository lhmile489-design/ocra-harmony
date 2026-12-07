/**
 * M7 客户端能力通告（M7-02）。
 * 优先走鉴权后的 paired-desktop RPC `runtime.clientCapabilities.update`；
 * 旧宿主 method_not_found 时静默降级，不阻断连接。v2 令牌保持严格四键。
 */
import { RpcClientContract } from './rpc-client-contract';
import { RpcResponse } from './rpc-envelope';

export const M7_CLIENT_CAPABILITIES: string[] = [
  'rpc.staged-reply.v1',
  'terminal.quick-commands.long-prompts.v1',
  'terminal.quick-commands.large-lists.v1'
];

export const CLIENT_CAPABILITY_UPDATE_METHOD: string = 'runtime.clientCapabilities.update';
export const CLIENT_CAPABILITY_UPDATE_TIMEOUT_MS: number = 5_000;

/** 尽力上报；失败（含旧宿主 method_not_found）不阻断连接或迁移。 */
export async function announceClientCapabilities(client: RpcClientContract): Promise<void> {
  const params: Record<string, Object> = {};
  params['clientCapabilities'] = M7_CLIENT_CAPABILITIES;
  try {
    await client.request(CLIENT_CAPABILITY_UPDATE_METHOD, params, CLIENT_CAPABILITY_UPDATE_TIMEOUT_MS);
  } catch (error) {
    // 旧宿主或连接竞态：静默降级。
  }
}

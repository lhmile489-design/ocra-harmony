/**
 * 设备令牌存储抽象（高敏感凭据）。
 * 真实实现：AssetDeviceTokenStore（Asset Store Kit）；本地测试用内存替身。
 * 对齐 Android: mobile/src/host-credentials/host-device-token-store.ts @ 2026-12-01
 * 键规则沿用 SecureStore 的 `orca.host-token.<hostId>`；HarmonyOS Asset 别名使用同形点号分隔。
 */
export const DEVICE_TOKEN_ALIAS_PREFIX: string = 'orca.device-token.';

export function deviceTokenAlias(hostId: string): string {
  return `${DEVICE_TOKEN_ALIAS_PREFIX}${hostId}`;
}

export interface DeviceTokenStore {
  readToken(hostId: string): Promise<string | null>;
  writeToken(hostId: string, token: string): Promise<void>;
  deleteToken(hostId: string): Promise<void>;
}

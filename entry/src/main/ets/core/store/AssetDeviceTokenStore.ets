/**
 * DeviceTokenStore 的 Asset Store Kit 实现（高敏感凭据）。
 * SDK：@ohos.security.asset（@since 11）。query 查无结果抛 24000002（不是空数组）。
 * 安全约束：令牌只写入 Asset，不写 Preferences/日志/错误消息；卸载即失效（IS_PERSISTENT=false）。
 * ACCESSIBILITY 档位未定（数据库设计 §3、§6）：由调用方显式传入，M0-05 设备实测后用户裁决。
 */
import { asset } from '@kit.AssetStoreKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { bytesToUtf8, utf8ToBytes } from '../crypto/bytes';
import { DeviceTokenStore, deviceTokenAlias } from './DeviceTokenStore';

const ASSET_NOT_FOUND: number = 24000002;

export class AssetDeviceTokenStore implements DeviceTokenStore {
  private accessibility: asset.Accessibility;

  constructor(accessibility: asset.Accessibility) {
    this.accessibility = accessibility;
  }

  async readToken(hostId: string): Promise<string | null> {
    if (!canIUse('SystemCapability.Security.Asset')) {
      throw new Error('Asset Store Kit is unavailable');
    }
    const query: asset.AssetMap = new Map<asset.Tag, asset.Value>();
    query.set(asset.Tag.ALIAS, utf8ToBytes(deviceTokenAlias(hostId)));
    query.set(asset.Tag.RETURN_TYPE, asset.ReturnType.ALL);
    try {
      const results: asset.AssetMap[] = await asset.query(query);
      if (results.length === 0) {
        return null;
      }
      const secret: asset.Value | undefined = results[0].get(asset.Tag.SECRET);
      if (secret === undefined || !(secret instanceof Uint8Array)) {
        return null;
      }
      return bytesToUtf8(secret as Uint8Array);
    } catch (error) {
      const err: BusinessError = error as BusinessError;
      if (err.code === ASSET_NOT_FOUND) {
        return null;
      }
      throw new Error(`asset query failed: ${err.code}`);
    }
  }

  async writeToken(hostId: string, token: string): Promise<void> {
    if (!canIUse('SystemCapability.Security.Asset')) {
      throw new Error('Asset Store Kit is unavailable');
    }
    const secret: Uint8Array = utf8ToBytes(token);
    if (secret.length === 0) {
      throw new Error('device token must not be empty');
    }
    // 重新配对覆盖同一别名：先移除旧值（不存在则忽略），再写入。
    await this.deleteToken(hostId);
    const attributes: asset.AssetMap = new Map<asset.Tag, asset.Value>();
    attributes.set(asset.Tag.SECRET, secret);
    attributes.set(asset.Tag.ALIAS, utf8ToBytes(deviceTokenAlias(hostId)));
    attributes.set(asset.Tag.ACCESSIBILITY, this.accessibility);
    // 不设置 IS_PERSISTENT：默认即 false（卸载失效）；显式携带该标签会要求
    // ohos.permission.STORE_PERSISTENT_DATA（本应用不申请持久化凭据）。
    try {
      await asset.add(attributes);
    } catch (error) {
      const err: BusinessError = error as BusinessError;
      throw new Error(`asset add failed: ${err.code}`);
    }
  }

  async deleteToken(hostId: string): Promise<void> {
    if (!canIUse('SystemCapability.Security.Asset')) {
      throw new Error('Asset Store Kit is unavailable');
    }
    const query: asset.AssetMap = new Map<asset.Tag, asset.Value>();
    query.set(asset.Tag.ALIAS, utf8ToBytes(deviceTokenAlias(hostId)));
    try {
      await asset.remove(query);
    } catch (error) {
      const err: BusinessError = error as BusinessError;
      if (err.code === ASSET_NOT_FOUND) {
        return;
      }
      throw new Error(`asset remove failed: ${err.code}`);
    }
  }
}

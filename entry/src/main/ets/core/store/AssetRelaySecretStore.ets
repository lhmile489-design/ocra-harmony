/**
 * RelaySecretStore 的 Asset Store Kit 实现（M4-02A）。
 * 与 AssetDeviceTokenStore 相同的安全约束：DEVICE_UNLOCKED、无 IS_PERSISTENT、失败不静默截断。
 */
import { asset } from '@kit.AssetStoreKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { bytesToUtf8 } from '../crypto/bytes';
import { utf8Encode } from '../crypto/pure-bytes';
import { RELAY_SECRET_MAX_BYTES, RelaySecretStore } from './RelaySecretStore';

const ASSET_NOT_FOUND: number = 24000002;

export class AssetRelaySecretStore implements RelaySecretStore {
  private accessibility: asset.Accessibility;

  constructor(accessibility: asset.Accessibility) {
    this.accessibility = accessibility;
  }

  async readSecret(alias: string): Promise<string | null> {
    if (!canIUse('SystemCapability.Security.Asset')) {
      throw new Error('Asset Store Kit is unavailable');
    }
    const query: asset.AssetMap = new Map<asset.Tag, asset.Value>();
    query.set(asset.Tag.ALIAS, utf8Encode(alias));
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
      throw new Error(`relay asset query failed: ${err.code}`);
    }
  }

  async writeSecret(alias: string, value: string): Promise<void> {
    if (!canIUse('SystemCapability.Security.Asset')) {
      throw new Error('Asset Store Kit is unavailable');
    }
    const secret: Uint8Array = utf8Encode(value);
    if (secret.length === 0) {
      throw new Error('relay secret must not be empty');
    }
    if (secret.length > RELAY_SECRET_MAX_BYTES) {
      throw new Error(`relay secret exceeds ${RELAY_SECRET_MAX_BYTES} bytes`);
    }
    await this.deleteSecret(alias);
    const attributes: asset.AssetMap = new Map<asset.Tag, asset.Value>();
    attributes.set(asset.Tag.SECRET, secret);
    attributes.set(asset.Tag.ALIAS, utf8Encode(alias));
    attributes.set(asset.Tag.ACCESSIBILITY, this.accessibility);
    try {
      await asset.add(attributes);
    } catch (error) {
      const err: BusinessError = error as BusinessError;
      throw new Error(`relay asset add failed: ${err.code}`);
    }
  }

  async deleteSecret(alias: string): Promise<void> {
    if (!canIUse('SystemCapability.Security.Asset')) {
      throw new Error('Asset Store Kit is unavailable');
    }
    const query: asset.AssetMap = new Map<asset.Tag, asset.Value>();
    query.set(asset.Tag.ALIAS, utf8Encode(alias));
    try {
      await asset.remove(query);
    } catch (error) {
      const err: BusinessError = error as BusinessError;
      if (err.code === ASSET_NOT_FOUND) {
        return;
      }
      throw new Error(`relay asset remove failed: ${err.code}`);
    }
  }
}

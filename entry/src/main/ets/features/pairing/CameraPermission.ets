/**
 * 扫码相机权限（M1-04）。
 * CAMERA 为 user_grant；首次进入扫码页请求，拒绝后展示 B1-04 空态。
 */
import {
  abilityAccessCtrl,
  bundleManager,
  common,
  Permissions
} from '@kit.AbilityKit';

const CAMERA_PERMISSION: Permissions = 'ohos.permission.CAMERA';

export async function hasCameraPermission(context: common.UIAbilityContext): Promise<boolean> {
  try {
    const atManager = abilityAccessCtrl.createAtManager();
    const bundleInfo = await bundleManager.getBundleInfoForSelf(
      bundleManager.BundleFlag.GET_BUNDLE_INFO_WITH_APPLICATION);
    const status = atManager.checkAccessTokenSync(
      bundleInfo.appInfo.accessTokenId, CAMERA_PERMISSION);
    return status === abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED;
  } catch (error) {
    return false;
  }
}

export async function requestCameraOnSetting(context: common.UIAbilityContext): Promise<boolean> {
  try {
    const atManager = abilityAccessCtrl.createAtManager();
    const permissions: Array<Permissions> = [CAMERA_PERMISSION];
    const statuses = await atManager.requestPermissionOnSetting(context, permissions);
    return statuses.length > 0 &&
      statuses[0] === abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED;
  } catch (error) {
    return false;
  }
}

export async function requestCameraPermission(context: common.UIAbilityContext): Promise<boolean> {
  try {
    const atManager = abilityAccessCtrl.createAtManager();
    const permissions: Array<Permissions> = [CAMERA_PERMISSION];
    const result = await atManager.requestPermissionsFromUser(context, permissions);
    return result.authResults.length > 0 &&
      result.authResults[0] === abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED;
  } catch (error) {
    return false;
  }
}

/**
 * 沉浸光感能力探测（DESIGN.md 第 4 节）：API ≥ 26 且系统材质能力非空才启用。
 * 页面不自行判断设备能力；不支持时由调用方使用实色 + 细线降级。
 */
import { deviceInfo } from '@kit.BasicServicesKit';
import { hdsMaterial } from '@kit.UIDesignKit';

export class MaterialUtil {
  private static cached: boolean | null = null;

  static supported(): boolean {
    if (MaterialUtil.cached !== null) {
      return MaterialUtil.cached;
    }
    try {
      MaterialUtil.cached = deviceInfo.apiAvailable('26.0.0') &&
        hdsMaterial.getSystemMaterialTypes().length > 0;
    } catch (error) {
      MaterialUtil.cached = false;
    }
    return MaterialUtil.cached;
  }
}

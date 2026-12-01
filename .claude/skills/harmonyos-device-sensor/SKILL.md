---
name: harmonyos-device-sensor
description: >-
  HarmonyOS 设备传感器能力技能。覆盖方向传感器（指南针/偏航角）、气压传感器（海拔计算）、
  磁场传感器、MultimodalAwarenessKit 握姿感知（左/右手握持自适应）等场景。
  触发：传感器 / sensor / 指南针 / 方向感知 / 握姿 / 气压 / 海拔 / SensorId / HoldingHandStatus / MultimodalAwarenessKit
  场景：实现指南针（方向角+位置信息）、根据握姿调整浮动按钮位置、获取设备气压和海拔高度。
---

# harmonyos-device-sensor

> HarmonyOS 设备传感器专项技能。所有代码来自真实示例项目，标注来源。

## 何时加载（When to load）

- 当任务涉及设备传感器（方向/气压/磁场/重力等）时加载。
- 当需要根据设备握姿（左手/右手）动态调整 UI 布局时加载。
- 当需要获取设备朝向（指南针）时加载。

## 何时不加载 / 边界（Boundaries）

- 若任务是 GPS 定位（路径规划、地图导航）→ 主要用 `@kit.LocationKit`，传感器为辅。
- 若任务是设备运动步数统计 → 用 `sensor.SensorId.PEDOMETER`，不在本技能主要覆盖范围。

---

## 核心用法

### 1. 传感器订阅通用模式

```typescript
// 来源：指南针/entry/src/main/ets/controller/CompassController.ets

import { sensor } from '@kit.SensorServiceKit';

// 订阅
sensor.on(sensor.SensorId.ORIENTATION, (data) => {
  const compassAngle = Math.round(data.alpha);  // Z 轴偏航角，0-360度，0=磁北
  const pitchAngle = data.beta;                 // X 轴俯仰角
  const rollAngle = data.gamma;                 // Y 轴横滚角
}, { interval: 100_000_000 });  // 单位：纳秒（100_000_000 ns = 100 ms）

// 销毁时必须取消订阅
sensor.off(sensor.SensorId.ORIENTATION);
```

### 2. 指南针（方向传感器 + 位置信息）

```typescript
// 来源：指南针/entry/src/main/ets/controller/CompassController.ets

// 方向传感器（偏航角）
public getAngle() {
  sensor.on(sensor.SensorId.ORIENTATION, (data: sensor.OrientationResponse) => {
    this.angle = Math.round(data.alpha);
    this.notifyAngleChanges();
  }, { interval: Constants.SENSOR_INTERVAL });
}

// 气压传感器（获取大气压）
public getPressure() {
  sensor.on(sensor.SensorId.BAROMETER, (data: sensor.BarometerResponse) => {
    this.pressure = data.pressure;  // 单位：hPa
    this.getAltitude();
  }, { interval: 100_000_000 });
}

// 气压 → 海拔换算
public getAltitude() {
  const seaPressure = 1013.2;  // 标准海平面气压
  sensor.getDeviceAltitude(seaPressure, this.pressure, (err, altitude) => {
    if (err) return;
    this.altitude = altitude;  // 单位：米
  });
}

// 磁场传感器（磁场强度）
public getMagnetic() {
  sensor.on(sensor.SensorId.MAGNETIC_FIELD, (data: sensor.MagneticFieldResponse) => {
    this.magnetic = Math.sqrt(data.x ** 2 + data.y ** 2 + data.z ** 2);  // μT
  }, { interval: 100_000_000 });
}

// 方向角 → 中文方向文字
public scalAngle(angle: number): ResourceStr {
  const a = parseInt(angle.toString());
  if (a >= 0 && a < 23)   return $r('app.string.N', a);   // 北
  if (a >= 23 && a < 68)  return $r('app.string.EN', a);  // 东北
  if (a >= 68 && a < 113) return $r('app.string.E', a);   // 东
  if (a >= 113 && a < 158) return $r('app.string.ES', a); // 东南
  if (a >= 158 && a < 203) return $r('app.string.S', a);  // 南
  if (a >= 203 && a < 248) return $r('app.string.WS', a); // 西南
  if (a >= 248 && a < 293) return $r('app.string.W', a);  // 西
  if (a >= 293 && a < 338) return $r('app.string.WN', a); // 西北
  return $r('app.string.N', a);                           // 北（338-360）
}

// 组件销毁时取消所有订阅
public destroy() {
  geoLocationManager.off('locationChange');
  sensor.off(sensor.SensorId.ORIENTATION);
  sensor.off(sensor.SensorId.MAGNETIC_FIELD);
  sensor.off(sensor.SensorId.BAROMETER);
}
```

### 3. 地理位置（配合指南针显示坐标）

```typescript
// 来源：指南针/entry/src/main/ets/controller/CompassController.ets
import { geoLocationManager } from '@kit.LocationKit';

public async getLocation() {
  const requestInfo: geoLocationManager.LocationRequest = {
    priority: geoLocationManager.LocationRequestPriority.ACCURACY,
    scenario: geoLocationManager.LocationRequestScenario.UNSET,
    timeInterval: 0,
    distanceInterval: 100,  // 100 米更新一次
    maxAccuracy: 100
  };
  geoLocationManager.on('locationChange', requestInfo, (location) => {
    this.latitude = location.latitude;
    this.longitude = location.longitude;
    if (location.altitude !== 0) this.altitude = location.altitude;
  });
}
```

### 4. 握姿感知（MultimodalAwarenessKit）

```typescript
// 来源：智感握姿/entry/src/main/ets/pages/MainPage.ets
import { motion } from '@kit.MultimodalAwarenessKit';

// 必须先检查系统能力
if (canIUse('SystemCapability.MultimodalAwareness.Motion')) {
  motion.on('holdingHandChanged', (status: motion.HoldingHandStatus) => {
    // 根据握姿调整浮动按钮位置（带弹性动画）
    this.getUIContext().animateTo({ curve: curves.interpolatingSpring(0, 1, 288, 30) }, () => {
      if (status === motion.HoldingHandStatus.LEFT_HAND_HELD) {
        this.floatingAlignRules = {
          left: { anchor: '__container__', align: HorizontalAlign.Start },
          bottom: { anchor: '__container__', align: VerticalAlign.Bottom }
        };
      } else if (status === motion.HoldingHandStatus.RIGHT_HAND_HELD) {
        this.floatingAlignRules = {
          right: { anchor: '__container__', align: HorizontalAlign.End },
          bottom: { anchor: '__container__', align: VerticalAlign.Bottom }
        };
      }
    });
  });
}

// 销毁时取消（需传相同 callback 引用）
// aboutToDisappear
if (canIUse('SystemCapability.MultimodalAwareness.Motion')) {
  motion.off('holdingHandChanged', this.handleHoldingHandChange);
}
```

**`HdsTabs` 系统级握姿自适应**（自动，无需额外代码）：

```typescript
// 来源：智感握姿/entry/src/main/ets/pages/MainPage.ets
HdsTabs({ controller: this.controller }) { ... }
  .barFloatingStyle({
    adaptToHandedness: true,  // TabBar 自动跟随握姿靠近拇指区域
    barBottomMargin: bottomMargin,
  })
```

---

## 常见陷阱

| 陷阱 | 说明 | 来源 |
|------|------|------|
| 必须调用 `sensor.off()` | 忘记注销传感器会持续耗电，后台仍触发回调 | `CompassController.ets` |
| `interval` 单位是纳秒 | `100_000_000 ns = 100 ms`，写成 `100` 会极频繁触发 | `CompassController.ets` |
| `alpha` 是磁北偏角 | 不是地理北，需加磁偏角校正才是真实方向 | `CompassController.ets` |
| `canIUse` 必须检查 | 握姿感知 API 在不支持设备上直接调用会崩溃 | `MainPage.ets` |
| `motion.off` 需传相同引用 | 不能传匿名函数给 `off`，必须传与 `on` 相同的 callback 引用 | `MainPage.ets` |
| 位置权限 | `geoLocationManager` 需声明 `ohos.permission.APPROXIMATELY_LOCATION` 权限 | `CompassController.ets` |

---

## 来源（Sources）

- `指南针/entry/src/main/ets/controller/CompassController.ets`
- `指南针/entry/src/main/ets/component/CompassView.ets`
- `智感握姿/entry/src/main/ets/pages/MainPage.ets`

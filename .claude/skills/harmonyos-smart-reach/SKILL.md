---
name: harmonyos-smart-reach
description: >-
  HarmonyOS（ArkTS/ArkUI）智感握姿（Smart Reach）完整方案，基于官方 SmartReach Demo 蒸馏。覆盖
  motion.holdingHandChanged 握姿监听（含 motion.off 必须传同一 callback 引用的正确注销模式）、
  HdsTabs.barFloatingStyle adaptToHandedness 自动跟手、FAB 首次/后续两套 interpolatingSpring 弹簧参数、
  AppStorageV2 + @ObservedV2 + @Trace 全局状态新范式、WindowUtil / BreakpointType 断点响应式工具，
  以及 RelativeContainer + alignRules 单浮层迁移模板。
  触发：智感握姿、Smart Reach、单手模式、左右手识别、握姿跟手、holdingHandChanged、HoldingHandStatus、
  adaptToHandedness、FAB 单手适配、侧栏左右切换、平板握姿、拇指可达区、MultimodalAwarenessKit、
  AppStorageV2、@ObservedV2、@Trace、@ComponentV2、BreakpointType、WindowUtil。
---

# harmonyos-smart-reach

> 蒸馏自华为官方 SmartReach Demo（HarmonyOS 6.1.0 Release / API 18+）。
> 本文档同时吸收了早期 `harmonyos-smart-reach-handedness` 的通用最小接入与 `RelativeContainer + alignRules` 官方模板，作为智感握姿的唯一权威技能。

---

## 何时加载 / 何时不加载

**加载场景：**
- 实现 HdsTabs 悬浮跟手（barFloatingStyle）功能
- 实现 FAB / 悬浮按钮跟随握姿左右迁移
- 使用 AppStorageV2 + @ObservedV2 + @Trace 管理全局窗口信息
- 需要 BreakpointType / WidthBreakpoint 断点响应式适配
- 遇到 motion.off 不生效或事件重复触发的问题
- 需要将旧 AppStorage + @Observed 升级到新范式

**不加载场景：**
- 纯后端或纯 UI 样式问题（无握姿相关逻辑）
- 已有 V2 skill 内容的会话中无需重复加载

---

## 功能概述

通过 `motion.holdingHandChanged` 监听用户握持手势（左手/右手），驱动底部悬浮 Tab 和 FAB 自动迁移到拇指可达的同侧，并配合 `interpolatingSpring` 弹簧动效平滑过渡；同时使用 `AppStorageV2 + @ObservedV2 + @Trace` 全局共享窗口断点信息（宽度/高度断点、安全区高度等）。

---

## 新旧范式差异对照

| 对比点 | 旧范式 | 新范式（本文档推荐） |
|---|---|---|
| 全局状态 | `AppStorage.setOrCreate` + `@StorageProp` | `AppStorageV2.connect` + `@ObservedV2` + `@Trace` |
| 组件装饰器 | `@Component` + `@State/@Observed` | `@ComponentV2` + `@Local/@Param` |
| motion.off 是否传引用 | 已正确保存引用（listener 字段）| Demo 明确用 class 成员字段 `handleHoldingHandChange` 保存，on/off 传同一引用 |
| HdsTabs barPosition | 提到手机 adaptToHandedness 后不需要手动切，但描述不清晰 | 明确：开启 `adaptToHandedness:true` 后，`barPosition` 仍需设为 `BarPosition.End`，HDS 内部自动做左右迁移，不要手动再改 barPosition |
| FAB 动效参数 | 仅举例 `interpolatingSpring(0,1,288,30)` | 精确区分：首次出现用 `(0,1,200,17)`，后续切换用 `(0,1,170,17)`，且用 `floatingHasAppeared` 标志区分 |
| BreakpointType | 未包含 | 完整 `BreakpointType<T>` + `WidthBreakpoint` 泛型工具实现 |
| WindowUtil | 未包含 | 完整 `WindowUtil.initialize` + 断点注册 + 避让区获取 |
| 权限来源 | 仅说 module.json5 | 包含完整 module.json5 权限配置片段 |

---

## 最低 SDK 要求 & 权限

- **HarmonyOS 版本**：6.1.0 Release 及以上
- **DevEco Studio 版本**：6.1.0 Release 及以上
- **HarmonyOS SDK**：6.1.0 Release SDK 及以上（对应 API 18+）
- **支持设备**：phone、tablet（部分机型可能不支持，用 `canIUse` 探测后静默回退）

`module.json5` 权限配置（必须包含 `reason` 和 `usedScene`）：

```json5
// module.json5 片段
"requestPermissions": [
  {
    "name": "ohos.permission.DETECT_GESTURE",
    "reason": "$string:gesture_reason",
    "usedScene": {
      "abilities": [
        "SmartreachAbility"
      ],
      "when": "inuse"
    }
  }
]
```

---

## 核心 Kit 与 Import

```typescript
// 握姿监听
import { motion } from '@kit.MultimodalAwarenessKit';

// UI 组件与存储
import { AppStorageV2, curves, LengthMetrics, UIContext, window } from '@kit.ArkUI';

// HDS 组件（UIDesignKit）
import {
  hdsMaterial,
  HdsNavigation,
  HdsNavigationTitleMode,
  HdsTabs,
  HdsTabsController,
  ScrollEffectType,
} from '@kit.UIDesignKit';

// 基础服务
import { BusinessError } from '@kit.BasicServicesKit';

// 数据存储（PreferenceManager 用）
import { preferences, ValueType } from '@kit.ArkData';
```

---

## 关键类型定义

```typescript
// 全局窗口信息模型（AppStorageV2 存储的核心数据对象）
@ObservedV2
export class GlobalInfoModel {
  @Trace public foldExpanded: boolean = false;
  @Trace public widthBreakpoint: WidthBreakpoint = WidthBreakpoint.WIDTH_SM;
  @Trace public heightBreakpoint: HeightBreakpoint = HeightBreakpoint.HEIGHT_SM;
  @Trace public naviIndicatorHeight: number = 0;
  @Trace public statusBarHeight: number = 0;
  @Trace public decorHeight: number = 0;
  @Trace public deviceHeight: number = 0;
  @Trace public deviceWidth: number = 0;
}

// AppStorage 键名枚举（避免硬编码字符串）
export enum StorageKey {
  UI_CONTEXT = 'SmartReach_sample_UIContext',
  GLOBAL_INFO = 'SmartReach_sample_GlobalInfoModel',
}

// BreakpointType 泛型工具（断点响应式）
export interface BreakpointTypeOptions<T> {
  xs?: T;
  sm: T;
  md: T;
  lg: T;
  xl?: T;
}
```

---

## 握姿监听标准写法（含正确 off 注销模式）

### 核心要点

**motion.off 必须传与 motion.on 完全相同的 callback 引用，不能传匿名函数或新建函数。**

Demo 的做法是把 callback 定义为组件的 class 成员字段，这样 `on` 和 `off` 传的是同一个对象引用：

```typescript
@Entry
@ComponentV2
struct MainPage {
  // 关键：callback 作为成员字段保存，确保 on/off 传同一引用
  handleHoldingHandChange: Callback<motion.HoldingHandStatus> = (status: motion.HoldingHandStatus) => {
    if (canIUse('SystemCapability.MultimodalAwareness.Motion')) {
      if (status === motion.HoldingHandStatus.LEFT_HAND_HELD) {
        this.isFloatingRight = false;
      } else if (status === motion.HoldingHandStatus.RIGHT_HAND_HELD) {
        this.isFloatingRight = true;
      }
    }
  }

  aboutToAppear(): void {
    try {
      if (canIUse('SystemCapability.MultimodalAwareness.Motion')) {
        // 传成员字段引用，不要写匿名函数
        motion.on('holdingHandChanged', this.handleHoldingHandChange);
      } else {
        // 设备不支持，静默回退
      }
    } catch (error) {
      // 捕获异常，不让崩溃传播
    }
  }

  aboutToDisappear(): void {
    try {
      if (canIUse('SystemCapability.MultimodalAwareness.Motion')) {
        // 传同一个成员字段引用，才能正确注销
        motion.off('holdingHandChanged', this.handleHoldingHandChange);
      }
    } catch (error) {
      // 捕获异常
    }
  }
}
```

### 错误写法（会导致 off 无效，事件重复触发）

```typescript
// 错误示例：每次传匿名函数，off 无法匹配
aboutToDisappear(): void {
  // 这个匿名函数与 on 时传的不是同一引用，off 不生效
  motion.off('holdingHandChanged', (status) => {
    // ...
  });
}
```

### canIUse 系统能力探测

```typescript
// 注册前和注销前都要检查，两处都不能省略
if (canIUse('SystemCapability.MultimodalAwareness.Motion')) {
  motion.on('holdingHandChanged', this.handleHoldingHandChange);
}
```

---

## HdsTabs barFloatingStyle 完整配置

### 核心结论

开启 `adaptToHandedness: true` 后，HDS 内部会自动根据握姿将 Tab 迁移到同侧，**不需要手动监听 motion 事件来切换 barPosition**。`barPosition` 保持 `BarPosition.End` 即可，HDS 会在内部处理实际位置。

```typescript
HdsTabs({ controller: this.controller }) {
  // TabContent 列表
}
.width('100%')
.height('100%')
.barOverlap(true)          // Tab 浮在内容上方
.vertical(false)           // 底部横向 Tab
.barPosition(BarPosition.End)  // 设为 End，HDS 自动根据握姿左右移动
.barFloatingStyle({
  adaptToHandedness: true,    // 开启智感握姿自动适配，不需要手动切换位置
  barBottomMargin: this.globalInfoModel.naviIndicatorHeight > 0
    ? this.globalInfoModel.naviIndicatorHeight  // 有导航条时用真实高度
    : $r('sys.float.padding_level8'),           // 无导航条时用默认间距
  // 沉浸光感配置（可选，建议加上提升视觉质量）
  systemMaterialEffect: {
    materialType: hdsMaterial.MaterialType.ADAPTIVE,
    materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE,
  },
})
.onAttach(() => {
  // 预加载 Tab 内容，避免切换时白屏
  try {
    this.controller.preloadItems([0, 1, 2, 3]);
  } catch (error) {
    // 忽略预加载失败
  }
})
```

### barFloatingStyle 字段说明

| 字段 | 类型 | 说明 |
|---|---|---|
| `adaptToHandedness` | boolean | 开启后 HDS 自动跟随握姿迁移 Tab 位置，无需手动处理 |
| `barBottomMargin` | number / Resource | Tab 距底部的间距；有导航条时传导航条高度，否则用系统默认 |
| `systemMaterialEffect` | 对象 | 沉浸光感材质，ADAPTIVE 自动适应深浅色 |

---

## FAB 弹簧动效（跟手迁移）

### 动效参数区分：首次出现 vs 后续切换

Demo 用 `floatingHasAppeared` 标志区分两种动效，避免首次出现时用错误的弹簧强度：

```typescript
@ComponentV2
struct MainPage {
  @Local isFloatingRight: boolean = true;      // 当前 FAB 是否在右侧
  @Local floatingHasAppeared: boolean = false; // FAB 是否已经显示过（用于区分首次/后续动效）

  @Builder
  floatingButton(alignRules: AlignRuleOption, edge: TransitionEdge, curve: ICurve) {
    Row() {
      SymbolGlyph($r('sys.symbol.square_and_pencil_fill'))
        .fontColor([$r('sys.color.icon_on_primary')])
        .fontSize($r('sys.float.Title_M'))
    }
    .alignRules(alignRules)  // RelativeContainer 锚点规则
    .transition(
      TransitionEffect.move(edge)
        .animation({ curve: curve })  // 入场/出场动效用传入的 curve
    )
    .onAppear(() => {
      this.floatingHasAppeared = true;  // FAB 首次出现后标记，后续切换走不同参数
    })
    .margin({
      // 根据断点设置左右边距
      left: new BreakpointType({
        sm: $r('sys.float.padding_level8'),
        md: $r('sys.float.padding_level12'),
        lg: $r('sys.float.padding_level16')
      }).getValue(this.globalInfoModel.widthBreakpoint),
      right: new BreakpointType({
        sm: $r('sys.float.padding_level8'),
        md: $r('sys.float.padding_level12'),
        lg: $r('sys.float.padding_level16')
      }).getValue(this.globalInfoModel.widthBreakpoint),
      bottom: 100,
    })
    .backgroundColor($r('sys.color.background_emphasize'))
    .borderRadius('50%')
    .clip(true)
    .alignItems(VerticalAlign.Center)
    .justifyContent(FlexAlign.Center)
    .width(56)
    .aspectRatio(1)
  }

  build() {
    HdsNavigation() {
      RelativeContainer() {
        HdsTabs({ controller: this.controller }) { /* ... */ }
          // ... HdsTabs 配置

        // FAB：根据握姿显示在对应侧
        if (this.isFloatingRight) {
          this.floatingButton(
            // 右侧锚点
            {
              right: { anchor: '__container__', align: HorizontalAlign.End },
              bottom: { anchor: '__container__', align: VerticalAlign.Bottom }
            },
            TransitionEdge.END,  // 右侧入场/出场
            // 关键：首次出现和后续切换用不同的弹簧参数
            this.floatingHasAppeared
              ? curves.interpolatingSpring(0, 1, 170, 17)   // 后续切换：刚度 170，阻尼 17
              : curves.interpolatingSpring(0, 1, 200, 17)   // 首次出现：刚度 200，阻尼 17
          )
        } else {
          this.floatingButton(
            // 左侧锚点
            {
              left: { anchor: '__container__', align: HorizontalAlign.Start },
              bottom: { anchor: '__container__', align: VerticalAlign.Bottom }
            },
            TransitionEdge.START,  // 左侧入场/出场
            curves.interpolatingSpring(0, 1, 170, 17)  // 左侧切换统一用 170
          )
        }
      }
    }
  }
}
```

### interpolatingSpring 参数说明

`curves.interpolatingSpring(velocity, mass, stiffness, damping)`

| 参数 | 含义 |
|---|---|
| `velocity` | 初速度，0 表示从静止开始 |
| `mass` | 质量，值越大动效越"重" |
| `stiffness` | 刚度，值越大弹簧越"硬"，回弹越快 |
| `damping` | 阻尼，值越大振动衰减越快 |

Demo 中的实际参数：
- 首次出现（从屏幕边缘滑入）：`(0, 1, 200, 17)` — 刚度偏高，快速入场
- 后续握姿切换（右侧）：`(0, 1, 170, 17)` — 刚度适中，切换自然
- 后续握姿切换（左侧）：固定 `(0, 1, 170, 17)`

---

## AppStorageV2 + @ObservedV2 + @Trace 全局状态模式

### 新范式（Demo 使用，推荐）

```typescript
// 第一步：定义可观察的数据模型
// 类级别加 @ObservedV2，字段级别加 @Trace
@ObservedV2
export class GlobalInfoModel {
  @Trace public foldExpanded: boolean = false;
  @Trace public widthBreakpoint: WidthBreakpoint = WidthBreakpoint.WIDTH_SM;
  @Trace public heightBreakpoint: HeightBreakpoint = HeightBreakpoint.HEIGHT_SM;
  @Trace public naviIndicatorHeight: number = 0;
  @Trace public statusBarHeight: number = 0;
  @Trace public decorHeight: number = 0;
  @Trace public deviceHeight: number = 0;
  @Trace public deviceWidth: number = 0;
}

// 第二步：在 EntryAbility 或 WindowUtil 中初始化
AppStorageV2.connect(GlobalInfoModel, StorageKey.GLOBAL_INFO, () => new GlobalInfoModel());

// 第三步：在组件中订阅（@ComponentV2 中用 @Local）
@ComponentV2
struct MainPage {
  // AppStorageV2.connect 返回对象引用，配合 @Local 实现响应式
  @Local globalInfoModel: GlobalInfoModel =
    AppStorageV2.connect(GlobalInfoModel, StorageKey.GLOBAL_INFO) ?? new GlobalInfoModel();

  build() {
    // 直接访问 globalInfoModel 的字段
    // 字段被 @Trace 修饰，变更会自动触发 UI 刷新
    Text(`宽度断点: ${this.globalInfoModel.widthBreakpoint}`)
  }
}

// 第四步：更新值（直接改字段，@Trace 自动追踪）
const globalInfoModel: GlobalInfoModel =
  AppStorageV2.connect(GlobalInfoModel, StorageKey.GLOBAL_INFO, () => new GlobalInfoModel())
    ?? new GlobalInfoModel();
globalInfoModel.statusBarHeight = 48;  // 直接赋值，自动触发订阅方刷新
// 注意：赋值后需要再次调用 connect 确保 AppStorageV2 持有最新引用
AppStorageV2.connect(GlobalInfoModel, StorageKey.GLOBAL_INFO, () => globalInfoModel);
```

### 与旧范式对比

```typescript
// 旧范式（AppStorage + @StorageProp，适合简单字符串/数值）
AppStorage.setOrCreate('handedness', 'unknown');

@Component
struct OldComponent {
  @StorageProp('handedness') handedness: string = 'unknown';
}

// 新范式（AppStorageV2 + @ObservedV2 + @Trace，适合复杂对象）
AppStorageV2.connect(GlobalInfoModel, StorageKey.GLOBAL_INFO, () => new GlobalInfoModel());

@ComponentV2
struct NewComponent {
  @Local globalInfoModel: GlobalInfoModel =
    AppStorageV2.connect(GlobalInfoModel, StorageKey.GLOBAL_INFO) ?? new GlobalInfoModel();
  // 访问 globalInfoModel.widthBreakpoint 等字段，@Trace 保证响应式
}
```

### 注意事项

- `AppStorageV2.connect` 第三个参数（默认值工厂函数）只在 key 不存在时调用
- 如果已经调用过一次 connect（已有值），后续 connect 调用的工厂函数不会被执行
- 修改 GlobalInfoModel 字段后，如果需要确保 AppStorageV2 中的引用是最新的，需要再次调用 connect 传入更新后的对象

---

## WindowUtil 断点响应式工具

WindowUtil 在 `EntryAbility.onWindowStageCreate` 中调用，负责：
1. 获取窗口对象
2. 将 UIContext 存入 AppStorageV2（PreferenceManager 等需要）
3. 初始化 GlobalInfoModel（断点、安全区高度）
4. 监听窗口尺寸变化和避让区变化

```typescript
// util/WindowUtil.ets
import { AppStorageV2, UIContext, window } from '@kit.ArkUI';
import { BusinessError } from '@kit.BasicServicesKit';
import { StorageKey } from '../common/CommonConstants';
import { GlobalInfoModel } from '../model/GlobalInfoModel';

export class WindowUtil {
  private static windowClass?: window.Window;
  private static uiContext: UIContext;

  // EntryAbility.onWindowStageCreate 的 loadContent 回调中调用
  public static initialize(windowStage: window.WindowStage) {
    try {
      WindowUtil.windowClass = windowStage.getMainWindowSync();
      const uiContext: UIContext = WindowUtil.windowClass.getUIContext();
      WindowUtil.uiContext = uiContext;
      // UIContext 也存入 AppStorageV2，供 PreferenceManager 等工具使用
      AppStorageV2.connect(UIContext, StorageKey.UI_CONTEXT, () => uiContext);
      WindowUtil.registerBreakpoint(WindowUtil.windowClass);
    } catch (err) {
      // 错误处理
    }
  }

  private static registerBreakpoint(windowClass: window.Window) {
    WindowUtil.getDeviceSize();
    const globalInfoModel: GlobalInfoModel =
      AppStorageV2.connect(GlobalInfoModel, StorageKey.GLOBAL_INFO, () => new GlobalInfoModel())
        ?? new GlobalInfoModel();

    // 获取状态栏高度
    const systemAvoidArea: window.AvoidArea =
      windowClass.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM);
    globalInfoModel.statusBarHeight = WindowUtil.uiContext.px2vp(systemAvoidArea?.topRect?.height ?? 0);

    // 获取导航条高度（手势导航时为 0，实体按键时为实际高度）
    const bottomArea: window.AvoidArea =
      windowClass.getWindowAvoidArea(window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR);
    globalInfoModel.naviIndicatorHeight = WindowUtil.uiContext.px2vp(bottomArea?.bottomRect?.height ?? 0);

    // 更新 AppStorageV2 中的引用
    AppStorageV2.connect(GlobalInfoModel, StorageKey.GLOBAL_INFO, () => globalInfoModel);

    // 监听窗口尺寸变化（折叠屏展开/旋转等）
    windowClass.on('windowSizeChange', (windowSize: window.Size) => WindowUtil.setWindowSize(windowSize));
    // 监听避让区变化（状态栏/导航条显示隐藏、虚拟键盘弹出等）
    windowClass.on('avoidAreaChange', (avoidAreaOption) => {
      if (avoidAreaOption.type === window.AvoidAreaType.TYPE_SYSTEM ||
        avoidAreaOption.type === window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR) {
        WindowUtil.setAvoidArea(avoidAreaOption.type, avoidAreaOption.area);
      }
    });
  }

  private static getDeviceSize(): void {
    try {
      const properties = WindowUtil.windowClass?.getWindowProperties();
      WindowUtil.setWindowSize(properties?.windowRect);
    } catch (err) {
      // 错误处理
    }
  }

  public static setAvoidArea(type: window.AvoidAreaType, area: window.AvoidArea) {
    const globalInfoModel: GlobalInfoModel =
      AppStorageV2.connect(GlobalInfoModel, StorageKey.GLOBAL_INFO, () => new GlobalInfoModel())
        ?? new GlobalInfoModel();
    if (type === window.AvoidAreaType.TYPE_SYSTEM) {
      globalInfoModel.statusBarHeight = WindowUtil.uiContext.px2vp(area?.topRect?.height ?? 0);
    } else {
      globalInfoModel.naviIndicatorHeight = WindowUtil.uiContext.px2vp(area?.bottomRect?.height ?? 0);
    }
    AppStorageV2.connect(GlobalInfoModel, StorageKey.GLOBAL_INFO, () => globalInfoModel);
  }

  public static setWindowSize(windowSize?: window.Size | window.Rect) {
    const globalInfoModel: GlobalInfoModel =
      AppStorageV2.connect(GlobalInfoModel, StorageKey.GLOBAL_INFO, () => new GlobalInfoModel())
        ?? new GlobalInfoModel();
    if (windowSize) {
      globalInfoModel.deviceHeight = WindowUtil.uiContext.px2vp(windowSize.height);
      globalInfoModel.deviceWidth = WindowUtil.uiContext.px2vp(windowSize.width);
    }
    // 从 UIContext 直接获取当前断点（系统 API）
    globalInfoModel.widthBreakpoint = WindowUtil.uiContext.getWindowWidthBreakpoint();
    globalInfoModel.heightBreakpoint = WindowUtil.uiContext.getWindowHeightBreakpoint();
    AppStorageV2.connect(GlobalInfoModel, StorageKey.GLOBAL_INFO, () => globalInfoModel);
  }

  // EntryAbility.onWindowStageDestroy 中调用
  public static unregisterBreakpoint() {
    WindowUtil.windowClass?.off('windowSizeChange');
    WindowUtil.windowClass?.off('avoidAreaChange');
  }
}
```

### EntryAbility 接入

```typescript
// entryability/EntryAbility.ets
import { AbilityConstant, ConfigurationConstant, UIAbility, Want } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import { WindowUtil } from '../util/WindowUtil';

export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    // 可选：跟随系统深浅色
    this.context.getApplicationContext().setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET);
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    windowStage.loadContent('pages/MainPage', (err) => {
      if (err?.code) return;
      // loadContent 回调中调用，确保 UIContext 已就绪
      WindowUtil.initialize(windowStage);
    });
  }

  onWindowStageDestroy(): void {
    // 取消窗口监听
    WindowUtil.unregisterBreakpoint();
  }
}
```

---

## BreakpointType 断点响应式工具

```typescript
// util/BreakpointSystem.ets

export interface BreakpointTypeOptions<T> {
  xs?: T;
  sm: T;
  md: T;
  lg: T;
  xl?: T;
}

// 泛型断点工具：根据当前 WidthBreakpoint 返回对应值
export class BreakpointType<T> {
  private xs: T;
  private sm: T;
  private md: T;
  private lg: T;
  private xl: T;

  public constructor(param: BreakpointTypeOptions<T>) {
    this.xs = param.xs ?? param.sm;  // xs 不传时回退到 sm
    this.sm = param.sm;
    this.md = param.md;
    this.lg = param.lg;
    this.xl = param.xl ?? param.lg;  // xl 不传时回退到 lg
  }

  public getValue(currentBreakpoint: WidthBreakpoint): T {
    if (currentBreakpoint === WidthBreakpoint.WIDTH_XS) return this.xs;
    if (currentBreakpoint === WidthBreakpoint.WIDTH_SM) return this.sm;
    if (currentBreakpoint === WidthBreakpoint.WIDTH_MD) return this.md;
    if (currentBreakpoint === WidthBreakpoint.WIDTH_XL) return this.xl;
    return this.lg;  // WIDTH_LG 和默认情况
  }
}
```

### BreakpointType 使用示例

```typescript
// 根据断点返回不同的边距 Resource
const margin = new BreakpointType({
  sm: $r('sys.float.padding_level8'),   // 手机
  md: $r('sys.float.padding_level12'),  // 折叠屏展开/平板竖屏
  lg: $r('sys.float.padding_level16')   // 平板横屏/大屏
}).getValue(this.globalInfoModel.widthBreakpoint);

// 根据断点返回不同的列数
const crossCount = new BreakpointType({
  sm: 1,
  md: 2,
  lg: 3
}).getValue(this.globalInfoModel.widthBreakpoint);

// 根据断点和高度断点组合判断（折叠屏横屏特殊处理）
const bannerCount: number = new BreakpointType({
  sm: 1,
  md: this.globalInfoModel.heightBreakpoint === HeightBreakpoint.HEIGHT_LG ? 1 : 2,
  lg: 2,
}).getValue(this.globalInfoModel.widthBreakpoint);
```

### WidthBreakpoint 枚举值（系统内置，来自 UIContext.getWindowWidthBreakpoint()）

| 枚举值 | 对应场景 |
|---|---|
| `WidthBreakpoint.WIDTH_XS` | 超小屏（折叠屏折叠态） |
| `WidthBreakpoint.WIDTH_SM` | 手机竖屏 |
| `WidthBreakpoint.WIDTH_MD` | 折叠屏展开/平板竖屏 |
| `WidthBreakpoint.WIDTH_LG` | 平板横屏/大屏 |
| `WidthBreakpoint.WIDTH_XL` | 超大屏 |

---

## 完整可运行代码模板

以下是可直接复制到项目的 MainPage 骨架，包含所有核心能力：

```typescript
// pages/MainPage.ets

import { AppStorageV2, curves, LengthMetrics } from '@kit.ArkUI';
import { motion } from '@kit.MultimodalAwarenessKit';
import {
  hdsMaterial,
  HdsNavigation,
  HdsNavigationTitleMode,
  HdsTabs,
  HdsTabsController,
  ScrollEffectType,
} from '@kit.UIDesignKit';
import { GlobalInfoModel } from '../model/GlobalInfoModel';
import { BreakpointType } from '../util/BreakpointSystem';

const enum StorageKey {
  GLOBAL_INFO = 'SmartReach_sample_GlobalInfoModel',
}

@Entry
@ComponentV2
struct MainPage {
  // 通过 AppStorageV2 连接全局窗口信息，@Local 保证响应式
  @Local globalInfoModel: GlobalInfoModel =
    AppStorageV2.connect(GlobalInfoModel, StorageKey.GLOBAL_INFO) ?? new GlobalInfoModel();

  private controller: HdsTabsController = new HdsTabsController();

  // FAB 状态
  @Local isFloatingRight: boolean = true;
  @Local floatingHasAppeared: boolean = false;

  // 关键：callback 定义为成员字段，保证 on/off 传同一引用
  handleHoldingHandChange: Callback<motion.HoldingHandStatus> = (status: motion.HoldingHandStatus) => {
    if (canIUse('SystemCapability.MultimodalAwareness.Motion')) {
      if (status === motion.HoldingHandStatus.LEFT_HAND_HELD) {
        this.isFloatingRight = false;
      } else if (status === motion.HoldingHandStatus.RIGHT_HAND_HELD) {
        this.isFloatingRight = true;
      }
    }
  }

  aboutToAppear(): void {
    try {
      if (canIUse('SystemCapability.MultimodalAwareness.Motion')) {
        motion.on('holdingHandChanged', this.handleHoldingHandChange);
      }
    } catch (error) {
      // 静默回退，不影响正常使用
    }
  }

  aboutToDisappear(): void {
    try {
      if (canIUse('SystemCapability.MultimodalAwareness.Motion')) {
        // 传同一引用，正确注销
        motion.off('holdingHandChanged', this.handleHoldingHandChange);
      }
    } catch (error) {
      // 静默回退
    }
  }

  @Builder
  floatingButton(alignRules: AlignRuleOption, edge: TransitionEdge, curve: ICurve) {
    Row() {
      SymbolGlyph($r('sys.symbol.square_and_pencil_fill'))
        .fontColor([$r('sys.color.icon_on_primary')])
        .fontSize($r('sys.float.Title_M'))
    }
    .alignRules(alignRules)
    .transition(
      TransitionEffect.move(edge).animation({ curve: curve })
    )
    .onAppear(() => {
      this.floatingHasAppeared = true;
    })
    .margin({
      left: new BreakpointType({
        sm: $r('sys.float.padding_level8'),
        md: $r('sys.float.padding_level12'),
        lg: $r('sys.float.padding_level16')
      }).getValue(this.globalInfoModel.widthBreakpoint),
      right: new BreakpointType({
        sm: $r('sys.float.padding_level8'),
        md: $r('sys.float.padding_level12'),
        lg: $r('sys.float.padding_level16')
      }).getValue(this.globalInfoModel.widthBreakpoint),
      bottom: 100,
    })
    .backgroundColor($r('sys.color.background_emphasize'))
    .borderRadius('50%')
    .clip(true)
    .alignItems(VerticalAlign.Center)
    .justifyContent(FlexAlign.Center)
    .width(56)
    .aspectRatio(1)
  }

  build() {
    HdsNavigation() {
      RelativeContainer() {
        // HdsTabs：adaptToHandedness 自动跟手，不需要手动改 barPosition
        HdsTabs({ controller: this.controller }) {
          // TabContent 列表（根据实际业务填充）
        }
        .width('100%')
        .height('100%')
        .barOverlap(true)
        .vertical(false)
        .barPosition(BarPosition.End)
        .barFloatingStyle({
          adaptToHandedness: true,
          barBottomMargin: this.globalInfoModel.naviIndicatorHeight > 0
            ? this.globalInfoModel.naviIndicatorHeight
            : $r('sys.float.padding_level8'),
          systemMaterialEffect: {
            materialType: hdsMaterial.MaterialType.ADAPTIVE,
            materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE,
          },
        })

        // FAB：手动根据 isFloatingRight 切换左右锚点
        if (this.isFloatingRight) {
          this.floatingButton(
            {
              right: { anchor: '__container__', align: HorizontalAlign.End },
              bottom: { anchor: '__container__', align: VerticalAlign.Bottom }
            },
            TransitionEdge.END,
            this.floatingHasAppeared
              ? curves.interpolatingSpring(0, 1, 170, 17)  // 后续切换
              : curves.interpolatingSpring(0, 1, 200, 17)  // 首次出现
          )
        } else {
          this.floatingButton(
            {
              left: { anchor: '__container__', align: HorizontalAlign.Start },
              bottom: { anchor: '__container__', align: VerticalAlign.Bottom }
            },
            TransitionEdge.START,
            curves.interpolatingSpring(0, 1, 170, 17)
          )
        }
      }
    }
    .hideBackButton(true)
    .titleMode(HdsNavigationTitleMode.MINI)
    .mode(NavigationMode.Stack)
    .titleBar({
      content: {
        title: {
          mainTitle: $r('app.string.app_name'),
        },
      },
      style: {
        scrollEffectOpts: {
          enableScrollEffect: true,
          scrollEffectType: ScrollEffectType.GRADIENT_BLUR,
          blurEffectiveEndOffset: LengthMetrics.vp(64),
        },
        systemMaterialEffect: {
          materialType: hdsMaterial.MaterialType.ADAPTIVE,
          materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE,
        },
      },
      avoidLayoutSafeArea: false,
      enableComponentSafeArea: false,
    })
    .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
  }
}
```

---

## 常见坑与修复

| 现象 | 根因 | 解法 |
|---|---|---|
| `motion.off` 后仍然收到事件，或事件触发次数翻倍 | off 时传了新建的匿名函数，与 on 时的引用不同，off 无效，每次 aboutToAppear 都新增一个监听 | 把 callback 定义为 class 成员字段，on/off 都传 `this.handleHoldingHandChange` |
| FAB 首次出现时动效过于"弹跳" | 首次入场用了后续切换的较低刚度参数 | 用 `floatingHasAppeared` 标志，首次传 `(0,1,200,17)`，后续传 `(0,1,170,17)` |
| 开启 adaptToHandedness 后 Tab 不移动 | 需要配合 `barFloatingStyle.barBottomMargin` 给 Tab 设置浮动间距 | 传入 `naviIndicatorHeight`（导航条高度），无导航条时传 `$r('sys.float.padding_level8')` |
| GlobalInfoModel 字段改了但 UI 没有刷新 | 用了旧的 `@Observed` + `@ObjectLink` 而非 `@ObservedV2` + `@Trace` | 切换到新范式：类上加 `@ObservedV2`，每个响应式字段加 `@Trace` |
| AppStorageV2.connect 后修改字段无效 | connect 返回的是对象引用，修改字段后需要再次调用 connect 传入更新后的对象，AppStorageV2 才能感知 | 修改字段后调用 `AppStorageV2.connect(GlobalInfoModel, key, () => updatedObj)` |
| `canIUse` 不调用直接 `motion.on` 崩溃 | 设备不支持 `SystemCapability.MultimodalAwareness.Motion` | 所有 `motion.on/off` 调用前必须 `if (canIUse('SystemCapability.MultimodalAwareness.Motion'))` |
| 折叠屏展开后 Tab 位置错乱 | 没有监听 windowSizeChange 更新断点 | 在 WindowUtil 中注册 `windowSizeChange` 监听，动态更新 `widthBreakpoint` 和 `heightBreakpoint` |
| 大屏（平板）Tab 仍在底部 | 大屏应切换为侧栏模式（vertical:true），barFloatingStyle 不适用大屏 | 根据 widthBreakpoint 判断，`WIDTH_MD/LG/XL` 时改用 `vertical(true)` + `barPosition` 切换 |
| UIDesignKit 导入报错（IDE 误报） | IDE 静态分析误报，构建时实际可用 | 不要因为 IDE 报红就删除 import；hvigor 构建才是验证标准 |

---

## 从旧范式迁移（AppStorage → AppStorageV2）

若工程里已有一份早期 `HandednessManager`（`AppStorage.setOrCreate` + `@StorageProp`）实现，握姿回调的保存机制通常已正确（用 `listener` 字段保存引用），可按以下顺序渐进升级：

1. 状态存储用的是 `AppStorage.setOrCreate` + `@StorageProp('handedness')`，字符串 key 类型不安全，且与 `AppStorageV2` 体系不统一
2. FAB 缺少首次出现与后续切换的动效区分
3. 建议引入 `floatingHasAppeared` 标志管理首次/后续动效

### 升级路线（两步走）

**步骤一（最小改动，优先处理 HdsTabs 跟手）：**

保留现有 `HandednessManager` 不动，只把 HdsTabs 配置升级：

```typescript
HdsTabs({ controller: this.controller }) { /* ... */ }
  .barPosition(BarPosition.End)  // 保持固定，不要手动切换
  .barFloatingStyle({
    adaptToHandedness: true,     // 加上这一行，HDS 自动处理握姿，不需要额外代码
    barBottomMargin: ...,
    systemMaterialEffect: { ... },
  })
```

**步骤二（完整升级，长期方案）：**

1. 把 `HandednessManager` 里的 `AppStorage` 替换为 `AppStorageV2`，或在主页面按官方 Demo 模式把 callback 作为成员字段，不再使用独立 Manager
2. 把全局状态模型升级为 `@ObservedV2 + @Trace`
3. FAB 组件加 `floatingHasAppeared` 标志，区分首次/后续动效参数
4. 把 `@StorageProp('handedness')` 改为 `AppStorageV2.connect(...)` 取握姿与断点状态

### 先验证 off 是否正确注销

检查既有 `HandednessManager.stop()`，确认传的是保存的引用而非新函数：

```typescript
static stop(): void {
  if (!HandednessManager.started || !HandednessManager.listener) return;
  if (canIUse('SystemCapability.MultimodalAwareness.Motion')) {
    motion.off('holdingHandChanged', HandednessManager.listener);  // 传已保存的 listener 引用，正确
  }
  HandednessManager.listener = null;
  HandednessManager.started = false;
}
```

这一步若已正确则无需改动，接下来最优先处理的是 HdsTabs 的 `barFloatingStyle.adaptToHandedness: true`。

---

## 单浮层迁移模板（RelativeContainer + alignRules，官方写法）

除 FAB 之外，侧抽屉、悬浮搜索框、悬浮工具条这类单个浮层，用 `RelativeContainer + alignRules` 切换左右锚点更稳，无需改 margin：

```typescript
@State align: AlignRuleOption = { right: { anchor: '__container__', align: HorizontalAlign.End }, bottom: { anchor: '__container__', align: VerticalAlign.Bottom } };

handler = (s: motion.HoldingHandStatus) => {
  this.getUIContext().animateTo({ curve: curves.interpolatingSpring(0, 1, 288, 30) }, () => {
    if (s === motion.HoldingHandStatus.LEFT_HAND_HELD) {
      this.align = { left: { anchor: '__container__', align: HorizontalAlign.Start }, bottom: { anchor: '__container__', align: VerticalAlign.Bottom } };
    } else if (s === motion.HoldingHandStatus.RIGHT_HAND_HELD) {
      this.align = { right: { anchor: '__container__', align: HorizontalAlign.End }, bottom: { anchor: '__container__', align: VerticalAlign.Bottom } };
    }
  });
};
```

> 映射约定：**握持手同侧 = 拇指可达区**。`left → Start`，`right → End`，`unknown → 默认 Start`。

---

## 最小接入速查（不想上完整方案时用）

1. 声明权限 `ohos.permission.DETECT_GESTURE`（含 reason / usedScene），`deviceTypes` 加 `tablet` / `2in1`。
2. 写一个 `HandednessManager`：`canIUse('SystemCapability.MultimodalAwareness.Motion')` 探测 → `motion.on/off` → 写入 handedness 状态（`left` / `right` / `unknown`）。用 `AppStorage` 还是 `AppStorageV2` 取决于工程现有状态体系。
3. UI 侧订阅 handedness：
   - 手机底部 Tab：`barFloatingStyle.adaptToHandedness: true`，免代码；
   - 大屏侧栏：按 handedness 切 `barPosition`（`End` / `Start`）；
   - FAB / 悬浮浮层：切 `alignContent` + 翻 `margin`，用 `interpolatingSpring(0, 1, 288, 30)` 平滑迁移；
   - 单个独立浮层：`RelativeContainer + alignRules` 切左/右锚。
4. 不支持的设备静默回退到默认布局，永远不要让缺能力变成白屏或异常。

## 速查：常见现象与根因

| 现象 / 报错 | 根因 | 解法 |
|---|---|---|
| `motion.on` 编译或运行报错 | 设备 / SDK 不支持 | `canIUse('SystemCapability.MultimodalAwareness.Motion')` 必加 |
| 永远 `unknown` / 不切换 | `DETECT_GESTURE` 未在 module.json5 声明 | 加权限 + reason / usedScene |
| 切换瞬间"跳变"不自然 | 直接改布局无插值 | 用 `animation({ curve: interpolatingSpring(...) })` 或改 `RelativeContainer + alignRules` |
| 手机 Tab 不需要监听 | HDS 已封装 | 直接 `barFloatingStyle.adaptToHandedness: true` |
| 大屏没动 | 大屏走 `vertical(true)` 侧栏，不走 floating | 手动按 handedness 切 `barPosition` |
| 部分 Pad / 2in1 没有 motion | 系统能力差异 | 静默回退到 `unknown`（保持默认 UI） |

---
name: harmonyos-immersive-light
description: >-
  HarmonyOS NEXT（API 26+，鸿蒙 7+）沉浸光感视效（Spatialization / Spatial UI / 液态玻璃）最全实战，蒸馏自华为官方 Spatialization 示例（含 v2 升级，2026-10-20）。通用，可用于任意鸿蒙项目。
  覆盖：①材质 API 全谱（uiMaterial.ImmersiveMaterial 通用组件 + hdsMaterial 系统级 HDS）；②HdsNavigation/HdsNavDestination 标题栏 systemMaterialEffect + GRADIENT_BLUR + bindToScrollable + 动态隐藏 + avoidLayoutSafeArea 区别 + backIcon.action；③HdsTabs 悬浮底栏 barFloatingStyle systemMaterialEffect/adaptToHandedness/miniBar；④按钮/菜单/弹窗/输入框 attributeModifier + MaterialUtil 降级（含 canUseUIMaterial 逐点禁用）；⑤档位 MaterialLevel 持久化 + 设备能力探测；⑥滚动联动 dynamicHideBar 条件判断（宽高比 + HeightBreakpoint）+ avoidAreaChange 动态监听；⑦WaterFlow + WaterFlowSections 完整内容区配方；⑧轻量工具栏光感（backgroundBlurStyle 叠底图）。
  触发：沉浸光感、液态玻璃、空间化、Spatial UI、Spatialization、systemMaterialEffect、systemMaterial、ImmersiveMaterial、ImmersiveStyle、ImmersiveOptions、hdsMaterial、MaterialType、MaterialLevel、ADAPTIVE、IMMERSIVE、EXQUISITE、HdsNavigation、HdsNavDestination、HdsTabs、HdsTabsController、barFloatingStyle、barOverlap、miniBar、HdsBarStyle、adaptToHandedness、bindToScrollable、dynamicHideTitleBar、HideMode、SCROLL_UP_TO、ScrollEffectType、GRADIENT_BLUR、blurEffectiveStartOffset、blurEffectiveEndOffset、attributeModifier、CommonModifier、降级、backgroundBlurStyle、apiAvailable、getSystemMaterialTypes、needDynamicHideBar、WaterFlow、WaterFlowSections、HeightBreakpoint、avoidAreaChange、canUseUIMaterial、backIcon。
---

# HarmonyOS 沉浸光感视效（Spatialization）最全实战（API 26+）

> **来源**：基于华为官方样例 `Spatialization`（沉浸光感空间化）+ `SmartReach`（智感握姿）蒸馏，对齐 **API 26（HarmonyOS SDK 26.0.0）/ 鸿蒙 7** 行为。
> **适用**：任意 HarmonyOS NEXT（ArkTS / ArkUI）项目；HDS 组件需要 `@kit.UIDesignKit`（HDS 闭源 SDK，IDE 可能报 "Cannot find module"，以 hvigor 真机为准）。
> **核心三件套**：HdsNavigation/HdsNavDestination · HdsTabs · uiMaterial.ImmersiveMaterial。整套用下来 = "标题栏渐变模糊 + 底部 Tab 悬浮材质 + 按钮/弹窗内联光感 + 设备能力降级"。

---

## 0. 前置条件 & 心智模型

| 项 | 要求 |
|---|---|
| SDK | **API 26（鸿蒙 7）及以上**。低于 26 自动走传统 `backgroundBlurStyle` 降级 |
| 依赖 | `@kit.UIDesignKit`（HDS：`hdsMaterial`、`HdsTabs`、`HdsNavigation`、`HdsNavDestination`、`HdsTabsController`、`HdsBarStyle`、`HdsAnimationMode`、`HideMode`、`TextStyleMode`、`ScrollEffectType`、`HdsNavigationMenuContentOptions`）+ `@kit.ArkUI`（通用：`uiMaterial`、`CommonModifier`、`ComponentContent`、`SymbolGlyphModifier`） |
| 设备能力探测 | `deviceInfo.apiAvailable('26.0.0')` + **`hdsMaterial.getSystemMaterialTypes().length > 0`**（关键，缺一不开） |
| 握姿能力探测 | `canIUse('SystemCapability.MultimodalAwareness.Motion')`（智感握姿用） |
| 状态管理 | 示例统一用 **V2**（`@ComponentV2` + `@Local` + `AppStorageV2.connect` + `@ObservedV2/@Trace`），便于跨页面共享档位 |

**两个 API 层级**（核心心智）：

| 层级 | 模块 | 用途 | 关键类型 |
|---|---|---|---|
| **HDS 系统级**（推荐用于 HDS 组件） | `@kit.UIDesignKit` → `hdsMaterial` | 用在 `HdsTabs.barFloatingStyle.systemMaterialEffect` / `titleBar.style.systemMaterialEffect` 等"组件内置插槽" | `hdsMaterial.MaterialType`(ADAPTIVE/IMMERSIVE)、`hdsMaterial.MaterialLevel`(ADAPTIVE/EXQUISITE/GENTLE/SMOOTH) |
| **通用组件级** | `@kit.ArkUI` → `uiMaterial` | 用在任何普通组件的 `.systemMaterial(...)` 属性、菜单/弹窗 options 的 `systemMaterial` 字段 | `uiMaterial.ImmersiveMaterial`、`uiMaterial.ImmersiveStyle`(ULTRA_THIN/THIN/REGULAR/THICK/ULTRA_THICK)、`uiMaterial.ImmersiveOptions` |

> 一句话区分：**HDS 组件内置插槽用 `hdsMaterial`，自己写的组件用 `uiMaterial`**。

---

## 1. 通用能力探测 + 自动降级（必装第一步）

把"能不能开材质"集中到一个工具，**整个工程其它地方不再判断**。降级策略：API 不够 / 设备无材质能力 → 退回 `backgroundBlurStyle` + 普通背景色。

```ts
// core/MaterialUtil.ets （直接复制即可）
import { uiMaterial } from '@kit.ArkUI';
import { deviceInfo } from '@kit.BasicServicesKit';
import { hdsMaterial } from '@kit.UIDesignKit';

export enum CustomImmersiveStyle { ULTRA_THIN, THIN, REGULAR, THICK, ULTRA_THICK }

interface ModifierOptions {
  modifier: CommonModifier;
  style: CustomImmersiveStyle;
  backgroundColor?: ResourceColor;
  materialColor?: ResourceColor;
  backgroundBlurStyle?: BlurStyle;
}

interface MaterialOptions<T> extends ThisType<T> {
  systemMaterial?: SystemUiMaterial;
}

interface ModifierOptions {
  modifier: CommonModifier;
  style: CustomImmersiveStyle;
  /** 显式禁用材质（调试模式或降级专用），传 false 时强制走 backgroundColor 兜底 */
  canUseUIMaterial?: boolean;
  backgroundColor?: ResourceColor;
  materialColor?: ResourceColor;
  backgroundBlurStyle?: BlurStyle;
}

export class MaterialUtil {
  /** 设备是否支持沉浸光感（API ≥ 26 且系统材质能力非空） */
  static supported(): boolean {
    return deviceInfo.apiAvailable('26.0.0') && hdsMaterial.getSystemMaterialTypes().length > 0;
  }

  /**
   * 给任意组件挂材质 Modifier；不支持 → 降级到 backgroundBlurStyle + 背景色
   * canUseUIMaterial 默认 true；传 false 可强制降级（非真机调试、特殊场景下关闭材质）
   */
  static getMaterialModifier(opt: ModifierOptions): CommonModifier {
    const canUse = opt.canUseUIMaterial !== false;  // 未传时默认 true
    if (canUse && MaterialUtil.supported()) {
      const mat: uiMaterial.ImmersiveOptions = {
        style: uiMaterial.ImmersiveStyle.ULTRA_THIN, // 见 §6 档位对照
        interactive: true,                            // 按压点光源 / 弹性反馈
        lightEffect: { color: undefined }             // 系统自适应颜色
      };
      if (opt.materialColor) {
        mat.materialColor = opt.materialColor;       // 控制材质着色（深浅色都安全的资源色）
      }
      opt.modifier.systemMaterial(new uiMaterial.ImmersiveMaterial(mat));
    } else {
      if (opt.backgroundColor) opt.modifier.backgroundColor(opt.backgroundColor);
      if (opt.backgroundBlurStyle) opt.modifier.backgroundBlurStyle(opt.backgroundBlurStyle);
    }
    return opt.modifier;
  }

  /** 给菜单/弹窗的 options 注入 systemMaterial，不支持时原样返回（开发者继续传 backgroundBlurStyle 兜底） */
  static getMaterialOptions<T>(option: T): MaterialOptions<T> | T {
    if (MaterialUtil.supported()) {
      const o = option as MaterialOptions<T>;
      o.systemMaterial = new uiMaterial.ImmersiveMaterial({
        style: uiMaterial.ImmersiveStyle.THICK,
        interactive: true,
        lightEffect: { color: undefined }
      });
      return o;
    }
    return option;
  }
}
```

> **铁律**：所有沉浸光感入口都过 `MaterialUtil`。不要在业务代码里再写 `deviceInfo.apiAvailable` 判断或硬编码 `new uiMaterial.ImmersiveMaterial`。

---

## 2. 标题栏（HdsNavigation / HdsNavDestination）—— 最高频

### 2.1 列表页（HdsNavigation）："滚动渐变模糊 + 系统材质" 标准配方

```ts
import { hdsMaterial, HdsNavigation, HdsNavigationTitleMode, ScrollEffectType } from '@kit.UIDesignKit';

HdsNavigation(this.pathStack) {
  List({ scroller: this.scroller }) { /* ... */ }
    .edgeEffect(EdgeEffect.None)
    .clipContent(ContentClipMode.SAFE_AREA) // 让 List 内容在安全区边界正确裁剪（非影响事件分发）
}
.mode(NavigationMode.Stack)
.hideBackButton(true)
.titleMode(HdsNavigationTitleMode.MINI)
.titleBar({
  style: {
    scrollEffectOpts: {
      enableScrollEffect: true,                          // 滚动驱动模糊强度
      scrollEffectType: ScrollEffectType.GRADIENT_BLUR,  // 渐变模糊（顶部强→底弱）
      // 可选：自定义模糊作用范围
      // blurEffectiveStartOffset: LengthMetrics.vp(0),
      // blurEffectiveEndOffset:   LengthMetrics.vp(56),
    },
    systemMaterialEffect: {
      materialType:  hdsMaterial.MaterialType.ADAPTIVE,  // 默认 ADAPTIVE，跟随系统/场景
      materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE, // 跟随系统沉浸光感档位
    },
  },
})
.bindToScrollable([this.scroller])  // 重点：把 scroller 绑给标题栏，模糊强度跟随滚动
.ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
```

> **blurEffectiveEndOffset 动态计算公式**：当需要精确控制渐变模糊的范围时，使用 `statusBarHeight + 56`（状态栏高度 + 标题栏高度），而不是写死固定值：
> ```ts
> blurEffectiveEndOffset: LengthMetrics.vp(this.globalInfoModel.statusBarHeight + 56)
> ```
> 简单场景下写死 `LengthMetrics.vp(56)` 也可以（忽略状态栏高度），但多设备适配建议动态读取。
```

### 2.2 二级页（HdsNavDestination）：常关闭滚动模糊、用 IMMERSIVE 实心材质

详情页/工具页希望"标题区有材质感、但不要随滚动变化"：

```ts
HdsNavDestination() { /* 内容 */ }
  .titleBar({
    content: {
      title: { mainTitle: this.title },
      // 自定义返回按钮动作（可选，默认返回上一页）
      backIcon: {
        action: () => { this.handleBackBtnAction(); }
      },
      menu: this.menus,  // 右上角菜单（可选，见 §2.4）
    },
    style: {
      scrollEffectOpts: {
        enableScrollEffect: false,                         // 关闭，标题栏始终一致
        scrollEffectType: ScrollEffectType.GRADIENT_BLUR,
      },
      systemMaterialEffect: {
        materialType:  hdsMaterial.MaterialType.IMMERSIVE, // 实心沉浸（更厚的"液态玻璃"感）
        materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE,
      },
    },
    avoidLayoutSafeArea: false,       // false = 标题区不延伸进状态栏（大多数详情页用此值）
    enableComponentSafeArea: false,   // false = 组件内部不做安全区偏移（配合外层 ignoreLayoutSafeArea）
  })
```

**avoidLayoutSafeArea 使用场景说明**：

| 值 | 效果 | 适用场景 |
|---|---|---|
| `false`（默认） | 标题栏不延伸进状态栏，正常避让 | 绝大多数二级页、工具页 |
| `true` | 标题栏延伸进状态栏区域（内容填满顶部） | 内嵌 `HdsNavigation` 的嵌套场景，如瀑布流大图详情页 |

### 2.3 动态隐藏标题栏（上滑隐藏 / 下滑显示）

```ts
import { HideMode } from '@kit.UIDesignKit';

HdsNavDestination() { /* ... */ }
  .dynamicHideTitleBar({
    hideTitleArea: true,
    hideStatusBar: true,
    mode: HideMode.SCROLL_UP_TO,    // 上滑超过阈值才隐藏
  })
  .hideTitleBar(true)                // 与 dynamicHide 配合
```

### 2.4 标题栏右上 menu（系统材质菜单）

```ts
import { HdsNavigationMenuContentOptions, TextStyleMode } from '@kit.UIDesignKit';
import { ComponentContent } from '@kit.ArkUI';

private menuId = 'AnyUniqueMenuId';
private menus: HdsNavigationMenuContentOptions = {
  value: [{
    content: {
      label: $r('app.string.level'),
      icon:  $r('sys.symbol.house_fill'),
      type:  TextStyleMode.NORMAL,
      componentId: this.menuId,
      action: () => {
        const ui = this.getUIContext();
        const node = new ComponentContent(ui, wrapBuilder(myMenuBuilder));
        ui.getPromptAction().openMenu(node, { id: this.menuId },
          MaterialUtil.getMaterialOptions<MenuOptions>({
            mask: false,
            backgroundBlurStyle: BlurStyle.COMPONENT_THICK,  // 不支持设备的兜底
          }) as MenuOptions);
      }
    }
  }],
};
// titleBar.content.menu: this.menus
```

> `openMenu` 第三参就是 `MaterialUtil.getMaterialOptions(...)` 的产物；这种"options 注入"模式同样适用于 `openCustomDialog`。

---

## 3. HdsTabs 底部悬浮 Tab（最具辨识度的"沉浸光感"）

### 3.1 标准配方（4-5 个 Tab、悬浮、自适应握姿）

```ts
import { HdsTabs, HdsTabsController, hdsMaterial } from '@kit.UIDesignKit';

private controller = new HdsTabsController();

HdsTabs({ controller: this.controller }) {
  Repeat(this.tabsBar).each((it: RepeatItem<BottomTabBarStyle>) => {
    TabContent() { /* page */ }.tabBar(it.item)
  })
}
.scrollable(false)
.barOverlap(true)                                  // 悬浮（内容延伸到 Tab 下方）
.vertical(false)
.barPosition(BarPosition.End)
.onAttach(() => {                                  // 预加载 Tab 内容，切换零白屏
  try { this.controller.preloadItems([0, 1, 2, 3, 4]); } catch (e) {}
})
.barFloatingStyle({
  barBottomMargin: this.naviIndicatorHeight > 0
    ? this.naviIndicatorHeight
    : $r('sys.float.padding_level8'),
  adaptToHandedness: true,                         // 重点：智感握姿：HDS 自动跟随握持手平移
  systemMaterialEffect: {
    materialType:  hdsMaterial.MaterialType.ADAPTIVE,
    materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE,
  }
})
```

### 3.2 自定义档位（用户可切）

把 `materialLevel` 接到 `@Local` 状态（持久化到 `AppStorageV2` / `PersistenceV2`）：

```ts
@Local custom: MaterialLevelItem =
  AppStorageV2.connect(MaterialLevelItem, 'MATERIAL_LEVEL', () => new MaterialLevelItem())!;

barFloatingStyle({
  systemMaterialEffect: {
    materialType:  hdsMaterial.MaterialType.ADAPTIVE,
    materialLevel: this.custom.level,             // EXQUISITE / GENTLE / SMOOTH / ADAPTIVE
  },
});

@ObservedV2
export class MaterialLevelItem {
  public title: ResourceStr = '';
  @Trace public level: hdsMaterial.MaterialLevel = hdsMaterial.MaterialLevel.GENTLE;
}
```

### 3.3 滚动联动隐藏 / 显示底栏（HdsAnimationMode）

```ts
import { HdsAnimationMode } from '@kit.UIDesignKit';

private isScrollUp = false;
handleTabBarAnimation(yOffset: number): void {
  if (yOffset > 0 && !this.isScrollUp) {
    this.isScrollUp = true;
    this.controller.applyHideAnimation(HdsAnimationMode.SCROLL_ANIMATION);
  } else if (yOffset < 0 && this.isScrollUp) {
    this.isScrollUp = false;
    this.controller.applyShowAnimation(HdsAnimationMode.SCROLL_ANIMATION);
  }
}
// 业务层在内容滚动时把 yOffset 抛上来调它
```

**何时才需要动态隐藏底栏（needDynamicHideBar）**：不是所有设备都需要，只有"小屏横屏"或"中屏横屏"时底栏会严重遮挡内容，才值得开启。判断依据是窗口宽高比：

```ts
// WindowUtil.ets 中的宽高比判断（官方 Demo 实际逻辑）
import { WidthBreakpoint, HeightBreakpoint } from '@kit.ArkUI';

function shouldEnableDynamicHideBar(
  widthBreakpoint: WidthBreakpoint,
  deviceWidth: number,
  deviceHeight: number
): boolean {
  const aspectRatio = deviceWidth / deviceHeight;
  // sm（手机）横屏宽高比 > 9/10.8（约 0.83），或 md（平板小屏）横屏宽高比 > 9/7.2（约 1.25）
  return (widthBreakpoint === WidthBreakpoint.WIDTH_SM && aspectRatio > 9 / 10.8) ||
    (widthBreakpoint === WidthBreakpoint.WIDTH_MD && aspectRatio > 9 / 7.2);
}
```

### 3.4 折叠/展开"迷你 Bar"（music player 风格）

`HdsTabs` 内置 **miniBar 模式**：把"正在播放"等浮层挤在 Tab 上方。

```ts
import { HdsBarStyle } from '@kit.UIDesignKit';

@Local isMiniBar: boolean = true;

barFloatingStyle({
  systemMaterialEffect: {
    materialType:  hdsMaterial.MaterialType.IMMERSIVE,
    materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE,
  },
  miniBar: {
    miniBarBuilder: () => this.miniBarBuilder(),
    onBarStyleChange: (s: HdsBarStyle) => {
      this.isMiniBar = (s === HdsBarStyle.COLLAPSE);
    },
  },
});
```

### 3.5 智感握姿（Smart Reach）— 见专题 skill

- HdsTabs **直接** `adaptToHandedness: true`（不要自己监听 `motion.holdingHandChanged`）。
- 自己写的 FAB / 浮层用 `RelativeContainer + alignRules` + `motion.on('holdingHandChanged')`，详见 `harmonyos-smart-reach-v2` skill（v2 版本修正了 motion.off 同引用问题）。

---

## 4. 按钮 / 输入框 / 卡片用 `attributeModifier` 接入

> ### 4.0 先看这条：HarmonyOS 7 的生效范围约束（targetSdkVersion ≥ 26.0.0）
>
> 官方 2026-09 行为变更（真机 HarmonyOS 7.0.0+ 实测生效）：
> **除「弹窗类组件/接口」与 Slider / Toggle / Select 外，普通组件的 `systemMaterial`（ImmersiveMaterial）
> 只在① NavDestination 标题栏、② 横向 Tabs 中 `barPosition = End` 的底部 TabBar 内生效；
> 在页面内容区设置完全无效**。
>
> 症状（本仓库真实踩坑）：给 `Row/Column/Text` 胶囊只挂材质、不设背景色时，
> 真机上胶囊**没有任何背景，只剩文字**——看起来像"沉浸光感没出来"，
> 其实是系统忽略了材质。搜索框同理（`backgroundColor(Transparent) + systemMaterial` 会变成隐形输入框）。
>
> 本项目的落地分工（`core/MaterialUtil.ets`，已在真机验证）：
>
> | 位置 | 组件载体 | 用法 |
> |---|---|---|
> | 内容区**分类/筛选/模式胶囊** | `Toggle({ type: ToggleType.Button, isOn })` + 子 `Text` | `attributeModifier(MaterialUtil.capsuleMaterialModifier(selected))` —— Toggle 属于"仍可全区域生效"的组件类型，能拿到真材质；不支持设备自动回退半透明玻璃 |
> | 内容区**其它芯片**（最近使用、Hero 标签、场景卡） | `Row/Text` | `attributeModifier(MaterialUtil.glassChipModifier(...))`（半透明白 + 0.5vp 描边，确定性样式） |
> | 内容区**搜索框 / 分段容器** | `Search` / `Column` | `backgroundColor($r('app.color.glass_bg'))` + `.border({ width: 0.5, color: $r('app.color.glass_border') })`（或 `glassPanelModifier()`），**不要**只挂材质 |
> | 标题栏按钮 / 底部页签 | `HdsNavDestination` / `HdsTabs` | HDS `systemMaterialEffect`（允许区域，正常生效） |
> | 菜单 / 弹窗 / 半模态 | 弹窗类 | `withSystemMaterial(options)`（允许区域） |
>
> 排查口诀：**组件"完全透明、只剩内容"→ 材质被忽略，先确认它是不是在允许区域/允许组件类型里。**
> `MaterialUtil.logCapability()` 会打一行 `[MATDIAG]`（api26 / hdsTypes / uiSup / state / level）。

普通 ArkUI 组件没有 `systemMaterialEffect` 字段，**用 `attributeModifier(CommonModifier)` 注入 `.systemMaterial(...)`**（仅限上面允许区域）。

```ts
import { CommonModifier } from '@kit.ArkUI';
import { CustomImmersiveStyle, MaterialUtil } from '../core/MaterialUtil';

// 主按钮（强调态）
Button($r('app.string.experience'))
  .buttonStyle(ButtonStyleMode.EMPHASIZED)
  .height(40).layoutWeight(1)
  .attributeModifier(MaterialUtil.getMaterialModifier({
    modifier: new CommonModifier(),
    style: CustomImmersiveStyle.ULTRA_THIN,
    backgroundColor: $r('sys.color.background_emphasize'),
    materialColor:   $r('sys.color.background_emphasize'),
  }));

// 次按钮（普通态）
Button($r('app.string.reading'))
  .buttonStyle(ButtonStyleMode.NORMAL)
  .height(40).layoutWeight(1)
  .attributeModifier(MaterialUtil.getMaterialModifier({
    modifier: new CommonModifier(),
    style: CustomImmersiveStyle.ULTRA_THIN,
    backgroundColor: $r('sys.color.comp_background_tertiary'),
    materialColor:   $r('sys.color.comp_background_tertiary'),
  }));
```

> `backgroundColor` / `materialColor` 都传**资源色**（`sys.color.*` 或 `app.color.*`），深浅色都安全。

工具栏（Modifier 复用）样式片段（仅图标 vs 图标+文字 vs 纵向）见 `view/ToolBarListView.ets`：先 Image 占位铺底，叠加 Button + `backgroundBlurStyle(BlurStyle.BACKGROUND_THIN)` 半透模糊（也是一种"轻量光感"）。

### 4.1 轻量工具栏光感（backgroundBlurStyle 叠底图）

不依赖 API 26 / `systemMaterial`，适合"图片卡片底部铭文栏"、"缩略图工具按钮"等场景：

```ts
// 完整代码：图片铺底 + 按钮磨砂叠加
Stack({ alignContent: Alignment.Bottom }) {
  // 底图
  Image($r('app.media.feature_bg'))
    .width('100%')
    .height(120)
    .objectFit(ImageFit.Cover)
    .borderRadius(14)

  // 铭文栏：负 margin 叠在图片底部 76vp 区域，backgroundBlurStyle 磨砂
  Button('查看详情')
    .width('100%')
    .height(76)
    .margin({ top: -76 })               // 关键：叠在图片底部
    .backgroundColor(Color.Transparent) // 透明背景，让磨砂完全接管
    .backgroundBlurStyle(BlurStyle.BACKGROUND_THIN) // 轻量磨砂（API 10+，全设备可用）
    .borderRadius({ bottomLeft: 14, bottomRight: 14 }) // 与底图圆角对齐
    .fontColor($r('app.color.font_main_color'))
    .fontSize(14)
}
.width('100%')
.clip(true)
```

> 此方案不需要能力探测，**全设备可用**，适合用在 `MaterialUtil.supported() === false` 时的降级场景，也可作为独立轻量效果直接使用。

---

## 5. 弹窗（CustomDialog / Menu）注入材质

`openCustomDialog` / `openMenu` 的 options 走 `MaterialUtil.getMaterialOptions(...)`：

```ts
const ui = this.getUIContext();
ui.getPromptAction().openCustomDialog(
  MaterialUtil.getMaterialOptions<promptAction.CustomDialogOptions>({
    builder: () => { this.alertBuilder(); },
    autoCancel: false,
  }) as promptAction.CustomDialogOptions
).then((id) => { this.dialogId = id; });
```

`openMenu` 同款（见 §2.4）。**不要直接 new ImmersiveMaterial 塞进 options**——用工具函数保证不支持设备静默回退到无材质弹窗（仍可用）。

### 5.1 通用 ImmersiveDialog 封装（强烈推荐）

把"取消/确定"二选一确认弹窗封装到 `core/ImmersiveDialog.ets`：

```ts
import { ComponentContent, UIContext } from '@kit.ArkUI';
import { MaterialUtil } from './MaterialUtil';

@Observed
class ConfirmModel {
  title: string = ''; message: string = ''; cancelText: string = '取消';
  confirmText: string = '确定'; confirmDanger: boolean = false;
  close: () => void = () => {};
  onConfirm?: () => void; onCancel?: () => void;
}

// 重点：必须是顶层 @Builder 函数（不要写在 class 里），才能被 wrapBuilder 包裹
@Builder
function ImmersiveConfirmContent(m: ConfirmModel) {
  Column({ space: 14 }) {
    Text(m.title)/* ... */
    Row({ space: 10 }) {
      Button(m.cancelText).onClick(() => { m.onCancel?.(); m.close(); })/* ... */
      Button(m.confirmText)
        .backgroundColor(m.confirmDanger ? $r('app.color.error_color') : $r('app.color.main_color'))
        .onClick(() => { m.onConfirm?.(); m.close(); })/* ... */
    }
  }.width(300).backgroundColor($r('app.color.stack_app_color')).borderRadius(20)
}

// 弹窗 options 只声明我们用的字段（避开 BaseDialogOptions 是否导出的歧义）
interface DialogBaseOpts {
  alignment?: DialogAlignment; isModal?: boolean; autoCancel?: boolean;
  backgroundBlurStyle?: BlurStyle;
}

export class ImmersiveDialog {
  static showConfirm(ui: UIContext, opts: { title:string; message:string; confirmText?:string; confirmDanger?:boolean; onConfirm?:()=>void; onCancel?:()=>void }): void {
    const model = new ConfirmModel();
    /* ...填字段... */

    const action = ui.getPromptAction();
    // 重点：wrapBuilder + ComponentContent，双参 openCustomDialog
    const node = new ComponentContent<ConfirmModel>(ui, wrapBuilder(ImmersiveConfirmContent), model);
    const dialogOpts: DialogBaseOpts = MaterialUtil.withSystemMaterial<DialogBaseOpts>({
      alignment: DialogAlignment.Center, isModal: true, autoCancel: true,
      backgroundBlurStyle: BlurStyle.COMPONENT_THICK,   // 老设备兜底
    });

    model.close = () => action.closeCustomDialog(node);
    action.openCustomDialog(node, dialogOpts);
  }
}
```

调用：
```ts
ImmersiveDialog.showConfirm(this.getUIContext(), {
  title: '删除会话', message: '确定删除该会话吗？',
  confirmText: '删除', confirmDanger: true,
  onConfirm: () => this.deleteRoom(room),
});
```

#### 踩坑 1：openCustomDialog 两种重载

| 形式 | 签名 | 适用 |
|---|---|---|
| 单参（builder 内嵌） | `openCustomDialog(opts: CustomDialogOptions)` → `Promise<number>` | 只在 `@Component` 内部使用，`builder: () => this.xxBuilder()` 调用**实例 @Builder 方法**才稳 |
| **双参（ComponentContent，推荐）** | `openCustomDialog(node: ComponentContent, opts?: BaseDialogOptions)` | 工具类/静态方法里**唯一稳路径**：`wrapBuilder(顶层@Builder函数)` + `ComponentContent` |

#### 踩坑 2：静态工具方法里 builder 的"observeComponentCreation2" 闪退

**症状**：`TypeError: Cannot read property observeComponentCreation2 of undefined`，发生在 `openCustomDialog` 调用 builder 闭包时。
**根因**：单参形式的 `builder: () => SomeTopLevelBuilder()` —— `@Builder` 闭包在工具类里跨"静态方法 → openCustomDialog 内部 builder slot"传递时，ArkUI 解析不到 build context。
**唯一解**：用 `wrapBuilder(顶层 @Builder 函数)` + `ComponentContent<Model>` + 双参 `openCustomDialog(node, opts)`。

#### 踩坑 3：options 类型选错触发 hvigor 10505001

`MaterialUtil.withSystemMaterial<T>(opts)` 的 `T` 千万别写 `CustomDialogOptions`（它必填 `builder` 字段，与双参形式冲突，hvigor 报 `Property 'builder' is missing`）。直接**写本地小接口** `DialogBaseOpts`（含 alignment/isModal/autoCancel/backgroundBlurStyle 即可），结构匹配兜底；`BaseDialogOptions` 是否在你 SDK 里公开导出不一定，本地接口最稳。

#### 踩坑 4：withSystemMaterial 的泛型不要加约束

`MaterialUtil.withSystemMaterial<T>` 内部用 `const mat = opt as Record<string, Object>; mat['systemMaterial'] = new ImmersiveMaterial(...) as Object` 强转写字段。

**三个禁区（全是 hvigor 真实报错）：**

| 写法 | 报错 | 原因 |
|---|---|---|
| `T & { systemMaterial?: SystemUiMaterial }` | `10605019: arkts-no-intersection-types` | ArkTS 禁止交叉类型 |
| `type X = { systemMaterial?: ... }` | `10605040: arkts-no-obj-literals-as-types` | ArkTS 禁止用对象字面量做类型别名 |
| `const mat: ESObject = opt as ESObject` | 可能触发 `10605151: arkts-limited-esobj` 警告 | ESObject 仅限跨语言互操作场景 |

**正解**：`Record<string, Object>` 强转 + 字符串键写入，ArkTS 编译通过、零警告。

> 比 `AlertDialog.show` 多三件事：① 沉浸光感材质背景；② 老设备自动 `COMPONENT_THICK` 模糊兜底；③ 项目内统一弹窗视觉。**新页面禁止再用 `AlertDialog.show`**，全部走 `ImmersiveDialog`。

---

## 6. 材质档位 / 风格 / 类型 对照速查

### 6.1 `uiMaterial.ImmersiveStyle`（通用组件）

| 枚举 | 厚度 | 典型场景 |
|---|---|---|
| `ULTRA_THIN` | 最薄 | 按钮、胶囊、筛选、轻量浮层 |
| `THIN` | 薄 | 一般卡片背景 |
| `REGULAR` | 中 | 较显眼浮层 |
| `THICK` | 厚 | **菜单、弹窗**（默认） |
| `ULTRA_THICK` | 最厚 | 强模态遮罩 |

### 6.2 `hdsMaterial.MaterialType`（HDS 内置插槽）

| 枚举 | 含义 |
|---|---|
| `ADAPTIVE` | **默认**，按场景/系统自适应（推荐） |
| `IMMERSIVE` | "实心沉浸"，更厚更稳的玻璃感（详情页/工具栏首选） |

### 6.3 `hdsMaterial.MaterialLevel`（沉浸光感档位 ≈ 系统的"强/均衡/弱"）

| 枚举 | 体感 | 设备建议 |
|---|---|---|
| `ADAPTIVE` | **跟随系统**（推荐默认） | 全设备 |
| `EXQUISITE`（强） | 最丰富材质 + 强光感 | 旗舰机；低端勿强开 |
| `GENTLE`（均衡） | 标准平衡 | 中高端 |
| `SMOOTH`（弱） | 性能优先 | 低端 / 长时滚动场景 |

> 把档位做成"设置项"持久化（`AppStorageV2.connect` + `@ObservedV2` + `@Trace`），用户可在「设置 → 沉浸光感」里切。

---

## 7. 内容延伸到底栏下方（"穿透模糊"的关键）

要让"底部 Tab 悬浮在内容上方、内容能透出磨砂"，**内容必须延伸到 Tab 区域下方**：

1. 整页 `.ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])`。
2. `HdsTabs` 设 `barOverlap(true)`。
3. 内容 padding 底部留出 `naviIndicatorHeight + barHeight + extra`，不让信息被 Tab 遮挡。
4. 标题栏区域用 `bindToScrollable([scroller])` 把滚动事件绑过去 → 顶部模糊跟随滚动加深。

### WaterFlow 作为内容容器的完整配方

`WaterFlow` + `WaterFlowSections` 的布局需要精确预留安全区，否则头尾内容会被标题栏/底栏遮挡：

```ts
// WaterFlowSections 精确预留标题栏 + 底栏高度
const section = new WaterFlowSections();
section.splice(0, 0, [{
  itemsCount: items.length,
  crossCount: 2,
  columnsGap: 12,
  rowsGap: 12,
  margin: {
    top: statusBarHeight + 56,        // 状态栏高度 + 标题栏高度（56vp 为 HDS 标准值）
    bottom: naviIndicatorHeight + 64, // 导航条高度 + 底栏高度（64vp 为 HDS Tab 高度）
    left: 12,
    right: 12,
  }
}]);

// WaterFlow.onScrollFrameBegin 作为滚动 hook（注意：不是 Scroll.onScroll）
WaterFlow({ sections: section }) {
  LazyForEach(this.dataSource, (item: ItemData) => {
    FlowItem() { /* item UI */ }
  })
}
.onScrollFrameBegin((offset: number, state: ScrollState) => {
  // 把 offset 传给父页面做底栏联动
  this.onScrollOffset(offset);
  return { offsetRemain: offset };  // 必须返回，否则滚动卡住
})
.nestedScroll({ scrollForward: NestedScrollMode.PARENT_FIRST, scrollBackward: NestedScrollMode.SELF_FIRST })
```

> `onScrollFrameBegin` 与 `Scroll.onScroll` 不同：它在每一帧滚动开始时调用，支持修改 `offsetRemain` 控制实际滚动量，适合做嵌套滚动联动。

### 读避让区高度（一次性读取 + 动态监听）

```ts
import { window } from '@kit.ArkUI';
// 读取一次
const win = await window.getLastWindow(this.context);
const sys = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM);
const nav = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR);
const statusBarHeight = uiContext.px2vp(sys.topRect.height);
const naviIndicatorHeight = uiContext.px2vp(nav.bottomRect.height);

// 动态监听（折叠屏/旋转屏必须加，否则旋转后高度不更新）
win.on('avoidAreaChange', (data: window.AvoidAreaOptions) => {
  if (data.type === window.AvoidAreaType.TYPE_SYSTEM) {
    AppStorage.setOrCreate('statusBarHeight', uiContext.px2vp(data.area.topRect.height));
  }
  if (data.type === window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR) {
    AppStorage.setOrCreate('naviIndicatorHeight', uiContext.px2vp(data.area.bottomRect.height));
  }
});
```

### 高度断点（HeightBreakpoint）— 折叠屏 / 横竖屏适配

除了宽度断点 `WidthBreakpoint`，折叠屏和横竖屏布局还需要**高度断点**：

```ts
import { UIContext } from '@kit.ArkUI';

const uiContext: UIContext = windowStage.getMainWindowSync().getUIContext();
const heightBP = uiContext.getWindowHeightBreakpoint(); // HeightBreakpoint.HEIGHT_SM / MD / LG

// 结合宽高断点判断是否需要动态隐藏底栏
const widthBP = uiContext.getWindowWidthBreakpoint();
const deviceWidth = uiContext.px2vp(windowSize.width);
const deviceHeight = uiContext.px2vp(windowSize.height);
const needDynamicHideBar = shouldEnableDynamicHideBar(widthBP, deviceWidth, deviceHeight); // 见 §3.3
```

---

## 8. 切勿做的事（性能 / 视觉双红线）

| 反模式 | 后果 | 替代 |
|---|---|---|
| 给**列表/网格每个 item** 加 `backgroundBlurStyle` 或 `systemMaterial` | 逐帧 GPU shader → 严重掉帧 | 用纯色填充 / 细描边 / 只在单个长按项上瞬时切换 |
| 整屏长开 `.blur(20)` | 整屏模糊压力极大 | 仅在交互态短暂开（拖拽中），结束立即关 |
| 在低端设备强开 `EXQUISITE` 档 | 卡顿 + 发热 | 默认 `ADAPTIVE`，让系统决定 |
| 业务代码到处 `new uiMaterial.ImmersiveMaterial(...)` | 没有降级，老设备直接缺底 | 全部走 `MaterialUtil`，集中降级 |
| `materialColor`/`backgroundColor` 写字面色 `'#xxx'` | 深色模式破相 | 用 `sys.color.*` 或 `app.color.*` 资源色 |
| 给同一节点既加 `backgroundColor` 又加 `systemMaterial` 不互斥 | 颜色叠加导致材质失效 | 支持沉浸光感时**只挂材质**，不挂背景色；不支持时**只挂背景色** |

---

## 9. 完整页面骨架模板（直接复制改）

> 一套既走 HDS 沉浸光感、又能在不支持设备静默回退的二级页骨架：

```ts
import { AppStorageV2, CommonModifier, LengthMetrics } from '@kit.ArkUI';
import {
  HdsNavDestination, HdsNavigationTitleMode, HideMode,
  ScrollEffectType, hdsMaterial,
} from '@kit.UIDesignKit';
import { MaterialUtil, CustomImmersiveStyle } from '../core/MaterialUtil';

@ComponentV2
struct DemoPage {
  private scroller = new Scroller();

  build() {
    HdsNavDestination() {
      Scroll(this.scroller) { /* 内容 */ }
        .align(Alignment.Top)
        .scrollBar(BarState.Off)
    }
    .titleBar({
      content: { title: { mainTitle: 'Demo' } },
      style: {
        scrollEffectOpts: {
          enableScrollEffect: true,
          scrollEffectType: ScrollEffectType.GRADIENT_BLUR,
          // 仅模糊顶部 56vp，避免整屏渐变
          blurEffectiveEndOffset: LengthMetrics.vp(56),
        },
        systemMaterialEffect: {
          materialType:  hdsMaterial.MaterialType.ADAPTIVE,
          materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE,
        },
      },
      avoidLayoutSafeArea: false,
      enableComponentSafeArea: false,
    })
    .titleMode(HdsNavigationTitleMode.MINI)
    .dynamicHideTitleBar({ hideTitleArea: true, hideStatusBar: true, mode: HideMode.SCROLL_UP_TO })
    .bindToScrollable([this.scroller])
    .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
  }
}
```

---

## 10. 速查 Cheat Sheet

```text
能力探测           deviceInfo.apiAvailable('26.0.0') && hdsMaterial.getSystemMaterialTypes().length > 0
通用材质           new uiMaterial.ImmersiveMaterial({ style: ULTRA_THIN, interactive: true, lightEffect: { color: undefined } })
挂到组件           .attributeModifier(new CommonModifier().systemMaterial(material))
HDS 标题栏         titleBar({ style: { scrollEffectOpts: { type: GRADIENT_BLUR }, systemMaterialEffect: { materialType: ADAPTIVE, materialLevel: ADAPTIVE } } })
模糊偏移动态值     blurEffectiveEndOffset: LengthMetrics.vp(statusBarHeight + 56)
滚动联动模糊       .bindToScrollable([scroller])
HDS 底栏           HdsTabs(...).barFloatingStyle({ adaptToHandedness: true, systemMaterialEffect: { ... }, miniBar: { ... } })
切档位             hdsMaterial.MaterialLevel.{EXQUISITE | GENTLE | SMOOTH | ADAPTIVE}
菜单/弹窗          promptAction.openMenu/openCustomDialog( MaterialUtil.getMaterialOptions(opt) )
逐点禁用材质       getMaterialModifier({ ..., canUseUIMaterial: false })（调试/降级专用）
降级               api < 26 / getSystemMaterialTypes() 空 → 仅 backgroundBlurStyle + backgroundColor
轻量磨砂           Button().margin({ top: -76 }).backgroundBlurStyle(BlurStyle.BACKGROUND_THIN)（叠底图，全设备）
避让区动态监听     window.on('avoidAreaChange', callback)（折叠屏旋转时更新）
高度断点           UIContext.getWindowHeightBreakpoint() → HeightBreakpoint
WaterFlow hook     onScrollFrameBegin((offset, state) => { ...; return { offsetRemain: offset }; })
needDynamicHideBar aspectRatio > 9/10.8（sm横屏）/ 9/7.2（md横屏）才开启
avoidLayoutSafeArea false = 正常避让；true = 标题栏延伸进状态栏（嵌套 HdsNavigation 时用）
backIcon.action    titleBar.content.backIcon.action = () => { 自定义返回逻辑 }
低端机             默认 ADAPTIVE 档；EXQUISITE 仅旗舰
反模式             列表每项加 blur / 整屏 .blur(20) / 字面色 / 给 canUseUIMaterial 不加则无法单点禁用
```

---

## 11. TL;DR

1. **写一次 `MaterialUtil`**，含 `canUseUIMaterial` 字段支持逐点禁用，包能力探测 + 通用组件 modifier + 弹窗/菜单 options 注入 + 自动降级。
2. **标题栏一律 HdsNavigation/HdsNavDestination** + `titleBar.style.systemMaterialEffect` + `scrollEffectOpts.GRADIENT_BLUR` + `bindToScrollable(scroller)` + `blurEffectiveEndOffset: LengthMetrics.vp(statusBarHeight + 56)`；详情页用 `IMMERSIVE`，列表页用 `ADAPTIVE`；`avoidLayoutSafeArea: true` 仅嵌套场景用。
3. **底部 Tab 一律 HdsTabs** + `barOverlap(true)` + `barFloatingStyle.systemMaterialEffect` + `adaptToHandedness:true`；需要时再叠 `miniBar` 与 `applyHide/ShowAnimation`；`needDynamicHideBar` 通过宽高比判断决定是否启用动态隐藏。
4. **按钮/卡片**用 `attributeModifier(MaterialUtil.getMaterialModifier(...))`；不依赖 API 26 的轻量磨砂用 `backgroundBlurStyle(BACKGROUND_THIN)` 叠底图。
5. **菜单/弹窗** options 过 `MaterialUtil.getMaterialOptions(...)`。
6. **档位** `hdsMaterial.MaterialLevel` 用 `ADAPTIVE` 兜底；开关挂用户设置。
7. **避让区动态监听** `window.on('avoidAreaChange')` + `HeightBreakpoint` 处理折叠屏旋转场景。
8. **WaterFlow 内容区**用 `WaterFlowSections.margin` 精确预留标题栏和底栏高度，滚动 hook 用 `onScrollFrameBegin` 而非 `onScroll`。
9. **资源色 + clip(true) + ignoreLayoutSafeArea + barBottomMargin = naviIndicatorHeight**：让"光感真的穿透"。
10. **闭源 Kit 的 "Cannot find module" 是 IDE 误报，以 hvigor / 真机为准**。

---

## 边界与延伸阅读

### 何时不加载

- 只要 TabBar 背景模糊、不涉及 HDS 材质体系 → 直接用 `backgroundBlurStyle`，见 `references/dark-mode-and-compat.md`。
- 深色模式三态切换（`setColorMode` + `ConfigurationConstant`）、输入法沉浸（`KeyboardAvoidMode`）→ 见 `references/dark-mode-and-compat.md`。
- 页面整体导航框架（Tabs + Navigation 二级路由）→ 用 `harmonyos-arkui-app-architecture`。
- 单页面骨架生成（标题栏占位、宽度约束、入场动效）→ 用 `harmonyos-page-architecture`。
- 智感握姿跟手（`adaptToHandedness` 的完整握姿方案）→ 用 `harmonyos-smart-reach`。

### 参考

- HDS 系统材质 API：https://developer.huawei.com/consumer/cn/doc/harmonyos-references/ui-design-hdsmaterial
- 深色模式 / TabBar 模糊 / 输入法沉浸 → `references/dark-mode-and-compat.md`

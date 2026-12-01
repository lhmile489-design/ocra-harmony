# UI Design Kit（HDS）组件与视效速查

> 来源：华为官方《UI Design Kit（UI设计套件）》ArkTS 组件与 ArkTS API 文档（feature-20260402）。
> 全部组件/接口 **仅 Stage 模型可用**，统一从 `@kit.UIDesignKit` 导入。多数自 **6.0.0(20)** 起，部分更早。
> HDS（HarmonyOS Design System）组件提供与系统一致的多端视觉样式（标题栏/列表/页签/侧边栏的模糊、材质、分割线），用于"系统级观感"的场景；与自绘组件互补。

---

## 一、能力总览与版本

| 模块/组件 | 类型 | 起始版本 | 作用 |
|---|---|---|---|
| `hdsEffect` | API | 6.0.0(20) | 点光源、按压光效、shader 流光视效 |
| `hdsMaterial` | API | 6.1.0(23) | 系统材质（沉浸式/自适应），支持卡片 |
| `hdsDrawable` | API | 5.0.0(12) | 分层/单层图标合成、剪切、描边 → PixelMap（支持元服务） |
| `symbolRegister` | API | 5.1.1(19) | 注册自定义 Symbol 图标 + 动效资源 |
| `HdsActionBar` | @ComponentV2 | 6.0.0(20) | 主按钮可展开/收起的操作按钮组 + 背板模糊 |
| `HdsTabs` | 容器组件 | 6.0.0(20) | 页签容器，含分割线/模糊/侧边半屏样式 |
| `HdsNavigation`/`HdsNavDestination` | 容器组件 | 5.1.0(18) | 导航容器 + 子页根容器，标题栏随滚动动态模糊 |
| `HdsListItemCard` | 组件 | 6.0.0(20) | 统一的多端系统列表项卡片 |
| `HdsListItem` | @Component | 6.0.0(20) | 列表项（滑动操作/菜单/选中） |
| `HdsSnackBar` | 类 | 6.0.0(20) | 非模态简短通知弹窗 |
| `HdsSideMenu` | @ComponentV2 | 6.0.0(20) | 侧边主菜单 |
| `HdsSideBar` | @ComponentV2 | 6.0.0(20) | 侧边栏 + 内容区分栏容器 |
| `HdsVisualComponent` | 组件 | — | 视效场景组件（配合 hdsEffect） |
| `MultiWindowEntryInAPP` | 组件 | — | 单应用多窗口并行场景入口 |

> **设备差异**：`hdsEffect`、`HdsTabs` 等多数 HDS 视效/组件 **在 TV 上无效果**（不报错，但不显示效果）。落地前按设备类型降级。

---

## 二、hdsEffect — 组件拓展视效

链式构建：`new HdsEffectBuilder().xxx(...).buildEffect()`，结果赋给组件 `.visualEffect(...)`。

### 1. 点光源 pointLight
单个组件最多受 12 个光源照亮。支持组件：**Button、Toggle、Row、Column、Image、Flex、Stack、Select、Menu、MenuItem**。
> ️ 光源位置固定在组件正中心、不随位移变化，**不建议在滚动容器中使用**。受光组件若设了 border 颜色/宽度会覆盖点光源效果。

```typescript
import { hdsEffect } from '@kit.UIDesignKit';
// 发光按钮（按下变亮）
Button('lightSource')
  .visualEffect(new hdsEffect.HdsEffectBuilder()
    .pointLight({
      sourceType: this.lightSourceType,                          // NONE / SOFT / BRIGHT
      illuminatedType: hdsEffect.PointLightIlluminatedType.BORDER // NONE/BORDER/CONTENT/BORDER_CONTENT/DEFAULT_FEATHERING_BORDER
    })
    .buildEffect())
  .onTouch((e: TouchEvent) => {
    this.lightSourceType = e.type === TouchType.Down
      ? hdsEffect.PointLightSourceType.BRIGHT : hdsEffect.PointLightSourceType.NONE;
  })
```
- `PointLightOptions`：`color`（默认白）、`intensity`(0~1)、`height`、`bloom`(0~1 泛光)。`sourceType` 优先级高于 `options`。

### 2. 按压光效 pressShadow（仅 Button）
`PressShadowType`：`NONE` / `BLEND_GRADIENT`（椭圆径向白渐变）/ `BLEND_WHITE`（15% 白）。
```typescript
Button('BLEND_WHITE', { stateEffect: false })
  .visualEffect(new hdsEffect.HdsEffectBuilder().pressShadow(this.state).buildEffect())
  .onTouch((e) => { this.state = e.type === TouchType.Down
    ? hdsEffect.PressShadowType.BLEND_WHITE : hdsEffect.PressShadowType.NONE; })
```

### 3. Shader 流光 shaderEffect
`EffectType`：`DUAL_EDGE_FLOW_LIGHT`（双边边缘流光）/ `UV_BACKGROUND_FLOW_LIGHT`（UV 背景流光）。
```typescript
@State controller: hdsEffect.ShaderEffectController = new hdsEffect.ShaderEffectController();
// ...
Stack() {}
  .visualEffect(new hdsEffect.HdsEffectBuilder()
    .shaderEffect({
      effectType: hdsEffect.EffectType.DUAL_EDGE_FLOW_LIGHT,
      animation: { duration: 4000, iterations: -1, autoPlay: true,    // iterations: -1 = 循环
                   onFinish: () => {} },
      controller: this.controller,
      params: {
        firstEdgeFlowLight:  { startPos: 0,   endPos: 1.0, color: '#1AD0F1' },
        secondEdgeFlowLight: { startPos: 0.5, endPos: 1.5, color: '#FFA4E5' }
      }
    })
    .buildEffect())
  .width(200).height(200).borderRadius('50%').clip(true)
```
- `ShaderEffectController`：`play()`/`pause()`/`resume()`/`reverse()`/`stop()`/`setEffectParams(params)` 运行时控制。
- `AnimationParams`：`duration`(ms,默认1000)、`iterations`(-1循环,默认1)、`curve`、`delay`、`autoPlay`(默认true)、`onFinish`、`expectedFrameRateRange`(15/30/60 FPS)。
- 流光位置：以容器上边缘中点为起点，逆时针为正，取值为弧长/周长比值。

---

## 三、hdsMaterial — 系统材质（6.1.0/23，支持卡片）

```typescript
import { hdsMaterial } from '@kit.UIDesignKit';
import { BusinessError } from '@kit.BasicServicesKit';
try {
  let types: Array<hdsMaterial.MaterialType> = hdsMaterial.getSystemMaterialTypes();
} catch (err) {
  console.error(`code: ${(err as BusinessError).code}`);
}
```
- `MaterialType`：`NONE=0` / `ADAPTIVE=100`（自适应，默认沉浸式）/ `IMMERSIVE=101`（沉浸式新材质）。
- `MaterialLevel`：`EXQUISITE=0`（精美，最耗性能）/ `GENTLE=1`（轻柔）/ `SMOOTH=2`（流畅，最省）/ `ADAPTIVE=10`（系统按设备算力自适应）。
- **降级策略（重要）**：
  1. **首选 `ADAPTIVE`**：系统按设备算力动态调整，性能/效果最佳平衡。
  2. 若不用自适应：先 `getSystemMaterialTypes()` 查询 → 支持 `IMMERSIVE` 则用 `EXQUISITE`/`GENTLE`；不支持则用 `SMOOTH`，避免卡顿/发热。

---

## 四、hdsDrawable — 图标合成（5.0.0/12，支持元服务）

把分层/单层图标做前后景合成、剪切、缩放、描边，输出正方形 `PixelMap`（`size` 单位 vp，含描边区）。

```typescript
import { LayeredDrawableDescriptor } from '@kit.ArkUI';
import { hdsDrawable } from '@kit.UIDesignKit';
import { common } from '@kit.AbilityKit';
// 在组件内取 context（确保是 UIAbilityContext）
let resMgr = (this.getUIContext().getHostContext() as common.UIAbilityContext)?.resourceManager;
let ldd = resMgr.getDrawableDescriptor($r('app.media.drawable').id) as LayeredDrawableDescriptor;
// 单图标
let icon = hdsDrawable.getHdsLayeredIcon(bundleName, ldd, 48, true /*hasBorder*/);
// 异步：getHdsLayeredIconAsync(...).then(...)
// 批量：getHdsLayeredIcons(icons, { size: 48, hasBorder: true, parallelNumber: 4 /*默认4,最大10*/ })
```
- 单层图标用 `getHdsIcon(bundleName, pixelMap, size, mask, hasBorder)`（需传 mask 蒙版剪切）。
- 判断是否分层图标：看 Symbol json 的 `layered-image` 是否含 `background`/`foreground`。
- 在线主题场景不支持描边。

---

## 五、symbolRegister — 自定义 Symbol（5.1.1/19）

在 `aboutToAppear` 注册 `rawfile` 下的 ttf + json，之后可像系统 Symbol 一样用 `SymbolGlyph`。
```typescript
import { symbolRegister } from '@kit.UIDesignKit';
aboutToAppear(): void {
  try {
    let ok = symbolRegister.registerSymbol(
      $rawfile('symbol/symbol_register.ttf'), $rawfile('symbol/symbol_register.json'));
  } catch (e) { /* 401 参数 / 801 设备 / 1012600002 超大 / 1012600003 内容错误 */ }
}
// build 中：SymbolGlyph($r('app.string.symbol_custom_phone_fill_1'))
```

---

## 六、HDS 组件用法要点

### HdsActionBar（@ComponentV2，6.0.0/20）
有主按钮则支持展开/收起动效，含主按钮 + 起始/末尾按钮组 + 背板模糊。
```typescript
import { HdsActionBar, ActionBarButton, ActionBarStyle } from '@kit.UIDesignKit';
HdsActionBar({
  primaryButton: new ActionBarButton({ baseIcon: $r('...'), altIcon: $r('...'), onClick: () => {} }),
  startButtons: [/* ActionBarButton */], endButtons: [/* ActionBarButton */],
  actionBarStyle: this.style,
  isExpand: this.isExpand, $isExpand: (v: boolean) => { this.isExpand = v; },
  blurStrategy: BlurStrategy.ADAPTIVE   // 默认自适应模糊
})
```
- 自定义主按钮用 `primaryButtonBuilder`（@BuilderParam，优先级高于 `primaryButton`）+ `primaryButtonBuilderWidth`。
- `ActionBarButton`（@ObservedV2）：`baseIcon`/`altIcon`（主按钮切换图标）、`onClick`、`iconFillColor`/`iconSize`、`hoverTips`、`accessibilityText/Description/Level`、`buttonModifier` 等。

### HdsTabs（容器，6.0.0/20）
作为 Page 根容器，子组件为 `TabContent`，提供分割线/模糊/侧边半屏样式。
```typescript
// 6.0.1(21)及之前需手动 import HdsTabsAttribute；6.0.2(22)起自动导入
import { HdsTabs, HdsTabsController } from '@kit.UIDesignKit';
HdsTabs({ /* HdsTabsOptions */ }) {
  TabContent() { /* ... */ }
}
```

### HdsNavigation + HdsNavDestination（5.1.0/18）
`HdsNavDestination` 作为 `HdsNavigation` 目的页根容器，标题栏支持随内容滚动的动态模糊。
```typescript
import { HdsNavDestination } from '@kit.UIDesignKit';  // 6.0.2(22)起 Attribute 自动导入
HdsNavDestination() { /* 子内容，支持 if/ForEach/LazyForEach */ }
  .titleBar({ /* HdsNavigationTitleBarOptions：返回区/标题/菜单/背板 */ })
  // 6.0.0(20)+ 推荐 .bindToScrollable / .bindToNestedScrollable 绑定可滚动容器，获得滚动动态模糊与标题栏动态显隐
```
- 生命周期：`onWillShow`/`onShown`/`onHidden`/`onWillDisappear`。
- ️ 不要设 `zIndex` 或位置/大小等布局属性，会覆盖系统层级导致显示异常。单独使用（不配 HdsNavigation）则退化为普通容器，无路由能力。

### HdsListItemCard / HdsListItem（6.0.0/20）
统一多端系统列表样式。
```typescript
import { HdsListItemCard } from '@kit.UIDesignKit';
HdsListItemCard({ /* HdsListItemCardOptions: cardWidth/cardHeight/cardBackgroundColor/onClick/enable/cardId... */ })
```
- ️ 用 `HdsListItemCardOptions` 设属性，**不要用通用属性**（padding/margin/border/scale 会与内置属性冲突，导致布局异常）。
- `HdsListItem`（@Component）：`customItemBuilder`、`hdsListItemCard`、`swipeActionOptions`（滑动操作）、`menuStyle`/`menuBuilder`（菜单）、`isSelected`。

### HdsSnackBar（类，6.0.0/20）
非模态简短通知，含图标区/内容区/操作区。
```typescript
import { HdsSnackBar } from '@kit.UIDesignKit';
let snackBar = new HdsSnackBar(this.getUIContext());
snackBar.show(iconOptions, messageOptions, operationOptions, styleOptions /* 可选 */);
```

### HdsSideMenu / HdsSideBar（@ComponentV2，6.0.0/20）
- `HdsSideMenu({ items: HdsSideMenuMainItem[], selectedIndex, $selectedIndex, maxItemTextLines })`：侧边主菜单。
- `HdsSideBar({ sideBarPanelBuilder, contentPanelBuilder, isShowSideBar, $isShowSideBar, isSideBarBlur, autoHide, sideBarPosition, ... })`：侧边栏 + 内容区分栏，支持模糊/自动隐藏。

### HdsVisualComponent / MultiWindowEntryInAPP
- `HdsVisualComponent`：配合 `HdsSceneController`/`HdsSceneType` + `hdsEffect` 做视效场景。
- `MultiWindowEntryInAPP(params)`：单应用多窗口并行场景入口。

---

## 七、HdsTabs 属性 / 控制器详解（高频）

`HdsTabs(options?: HdsTabsOptions)` 继承标准 `Tabs`，子组件为 `TabContent`。`HdsTabsOptions.controller: HdsTabsController`。

### 通用布局属性（同标准 Tabs）
`vertical(boolean)`（纵/横，默认 false）、`barPosition(BarPosition.Start/End)`、`scrollable(boolean)`、`barWidth(Length)`、`barHeight(Length)`、`barMode(...)`、`barOverlap(boolean)`、`barBackgroundColor`、`animationDuration`、`cachedMaxCount(count, mode)`（6.1.0/23，子组件最大缓存数+缓存模式，默认缓存全部不释放）。

### HDS 专属属性（相对标准 Tabs 的增强）

| 属性 | 起始 | 作用 |
|---|---|---|
| `divider(Optional<HdsDividerStyle>)` | 6.0.0/20 | TabBar 与 TabContent 间分割线：`mode` 可设 `DividerMode.VISIBLE`(常显)/`NONE`(常隐)/`FOLLOW_SCROLL`(跟手渐变显隐)；`style` 设 color/strokeWidth/startMargin/endMargin。**依赖** barPosition=End、vertical=false；跟手效果需控制器 `bindScroller` 绑定 List 滚动控制器 |
| `barBackgroundBlurStyle(BlurStyle, options?)` | 6.0.0/20 | TabBar 背景与内容间模糊（封装模糊半径/蒙版色/透明度/饱和度/亮度） |
| `barBackgroundEffect(BackgroundEffectOptions)` | 6.0.0/20 | TabBar 背景模糊半径/亮度/饱和度/颜色等细粒度设置 |
| `barBackgroundStyle(Optional<HdsTabsBackgroundStyle>)` | 6.0.0/20 | **渐变模糊**：设 `maskColor`+`maskHeight`。依赖 barPosition=End、vertical=false、barOverlap=true，并把 `barBackgroundBlurStyle` 设为 `BlurStyle.NONE` |
| `blurStrategy(BlurStrategy)` | 6.0.0/20 | 页签栏模糊生效策略，默认 `BlurStrategy.ADAPTIVE` |
| `barMode(ExtendBarMode.HALF_SCREEN_FIXED)` | 6.0.0/20 | **页签半屏居中对齐**：页签总高占 Tabs 高度 1/4 均分、居中。依赖 vertical=true + BottomTabBarStyle |
| `barFloatingStyle(Optional<HdsTabsFloatingStyle>)` | 6.1.0/23 | 页签栏**悬浮样式**：`barWidth`(分档宽度)/`barSideMargin`/`barBottomMargin`/`gradientMask`(背板蒙层)/`miniBar`(迷你栏) |

### HdsTabsController（继承 TabsController）
- `bindScroller(index, scroller, parentScroller?)` / `unbindScroller(scroller)`：把页签内容区的滚动组件绑定到控制器（分割线跟手、滚动联动必需）。在 `aboutToAppear` 绑定、`aboutToDisappear` 解绑。
- `applyMiniBarStyle(HdsBarStyle)` / `applyHideAnimation(HdsAnimationMode)` / `applyShowAnimation(HdsAnimationMode)`（6.1.0/23）：迷你栏/页签栏显隐动效。

### 事件
`onChange`、`onAnimationStart`、`onContentWillChange`、`onTabBarClick`、`onSelected`、`onUnselected`。

### 出血效果
用 `bleedIconStyle(() => { ... })` 包裹 `TabContent().tabBar(...)` 的 @Builder，实现图标出血。

```typescript
import { HdsTabs, HdsTabsController, DividerMode } from '@kit.UIDesignKit';
// 控制器 + 跟手分割线
private controller: HdsTabsController = new HdsTabsController();
private listScroller0: ListScroller = new ListScroller();
aboutToAppear(): void { this.controller.bindScroller(0, this.listScroller0); }
aboutToDisappear(): void { this.controller.unbindScroller(this.listScroller0); }
// build:
HdsTabs({ controller: this.controller }) {
  TabContent() { /* List({ scroller: this.listScroller0 }) */ }
    .tabBar({ icon: $r('app.media.startIcon'), text: '页签1' })
}
.barOverlap(true).barPosition(BarPosition.End).vertical(false)
.divider({ mode: DividerMode.FOLLOW_SCROLL, style: { color: Color.Black, strokeWidth: 1, startMargin: 0, endMargin: 0 } })
```

---

## 八、HdsListItemCard 属性详解（高频）

`HdsListItemCard(options: HdsListItemCardOptions)`，通常作为 `List` 的 `ListItem` 子项。**只用 Options 配置**，不要叠加通用属性（padding/margin/border/scale/borderRadius 等会冲突）。

### HdsListItemCardOptions（三区结构 A/B/C）

| 字段 | 类型 | 说明 |
|---|---|---|
| `prefixItem` | PrefixItem | **A 区（左侧）**：图标/图片/徽标/开关/按钮等 |
| `textItem` | TextItemOptions | **B 区（中间）**：`primaryText`/`secondaryText`/`description`，每个含 `text` + 可选 `modifier`(TextModifier) |
| `suffixItem` | SuffixItem | **C 区（右侧）**：文本/箭头/单选/复选/开关/徽标/Select/加载等 |
| `onClick` | OnClickCallback | 列表项点击回调 |
| `cardWidth`/`cardHeight` | Dimension | 宽/高（**不支持百分比**） |
| `cardBackgroundColor` | ResourceColor | 背景色 |
| `cardBorderRadius` / `hoverBorderRadius` | Dimension | 圆角 / 悬浮态圆角 |
| `cardPrefixMargin` / `cardSuffixMargin` | Dimension | 距屏幕左/右边距 |
| `enable` | boolean | 是否启用（默认 true） |
| `cardId` | string | 列表项 Id |
| `accessibilityOptions` | AccessibilityOptions | 无障碍播报选项 |

### A 区（Prefix）可选组件
`PrefixImage`（图片，含 ImageModifier）、`PrefixIcon`（图标，`iconSize: IconSize.SYSTEM_ICON`，`iconValue` 支持 `image`/`symbol`）、`PrefixBadge`、`PrefixSwitch`、`PrefixToggleButton`、`PrefixButton`、`PrefixCustomBuilder`（自定义）。

### C 区（Suffix）可选组件
`SuffixText`、`SuffixImage`、`SuffixLoadingProgress`、`SuffixRadio`、`SuffixCheckbox`、`SuffixSwitch`、`SuffixArrow`、`SuffixBadge`、`SuffixButton`、`SuffixIcon`、`SuffixSubIcon`、`SuffixSelect`、`SuffixToggleButton`、`SuffixBadgeAndArrow`、`SuffixTextAndArrow`、`SuffixArrowIconText`、`SuffixCustomBuilder`。多带 `onClick`/`onChange`/`onSelect` 回调。

```typescript
import { HdsListItemCard, IconSize, PrefixIcon, SuffixSwitch } from '@kit.UIDesignKit';
List() {
  ListItem() {
    HdsListItemCard({
      prefixItem: new PrefixIcon({ iconSize: IconSize.SYSTEM_ICON, iconValue: { image: $r('app.media.startIcon') } }),
      textItem: {
        primaryText:   { text: 'Primary Text' },
        secondaryText: { text: 'Secondary Text' },
        description:   { text: 'Description Text' }
      },
      suffixItem: new SuffixSwitch({ isCheck: false, selectColor: Color.Orange,
        onChange: (v: boolean) => { /* ... */ } }),
      onClick: () => { /* ... */ }
    })
  }
}
```

> 无障碍（6.1.0/23）：若未定义 `accessibilityOptions`/`onClick` 且 A、C 区仅一个可点击事件，焦点默认组合聚焦播报。

---

## 九、其余组件 API 详解

### HdsNavDestination 属性 / 方法（5.1.0/18，配合 HdsNavigation）
作为 `HdsNavigation` 目的页根容器，子组件支持 if/ForEach/LazyForEach。

| 属性/方法 | 说明 |
|---|---|
| `titleBar(options?: HdsNavigationTitleBarOptions)` | 标题栏（返回图标/标题/菜单/背板）。标题超长：无副标题先缩小再换行(2行)最后"…"截断；有副标题先缩小后"…"截断 |
| `hideTitleBar(hide, animated?)` | 隐藏标题栏，可带动画 |
| `hideBackButton(value)` | 隐藏返回键 |
| `mode(NavDestinationMode)` | 类型（默认 STANDARD），不支持动态改 |
| `toolbarConfiguration(Array<ToolbarItem>｜CustomBuilder, options?)` | 底部工具栏；最多 5 图标，多余进"更多"；Stack 模式推荐 CustomBuilder + ToolBar 组件 |
| `hideToolBar(hide, animated?)` | 隐藏工具栏 |
| `ignoreLayoutSafeArea(types?, edges?)` | 扩展到非安全区（默认 SYSTEM + TOP/BOTTOM） |
| `systemBarStyle(originalStyle, scrollEffectStyle)` | 显示本页时系统状态栏样式（初始/滚动生效后），须配合 HdsNavigation |
| `recoverable(Optional<boolean>)` | 进程异常退出冷启动时是否可自动恢复该页（默认 false） |
| `dynamicHideTitleBar(DynamicHideParams)` | 标题栏随内容区动态显隐，推荐配 `bindToScrollable`/`bindToNestedScrollable` |
| `bindToScrollable` / `bindToNestedScrollable`（6.0.0/20+） | 绑定可滚动/嵌套滚动容器，获得滚动动态模糊 + 标题栏动态显隐的更优体验 |

> ️ 不设 `zIndex`/位置/大小等布局属性（会覆盖系统层级致显示异常）；单独使用（无 HdsNavigation）退化为普通容器无路由能力。

### HdsSnackBar 选项详解（6.0.0/20）
`new HdsSnackBar(uiContext)` → `show(icon, message, operation, style?)` / `dismiss()`。

- **SnackBarIconOptions**：`icon`(ResourceStr,支持 Symbol/Image)、`iconType`(SMALL/NORMAL)、`iconModifier`/`iconSymbolModifier`。
- **SnackBarMessageOptions**：`title`/`titleColor`、`content`/`contentColor`。
- **SnackBarOperationOptions**：`operationType`（见下）、`content`/`contentColor`、`onContentClick`、`onCloseButtonClick`、`onArrowClick`、`arrowColor[]`、`highlightBackBoardColor`、各 `*AccessibilityText/Description`、走焦 `textButtonId`/`cancelButtonId`/`arrowButtonId`。
- **SnackBarOperationType**：`TEXT_ONLY`(0) / `CLOSE_BUTTON_ONLY`(1) / `TEXT_WITH_ARROW`(2) / `TEXT_WITH_CLOSE`(3) / `HIGHLIGHT_TEXT_WITH_CLOSE`(4)。
- **SnackBarStyleOptions**：`width`、`backgroundColor`、`backgroundBlurStyle`、`duration`(默认 5000ms，≤0 则常驻不消失)、`keyboardUp/DownAvoidHeight`、`nextFocusId`、`theme`/`themeColorMode`、`pressBackCallback`(左滑返回)、`blurStrategy`(默认 ADAPTIVE)、`isHeightAdaptive`(6.1.0/23,背板高度随文本自适应)。

```typescript
import { HdsSnackBar, SnackBarOperationType } from '@kit.UIDesignKit';
let bar = new HdsSnackBar(this.getUIContext());
bar.show(
  { icon: $r('sys.symbol.checkmark_circle') },
  { title: '已保存', content: '保存到本地相册' },
  { operationType: SnackBarOperationType.TEXT_WITH_CLOSE, content: '查看', textButtonId: 'snackBtn' },
  { duration: -1, nextFocusId: 'button' }   // duration:-1 常驻
);
```

### HdsSideBar 参数详解（@ComponentV2，6.0.0/20）
分栏容器，侧边栏可显隐。**必填** `sideBarPanelBuilder` + `contentPanelBuilder`（@Require @BuilderParam）。

| 参数 | 默认 | 说明 |
|---|---|---|
| `isShowSideBar` + `$isShowSideBar` | true | 是否显示侧边栏 + 点击控制按钮回调 |
| `contentAreaMask` | true | 悬浮显示时内容区是否加蒙层 |
| `minSideBarWidth`/`maxSideBarWidth`/`sideBarWidth` | 200/280/240vp | 侧边栏最小/最大/默认宽 |
| `minContentWidth` | 360vp | 内容区最小宽 |
| `sideBarColor`/`contentColor` | Transparent | 背景色 |
| `autoHide` | true | 拖拽到小于最小宽后自动隐藏 |
| `isSideBarBlur` | true | 窗口获焦时侧边栏模糊 |
| `sideBarPosition` | Start | 侧边栏位置（左/右） |
| `sideBarContainerType` | AUTO | 嵌入式 / 悬浮式 |
| `scaleContentEnabled`(6.1.0/23) | true | 展开时内容区缩放(true)或平移(false) |
| `swipeEnabled`(6.1.0/23) | false | 抽屉是否跟手滑动（仅平移场景 scaleContentEnabled=false 生效） |
| `onChange` | — | 显隐切换回调 |

### HdsSideMenu（@ComponentV2，6.0.0/20）
`HdsSideMenu({ items: HdsSideMenuMainItem[], selectedIndex, $selectedIndex, maxItemTextLines? })`，常嵌在 `HdsSideBar` 的 `sideBarPanelBuilder` 内。
- `HdsSideMenuMainItem(param: HdsSideMenuMainItemParam)`：`symbol`(SymbolGlyphModifier)、`label` 等；方法 `getSideMenuSubItem()`、`updateBadge(HdsSideMenuBadgeParam)`。支持二级菜单 `HdsSideMenuSubItem`。

```typescript
import { HdsSideMenu, HdsSideMenuMainItem } from '@kit.UIDesignKit';
import { SymbolGlyphModifier } from '@kit.ArkUI';
private items: HdsSideMenuMainItem[] = [
  new HdsSideMenuMainItem({ symbol: new SymbolGlyphModifier($r('sys.symbol.doc_plaintext')), label: '全部备忘' }),
  new HdsSideMenuMainItem({ symbol: new SymbolGlyphModifier($r('sys.symbol.star')), label: '收藏' })
];
HdsSideMenu({ items: this.items, selectedIndex: this.selectedIndex,
  $selectedIndex: (i: number) => { this.selectedIndex = i; } })
```

### HdsListItem 滑动操作 / 菜单（@Component，6.0.0/20）
`HdsListItem({ customItemBuilder?, hdsListItemCard?, swipeActionOptions?, listItemModifier?, menuStyle?, menuBuilder?, isSelected? })`。`customItemBuilder` 优先于 `hdsListItemCard`。
- **HdsSwipeActionOptions**：`icons: SwipeIconConfigurations[]`（最多 3 个非删除按钮，每个含 `icon`(symbol/image)、`backgroundColor`、`onAction`、`iconOptions`）、`deleteIconOptions`（`backgroundColor`/`iconColor`/`onAction`）、`fullDeleteOptions`（`isFullDelete` 默认 false、`onFullDeleteAction`，滑动超过组件大小自动删除）、`deleteTriggerType`(6.1.0/23)、`onStateChange`(6.1.0/23)。
- `menuBuilder` + `menuStyle`（6.1.0/23 预览菜单）、`isSelected`（6.1.0/23 选中态，需 listItemModifier 的 selectable 不为 false）。

```typescript
HdsListItem({
  hdsListItemCard: { textItem: { primaryText: { text: 'Primary Text' } } },
  swipeActionOptions: {
    icons: [{ icon: new SymbolGlyphModifier($r('sys.symbol.share')), backgroundColor: Color.Green,
              onAction: () => {} }],
    deleteIconOptions: { backgroundColor: Color.Red, onAction: () => {} },
    fullDeleteOptions: { isFullDelete: true, onFullDeleteAction: () => { this.dataSource.deleteItem(item); } }
  }
})
```

### HdsActionBar 样式（ActionBarStyle，@ObservedV2）
`new ActionBarStyle({ ... })`：`startSpace`/`endSpace`（按钮到背板边距）、`enabled`（整体启用，false 则全禁用）、`isHorizontal`（水平/竖直，默认 true）、`isPrimaryIconChanged`（主按钮显示 altIcon 还是 baseIcon）、`margin`(6.1.0/23 上下边距)。

```typescript
HdsActionBar({
  startButtons: [new ActionBarButton({ baseIcon: $r('sys.symbol.stopwatch_fill') })],
  endButtons:   [new ActionBarButton({ baseIcon: $r('sys.symbol.mic_fill') })],
  primaryButton: new ActionBarButton({ baseIcon: $r('sys.symbol.plus'), altIcon: $r('sys.symbol.play_fill'),
    onClick: () => { this.isExpand = !this.isExpand; this.isPrimaryIconChanged = !this.isPrimaryIconChanged; } }),
  actionBarStyle: new ActionBarStyle({ isPrimaryIconChanged: this.isPrimaryIconChanged }),
  isExpand: this.isExpand!!
})
```

### HdsVisualComponent（6.0.0/20，6.0.2/22 起支持卡片）
通用视效场景容器。`HdsVisualComponent() { ... }.scene(sceneType: HdsSceneType, controller: HdsSceneController, callback?, frameRateRange?)`。配合 `hdsEffect` 实现场景化视效（如带蒙版的双边流光 `DualEdgeFlowLightWithMaskParam`）。

### MultiWindowEntryInAPP（6.0.0/20）
应用内多窗口并行入口。`MultiWindowEntryInAPP(params: MultiWindowEntryInAPPParams)`：
- `want`（必填，含 `abilityName`/`moduleName`/`bundleName`，**必须属于当前应用，不支持跨应用**）。
- `isShowSubtitle`（默认 false）、`multiWindowEntryInAPPStyle`（`iconOptions`：iconColor/iconWeight/iconSize/backgroundColor；`subtitleOptions`）。

---

## 十、HDS 使用约束清单

- [ ] 所有 HDS 组件/视效仅 Stage 模型；目标设备含 TV 时按设备类型降级（多数视效 TV 无效）
- [ ] 目标 SDK 版本满足组件起始版本（多数 6.0.0/20+，材质 6.1.0/23，NavDestination 5.1.0/18）
- [ ] `hdsEffect.pointLight` 不在滚动容器中使用；受光组件不设 border 颜色/宽度
- [ ] 材质优先 `MaterialLevel.ADAPTIVE`；否则先 `getSystemMaterialTypes()` 查询再降级（IMMERSIVE→EXQUISITE/GENTLE，否则 SMOOTH）
- [ ] `HdsListItemCard` 用 Options 配属性，不用通用属性；`HdsNavDestination` 不设 zIndex/布局属性
- [ ] `symbolRegister.registerSymbol` 在 `aboutToAppear` 调用，资源置于 `rawfile`
- [ ] 6.0.1(21)及之前手动导入 `HdsTabsAttribute`/`HdsNavDestinationAttribute`，6.0.2(22)起自动导入

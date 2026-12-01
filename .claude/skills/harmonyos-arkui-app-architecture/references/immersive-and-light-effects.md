# 沉浸式 / 沉浸光感 / 背景流光 / 深色模式（官方视效体系）

> 本篇依据 `docs/develop-doc` 官方文档校准：`沉浸光感.md`、`ArkUI/沉浸式适配核心代码.md`、`ArkUI/背景流光.md`、`ArkUI/拖动卡片实现背景模糊.md`、`ArkTS核心/深浅色模式切换.md`。本项目已落地"沉浸式 + 前景模糊"，沉浸光感/背景流光为 HarmonyOS 6.0/6.1 新增的 HDS 能力，按需采用。

## 1. 沉浸式适配（窗口全屏 + 安全区扩展）

官方推荐"**窗口全屏布局 + 安全区域扩展**"两步法。本项目已在 `EntryAbility` 落地。

### 窗口层（EntryAbility）

```ts
windowClass.setWindowLayoutFullScreen(true)                 // 1. 内容延伸到状态栏/导航栏

// 2. 取避让高度（px），存 AppStorage
let sys = windowClass.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM)
AppStorage.setOrCreate('topRectHeight', sys.topRect.height)
let nav = windowClass.getWindowAvoidArea(window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR)
AppStorage.setOrCreate('bottomRectHeight', nav.bottomRect.height)

// 3. 监听避让变化（折叠/旋转/分屏）
windowClass.on('avoidAreaChange', (data) => {
  if (data.type === window.AvoidAreaType.TYPE_SYSTEM)
    AppStorage.setOrCreate('topRectHeight', data.area.topRect.height)
  else if (data.type === window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR)
    AppStorage.setOrCreate('bottomRectHeight', data.area.bottomRect.height)
})
```

> 注意：本项目代码用 `px2vp()` 转换后再存（页面侧按 vp 用）。官方示例直接存 px、页面侧再 `px2vp`，两种皆可，关键是**全工程统一一种单位**。

### 避让区域类型（AvoidAreaType）

| 类型 | 说明 |
|---|---|
| `TYPE_SYSTEM` | 系统状态栏区域（顶部） |
| `TYPE_NAVIGATION_INDICATOR` | 系统导航栏区域（底部手势条） |
| `TYPE_CUTOUT` | 挖孔屏 / 刘海屏区域 |
| `TYPE_KEYBOARD` | 软键盘区域 |

### 页面层适配两种方式

```ts
// 方式 A：手动 padding 避让（本项目根 Tabs 用法）
.padding({ top: this.topRectHeight })
.barHeight(this.bottomRectHeight == 0 ? TabBarHeight(...) : TabBarAvoidHeight(...))

// 方式 B：expandSafeArea 扩展安全区（官方推荐，容器/Scroll/Navigation 通用）
Navigation(this.pageStack) { /* ... */ }
  .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
```

> `Navigation`/`Tabs` 自 API 11 起**默认开启安全区避让**（Navigation 默认 `[SYSTEM, KEYBOARD, CUTOUT]×[TOP, BOTTOM]`，Tabs 默认 `[SYSTEM]×[BOTTOM]`），可重写 `expandSafeArea` 覆盖。组件要扩展到非安全区，需隐藏或将标题栏/工具栏设为 STACK 模式。

## 2. 深色模式适配（官方资源限定目录方案）

官方核心：**靠资源限定目录自动切换，不要写逻辑判断**。本项目已用此方案（`base/element/color.json` + `dark/element/color.json` 同名覆盖）。

### 颜色 / 媒体资源

```jsonc
// base/element/color.json（浅色）   |   dark/element/color.json（深色，同名键覆盖）
{ "color": [ { "name": "text_color", "value": "#000000" } ] }
{ "color": [ { "name": "text_color", "value": "#FFFFFF" } ] }
```
- 代码只写 `$r('app.color.text_color')` / `Image($r('app.media.bell'))`，系统按 colorMode 自动选目录。
- SVG 图标可不放双份：结合颜色资源 + `Image().fillColor($r('app.color.x'))` 或 `SymbolGlyph().fontColor([...])`。
- 优先用**系统资源** `$r('sys.color.*')`（自动适配深浅色），本项目大量使用 `sys.color.font_primary/icon_primary` 等。

### 跟随系统 vs 手动切换

```ts
import { ConfigurationConstant } from '@kit.AbilityKit'
// 跟随系统：
context.getApplicationContext().setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET)
// 手动：COLOR_MODE_DARK / COLOR_MODE_LIGHT
// 本项目封装：Xb_ColorModeManager.setThemeColorMode(context, this.uiConfig.darkMode)
```

### 状态栏文字颜色动态适配（沉浸式 + 非自适应背景时）

```ts
// EntryAbility：维护 currentColorMode
onCreate() { AppStorage.setOrCreate('currentColorMode', this.context.config.colorMode) }
onConfigurationUpdate(newConfig: Configuration) {
  AppStorage.setOrCreate('currentColorMode', newConfig.colorMode)
}
```
```ts
// 页面：监听变化动态设状态栏字色
@StorageProp('currentColorMode') @Watch('onColorModeChange') colorMode: ConfigurationConstant.ColorMode = 0
onColorModeChange() {
  this.windowObj?.setWindowSystemBarProperties({
    statusBarContentColor: this.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK ? '#FFFFFF' : '#000000'
  })
}
```

> 本项目用 `Xb_StatusBarUtils.initStatusBar(ctx, {...})` 统一管理状态栏图标/字色。
> 自定义弹窗内容不会自动跟随深浅色 —— 必须给弹窗内文字/背景显式用 token 颜色（见 `modal-blur.md`）。

## 3. 沉浸光感（HDS systemMaterialEffect，API 23/HarmonyOS 6.1+）

HarmonyOS 6.1 起 HDS 组件支持"沉浸光感材质"。需要 `@kit.UIDesignKit` 的 HDS 组件（`HdsNavigation`/`HdsTabs`），通过 `systemMaterialEffect` 参数设置。

### 系统自适应（推荐）

```ts
import { HdsNavigation, HdsTabs, hdsMaterial } from '@kit.UIDesignKit';

// HDS 底部页签：
.barFloatingStyle({
  barBottomMargin: 28,
  systemMaterialEffect: {
    materialType:  hdsMaterial.MaterialType.ADAPTIVE,   // 自适应系统材质
    materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE   // 生效策略由系统按设备性能决定
  }
})
// HDS 导航标题栏按钮：titleBar.style.systemMaterialEffect 同样配置
```

### 自定义（按设备能力降级）

```ts
@State customMaterialLevel: hdsMaterial.MaterialLevel = hdsMaterial.MaterialLevel.EXQUISITE;

aboutToAppear(): void {
  const types = hdsMaterial.getSystemMaterialTypes()           // 查询设备支持的材质
  if (types.indexOf(hdsMaterial.MaterialType.IMMERSIVE) < 0) {
    this.customMaterialLevel = hdsMaterial.MaterialLevel.SMOOTH // 不支持 IMMERSIVE → 用 SMOOTH 降卡顿/发热
  }
}
// 支持 IMMERSIVE 时可选 EXQUISITE / GENTLE；不支持时用 SMOOTH
```

| MaterialType | MaterialLevel |
|---|---|
| `ADAPTIVE`（自适应）/ `IMMERSIVE`（沉浸） | `ADAPTIVE` / `EXQUISITE`（精致）/ `GENTLE`（柔和）/ `SMOOTH`（平滑，低开销） |

> 用户可在 设置→桌面与个性化→沉浸光感 调整强度（强/均衡/弱）。`hdsMaterial` 属闭源 HDS（非 OpenHarmony），需 HarmonyOS 6.1 SDK。

## 4. 背景流光（hdsEffect，API 20 Beta+）

全屏背景流动发光效果，用 `@kit.UIDesignKit` 的 `hdsEffect` + `visualEffect`。

```ts
import { hdsEffect } from '@kit.UIDesignKit';

@State controller: hdsEffect.ShaderEffectController = new hdsEffect.ShaderEffectController();

Stack() {}
  .visualEffect(new hdsEffect.HdsEffectBuilder()
    .shaderEffect({
      effectType: hdsEffect.EffectType.UV_BACKGROUND_FLOW_LIGHT,
      animation: { duration: 10000, iterations: -1, autoPlay: true, onFinish: () => {} },
      controller: this.controller,
    })
    .buildEffect())
  .width('100%').height('100%')
```

## 5. 拖动卡片背景模糊（手势 + blur + animation）

通用范式：`Stack` 叠背景与卡片，`PanGesture` 拖拽时切 `isDragging`，背景 `blur()` 随状态变并加 `animation` 过渡。

```ts
Stack() {
  Image($r('app.media.background')).width('100%').height('100%').objectFit(ImageFit.Cover)
    .blur(this.isDragging ? 10 : 0)                              // 状态驱动模糊
    .animation({ duration: 300, curve: Curve.EaseInOut })
  Column() { /* 卡片内容 */ }
    .position({ x: this.cardPosition.x, y: this.cardPosition.y })
    .gesture(PanGesture()
      .onActionStart(() => { this.isDragging = true })
      .onActionUpdate((e: GestureEvent) => { this.cardPosition = { x: e.offsetX, y: e.offsetY } })
      .onActionEnd(() => { this.isDragging = false }))
}
```

> 性能：模糊半径建议 ≤ 15px；复杂背景优先用 `backdropBlur()` 代替全图 `blur()`，或缓存模糊后的图。

## 模糊能力速查（与项目"前景模糊"配合）

| 属性 | 作用 | 项目用法 |
|---|---|---|
| `foregroundBlurStyle(BlurStyle, options)` | 前景（内容）模糊 | 根 `Tabs` 模态聚焦（见 `modal-blur.md`） |
| `backgroundBlurStyle(BlurStyle, options)` | 背景模糊 | 卡片/容器毛玻璃 |
| `blur(radius)` / `backdropBlur(radius)` | 数值模糊（前景/背景） | 拖动卡片背景模糊 |
| `barBackgroundBlurStyle` / `barOverlap(true)` | Tabs 标签栏毛玻璃 | 见 `tabbar-navigation.md` |
| HDS `systemMaterialEffect` | 沉浸光感材质（6.1+） | HDS 导航/页签 |

> `BlurStyle`：`Thin/Regular/Thick`（材质）、`BACKGROUND_*`（景深）、`COMPONENT_*`（组件级，`barOverlap(true)` 默认用 `COMPONENT_THICK`）、`NONE`。

## 注意事项

> - 沉浸式两件套：`setWindowLayoutFullScreen(true)` + 页面 `expandSafeArea`/手动 padding；底部 TabBar 高度务必按 `bottomRectHeight` 切换避让/不避让两套值。
> - 深色模式优先"资源限定目录 + 系统资源"，禁止用 `if(isDark)` 散落判断颜色；自定义弹窗内容必须显式 token 化否则深色下看不清。
> - 沉浸光感/背景流光是 HarmonyOS 6.0/6.1 的 HDS 闭源能力，依赖 `@kit.UIDesignKit` 且需对应 SDK；老设备用 `getSystemMaterialTypes()` 查询后降级。
> - HDS 视效（systemMaterialEffect）只作用于 HDS 组件（`HdsNavigation`/`HdsTabs`），原生 `Tabs`/`Navigation` 用 `barBackgroundBlurStyle`/`backgroundEffect` 实现近似毛玻璃。

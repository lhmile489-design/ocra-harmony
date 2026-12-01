---
name: harmonyos-arkui-app-architecture
description: >-
  HarmonyOS (ArkTS/ArkUI) 多端原生应用的完整开发范式，适用于任意 Stage 模型应用（API 12+）。
  覆盖底部 Tabbar 主导航（自适应底部/侧边）、Navigation+NavDestination 二级路由（含 HSP 跨包路由模块化）、
  bindSheet/CustomDialog 模态与前景模糊联动、二维断点响应式布局、GridRow 卡片栅格、
  @Provide/@Consume + AppStorage 全局状态管理、主题色与深浅色 token、服务卡片与窗口模式，
  以及 UI Design Kit（HDS）系统级组件（HdsTabs/HdsNavDestination/HdsListItemCard/HdsSnackBar 等）与视效。
  触发：导航框架 / Tabs / Tabbar / Navigation / NavDestination / NavPathStack / 路由表 / bindSheet / 半模态 /
  CustomDialog / 前景模糊 / foregroundBlurStyle / 应用架构 / HDS / UIDesignKit / HdsTabs / HdsNavigation /
  登录注销流 / HSP动态路由 / 跨模块路由 / RouterModule。
  场景：从 0 搭应用主框架、实现底部标签栏+二级路由、模态弹窗前景聚焦模糊、HSP 模块化路由按需加载、登录注销导航流。
keywords: >-
  HarmonyOS, 鸿蒙, ArkTS, ArkUI, Tabs, Tabbar, 底部导航, Navigation, NavDestination, NavPathStack,
  二级路由, 路由表, bindSheet, 半模态, CustomDialog, 前景模糊, foregroundBlurStyle, 沉浸式,
  expandSafeArea, 断点, 响应式, GridRow, GridCol, Provide, Consume, AppStorage, 状态管理,
  主题色, CustomTheme, 深色模式, UIDesignKit, HDS, HdsTabs, HdsNavDestination, 多窗口, 登录注销, HSP路由
---

# HarmonyOS ArkUI 多端 App 架构开发范式

## 何时加载（When to load）

- 当需要搭建应用主框架（Tabs 导航 + Navigation 路由树）时加载。
- 当需要实现底部 Tabbar 多端自适应（手机底部/平板侧边）时加载。
- 当需要 `bindSheet` 半模态、`CustomDialog` 弹窗、前景模糊联动时加载。
- 当需要 `@Provide/@Consume`、`AppStorage` 全局状态管理时加载。
- 当需要 HSP 跨模块路由、登录注销导航流时加载。

## 何时不加载 / 边界（Boundaries）

- 多端断点响应式布局（GridRow sm/md/lg）→ 用 `harmonyos-cross-device`。
- 沉浸光感材质（API 26 UIDesignKit）→ 用 `harmonyos-immersive-light`。
- ArkTS 编译报错 → 用 `arkts-error-fixes` 或 `arkts-compilation-pitfalls`。
- 新建项目 → 用 `deveco-create-project`。

---一份可直接落地的鸿蒙原生 App 整体架构技能，适用于**任意 Stage 模型应用**。聚焦"**单 Ability + Tabs 主框架 + Navigation 二级路由 + bindSheet 模态 + 二维断点响应式 + 全局状态驱动 UI**"这套经过生产验证的组合，解决"鸿蒙 App 从 0 搭主框架、做多端适配、统一动画与模糊、规范代码"的问题。

> 适用：HarmonyOS Stage 模型、ArkTS/ArkUI、**API 12+**（模式同样适用于 API 23/6.1）。代码示例中的具体命名（页面名、颜色 token 等）均为占位符，按业务替换即可。
>
> 导航/模态/沉浸式/深色等关键 API 均已对照官方文档校准。

---

## 核心原则

贯穿全篇的 6 条指导思想，先理解"为什么"再看"怎么做"：

1. **单 Ability、Tabs 主干、Navigation 分支**：一级导航用 `Tabs`（4 个一级页签），每个一级页内部各自挂一棵 `Navigation` 路由树管二级页面。不要用一级页面级 `router`，全程 `NavPathStack`。
2. **响应式用二维断点，而非媒体查询散落各处**：把"宽度断点 × 高度断点"映射成一张配置表（`BreakpointFunction2D`），所有尺寸/位置/方向/列数都查表得值。一处定义，全局复用，新增设备形态只改表。
3. **状态驱动 UI，跨层级用 `@Provide/@Consume`，全局持久化用 `AppStorage + PersistentStorage`**：根组件 `@Provide` 一大批 UI 状态，子页面 `@Consume` 直接取用，避免逐层透传。配置类对象走 `PersistentStorage.persistProp` 持久化。
4. **模态与"前景模糊"联动**：每次拉起 `bindSheet`/`CustomDialog`，就把根页面的 `isEnableIndexForegroundBlur` 置 `true`，关闭时置 `false`。模糊作用在根 `Tabs` 上，形成统一的"模态聚焦"观感。
5. **动画集中收口为工具类 + 全局开关**：所有转场/点击/图标/计时动画都从 `customAnimationUtil` 取，参数受 `uiConfig.isAnimation`、`uiConfig.animationSpeed` 统一控制。关动画 = 全应用静默，可被用户一键关闭。
6. **样式 token 化、深浅色靠资源限定目录**：颜色/尺寸进 `resources` 的 `color.json`/`float.json`，深色放 `dark/` 同名覆盖；主题色用 `CustomTheme` + `onWillApplyTheme` 注入。代码里只引 `$r('app.color.xxx')`，不写死色值。

---

## 整体架构速览

```
EntryAbility (UIAbility)
   onWindowStageCreate: 全屏沉浸 + 避让区监听 + 断点初始化 + loadContent('pages/Index')
        Index.ets  (@Entry, 唯一一级页面壳)
             @Provide 大量全局 UI 状态（模糊开关 / 各页路由栈 / 全局配置 / 主题色…）
             Tabs(barPosition 由断点决定)   ← 一级导航：手机底部 / 平板侧边自适应
                 TabContent → HomePage      (Stack + Scroll + GridRow 卡片栅格)
                 TabContent → ListPage      (List + LazyForEach + 长按菜单)
                 TabContent → DetailPage    (Navigation + NavDestination 路由树)
                 TabContent → ProfilePage   (Navigation + 设置/账号 路由树)
             bindSheet(登录/欢迎/设置)         ← 模态层 + 前景模糊联动
```

要点：**一级用 Tabs，二级用 Navigation 路由树，三级弹窗用 bindSheet/CustomDialog**。整套被一个根 `@Entry` 组件统管，根组件就是"全局状态中枢 + 模糊宿主"。

---

## 分主题方法论

下面每个主题给"问题 → 落地方式 → 关键代码 → 注意事项"，长代码已下沉到 `references/`。

### 1. 底部 Tabbar 主导航（自适应底部/侧边）

- **问题**：手机要底部横排标签，平板/横屏/PC 要侧边竖排标签，且要支持滑动手势返回首页页签。
- **落地**：用 `Tabs` 承载 4 个 `TabContent`，`barPosition` / `vertical` / `barWidth` / `barHeight` 全部由二维断点函数返回；`tabBar` 用 `@Builder` 自定义（`SymbolGlyph` + `Text`，选中态用主题色 + 位移动画）。
- **关键代码**：
  ```ts
  Tabs({ barPosition: TabBarPosition(this.widthBp, this.heightBp), index: this.IndexCurrentindex, controller: indexController }) {
    ForEach(this.tabList, (item: TabBuild, index: number) => {
      TabContent() { this.TabContentBuilder(index) }
        .tabBar(this.TabBarBuilder(item.name, index, item.icon))
    })
  }
  .vertical(TabBarVertical(this.widthBp, this.heightBp))   // 侧边竖排 / 底部横排
  .barWidth(TabBarWidth(this.widthBp, this.heightBp))
  .barHeight(this.bottomRectHeight == 0 ? TabBarHeight(...) : TabBarAvoidHeight(...))  // 区分有无导航条
  .scrollable(this.isSecondary ? false : true)            // 进二级页禁止左右滑切页签
  ```
- **注意**：选中态颜色用 `@Provide('icon_emphasize')` 主题色，非选中用 `icon_tertiary`；图标选中时 `.translate({y: -3})` 上浮 + `MULTIPLE_OPACITY` 分层渲染；`barHeight` 必须根据底部导航条避让高度 `bottomRectHeight` 切换两套值，否则全面屏底部会被系统导航条遮挡。
- 详见 `references/tabbar-navigation.md`。

### 2. Navigation + NavDestination 二级路由

- **问题**：每个一级页内部有大量二级/三级详情页，需要可回退的路由栈，且要在平板上呈现"左列表右详情"的分栏。

**最简入门写法（任意项目直接复制）**：

```typescript
// pages/Index.ets
@Entry
@Component
struct Index {
  @Provide('navStack') navStack: NavPathStack = new NavPathStack();

  @Builder
  PagesMap(name: string, param: Object) {
    if (name === 'DetailPage') { DetailPage() }
    else if (name === 'SettingsPage') { SettingsPage() }
  }

  build() {
    Navigation(this.navStack) {
      Column() {
        Button('去详情').onClick(() => {
          this.navStack.pushPathByName('DetailPage', { id: 1 });
        })
      }
    }
    .navDestination(this.PagesMap)  // 注册路由映射
    .mode(NavigationMode.Stack)     // 手机单栈；改 Auto 可在平板自动分栏
    .hideTitleBar(true)
  }
}

// pages/DetailPage.ets
@Component
struct DetailPage {
  @Consume('navStack') navStack: NavPathStack;

  build() {
    NavDestination() {
      Column() {
        Button('返回').onClick(() => { this.navStack.pop(); })
      }
    }
    .title('详情')
  }
}
```

- **落地**：每个一级页 `Navigation(this.pageInfos)`，`pageInfos: NavPathStack` 由根组件 `@Provide`、子页 `@Consume`；用 `@Builder PagesMap(name)` 做 `if/else` 路由表分发；跳转 `pushPathByName` / `replacePathByName`；`mode` 用断点函数在 `Stack`（手机）和 `Auto`（平板分栏）间切换。
- **关键代码**：
  ```ts
  Navigation(this.pageInfos) { /* 一级内容 */ }
    .mode(this.isLandscapePhone ? NavigationMode.Stack : NavigationMode.Auto)
    .navBarWidth(330)
    .navDestination(this.PagesMap)
    .hideToolBar(true)

  @Builder PagesMap(name: string, param: Object) {
    if (name == 'DetailPage') { DetailPage() }
    else if (name == 'SettingsPage') { SettingsPage() }
    // …其余分支
  }
  // 跳转：this.pageInfos.pushPathByName('DetailPage', { id: 1 })
  // 带参数替换：this.pageInfos.replacePathByName('ResultPage', data)
  ```
- **可选：route_map.json 跨包路由**。对 `bindSheet` 内的二级页用系统路由表（`$profile:route_map` + `@Builder + buildFunction`），实现声明式跳转。
- **注意**：`navDestination` 的 `@Builder` 不能写内联 lambda（严格模式报错），要用具名 `@Builder` 方法引用；进入二级页时把 `isSecondary` 置 `true` 以联动禁用 Tabs 滑动；`NavDestination` 内 `onBackPressed` 返回 `true` 可自定义返回（如清空栈）。
- 详见 `references/navigation-routing.md`。

### 3. 二维断点响应式布局（核心基建）

- **问题**：鸿蒙设备形态极多（手机竖/横、折叠屏展开、平板竖/横、2in1、外屏方屏），仅靠宽度断点不够，需要宽 × 高两维度决定布局。
- **落地**：自研 `BreakpointFunction2D<T>(config)`：传入 `{sm/md/lg/xl} × {hsm/hmd/hlg}` 的值矩阵，返回 `(widthBp, heightBp) => T`。在 `EntryAbility` 里监听 `windowSizeChange` 计算高宽比得出 `heightBp`、用 `getWindowWidthBreakpoint()` 得 `widthBp`，写进 `AppStorage`；组件用 `@StorageLink` 取断点，调用断点函数取值。
- **关键代码**：
  ```ts
  export const TabBarVertical = BreakpointFunction2D<boolean>({
    ['sm']: {['hsm']: false, ['hmd']: false, ['hlg']: false},
    ['md']: {['hsm']: true,  ['hmd']: false, ['hlg']: false},
    ['lg']: {['hsm']: true,  ['hmd']: true,  ['hlg']: true },
    ['xl']: {['hsm']: true,  ['hmd']: true,  ['hlg']: true },
  })
  // 使用：.vertical(TabBarVertical(this.widthBp, this.heightBp))
  ```
- **注意**：`display.width` 是 px，换算 vp 要除以 `densityPixels`；高度断点用"高宽比"判定更稳（< 0.79→0, 0.79~1.2→1, ≥1.2→2）；窗口尺寸变化时还要识别"手机横屏 / 折叠展开 / 平板横屏 / 分屏方窗 / 外屏"等特例并写入对应 `@StorageLink` 布尔量，再由各页 `@Consume` 消费。
- 详见 `references/responsive-layout.md`。

### 4. 主页卡片栅格（GridRow/GridCol + 可编辑布局）

- **问题**：主页是一堆可增删、可换位、尺寸随设备变化的功能卡片。
- **落地**：`Scroll > Column > GridRow{ gutter } > ForEach > GridCol{ span, order }`；每张卡 `span`/`gutter`/`padding`/`字体` 全走断点函数；用一个 `boolean[]` 持久化"哪些卡片显示"，编辑态显示删除角标、卡片做摇摆动画、保存/还原走 `CustomDialog`。
- **关键代码**：
  ```ts
  GridRow({ gutter: HomeCardGutter(this.widthBp, this.heightBp) }) {
    ForEach(this.homeCardList(), (item: HomeCardInfo, index: number) => {
      HomeCard({ item, index })   // 内部 GridCol({ span: {sm,md,lg}, order: item.order })
    }, (item, index) => `${item.order}${index}`)
  }
  ```
- **注意**：`GridRow/GridCol` 不支持 `LazyForEach`，用 `ForEach`；大卡片用 `span × 2` 跨列；卡片显隐用 `if (this.theCurrentHomeCard[index])` 而非 `visibility`。
- 详见 `references/responsive-layout.md`。

### 5. 模态：bindSheet 半模态 / CustomDialog / 前景模糊联动

- **问题**：设置、配置编辑、提供者、卡片编辑等用半模态；确认/输入用弹窗；拉起模态时主界面要"聚焦模糊"。
- **落地**：
  - 半模态：`.bindSheet($$this.isShowXxx, this.XxxSheet(), { detents, preferType: SheetType.CENTER, dragBar: false, backgroundColor, onWillDismiss })`，`@Builder` 里可再嵌 `Navigation` 做模态内多级页。
  - 弹窗：`@CustomDialog` 结构体，`aboutToAppear` 开模糊、`aboutToDisappear` 关模糊。
  - 模糊联动：根 `Tabs` 上 `.foregroundBlurStyle(this.isEnableIndexForegroundBlur && this.uiConfig.isBlurr ? BlurStyle.Thin : BlurStyle.NONE, {...})`；任何模态打开把 `isEnableIndexForegroundBlur=true`，关闭复位。
- **关键代码**：
  ```ts
  // 根 Tabs：
  .foregroundBlurStyle(
    this.isEnableIndexForegroundBlur && this.uiConfig.isBlurr ? BlurStyle.Thin : BlurStyle.NONE,
    { colorMode: ThemeColorMode.SYSTEM, adaptiveColor: AdaptiveColor.DEFAULT, scale: 0.3 }
  )
  // 触发模态：
  this.isShowSettings = true
  this.isEnableIndexForegroundBlur = true
  ```
- **注意**：`bindSheet` 内套 `Navigation` 时不要用 NV 自带标题栏（多设备对不齐），用 `.hideTitleBar(true)` + 自定义标题 `@Builder`；`detents` 给 `[固定高, SheetSize.LARGE]` 支持上拉放大；交互式关闭在 `onWillDismiss` 里判断（栈深 > 0 时只允许点关闭按钮关）。
- 详见 `references/modal-blur.md`。

### 6. 动画体系（转场/点击/图标/计时，全局可关）

- **问题**：要统一的列表递增转场、按钮点击缩放、图标动效、卡片摇摆、页签切换动画，且能被"动画速度/开关"设置统一控制。
- **落地**：所有动画封装进 `customAnimationUtil`（返回 `TransitionEffect | ClickEffect | SymbolEffectStrategy | null`），入参带 `uiConfig`；关动画时全部返回 `null`。组件链式调用 `.transition(...)` / `.clickEffect(...)` / `.effectStrategy(...)`。
- **关键代码**：
  ```ts
  // 列表项递增转场（index 越大延迟越多）
  .transition(customAnimationUtil.isScaleTran(index, this.uiConfig))
  // 点击缩放
  .clickEffect(customAnimationUtil.isClickEffect(this.uiConfig))
  // 显式动画包裹状态变更
  animateTo({ duration: this.uiConfig.animationSpeed, curve: curves.springMotion() }, () => { this.xxx = !this.xxx })
  ```
- **注意**：优先用 `transform`（scale/translate/opacity）类动画，避免改 width/height 触发重排；`springMotion()` 弹性曲线是全局主基调；共享元素用 `geometryTransition('id')` 配合 `animateTo`；动画开关 `uiConfig.isAnimation` 为 false 时所有工具方法返回 `null`，组件即静默。
- 详见 `references/animation-system.md`。

### 7. 全局状态与组件通信

- **问题**：4 个一级页 + 几十个子组件共享大量状态（当前节点、配置列表、代理数据、UI 配置、各页路由栈）。
- **落地**：
  - **根组件 `@Provide`** 一切跨页 UI 状态与路由栈，子页 `@Consume`（按变量名或 key）。
  - **持久化配置** 用 `PersistentStorage.persistProp("appConfig"/"uiConfig"/...)` + 组件内 `@StorageLink('uiConfig')`。
  - **跨组件/跨 Ability 事件** 用 `emitter` 封装的 `EventHub.on/off/sendEvent(EventKey.Xxx)`。
- **关键代码**：
  ```ts
  // 根：@Provide('NavPathStack') pageInfos: NavPathStack = new NavPathStack()
  // 子：@Consume('NavPathStack') pageInfos: NavPathStack
  // 持久化：PersistentStorage.persistProp("uiConfig", new UIConfig())
  // 事件：EventHub.on(EventKey.DataRefresh, () => {...});  EventHub.sendEvent(EventKey.DataRefresh)
  ```
- **注意**：`PersistentStorage` 不支持嵌套对象，改属性需 `copy()`（JSON 深拷贝）整体重新赋值才触发持久化；`EventHub.on` 需在 `aboutToDisappear` 里 `off` 防重复注册；`setInterval` 有对应 `clearInterval`。
- 详见 `references/state-and-conventions.md`。

### 8. UI/UX 设计系统（主题色 / 深浅色 / token / 通用行组件）

- **问题**：7 种主题色一键切换、深浅色自动适配、统一的列表行/弹窗/空状态组件。
- **落地**：
  - **主题色**：`CustomTheme` 实现类集合 + `ThemeControl.setDefaultTheme()`；根组件 `onWillApplyTheme` 把 `theme.colors.iconEmphasize` 注入 `@Provide('icon_emphasize')`。
  - **深浅色**：`resources/base/element/color.json` 放浅色，`resources/dark/element/color.json` 放同名深色覆盖；`Xb_ColorModeManager.setThemeColorMode(ctx, darkMode)` 切换。
  - **通用组件**：`skipRowList`（跳转行）、`toggleRowList`（开关行）、`menuRowList`、`checkoutRowListItem`、`Nothing`（空状态）、各类 `@CustomDialog`，统一圆角 20、容器色 `container_background`。
- **注意**：业务色全部 token 化；圆角统一常量 `BORDER_RADIUS_20`；标题栏高度、字号等用 `Constants.ets` 常量集中管理；列表行点击都挂 `clickEffect`。
- 详见 `references/ui-ux-design-system.md`。

### 9. 沉浸式窗口与系统避让

- **问题**：全屏沉浸 + 内容不被状态栏/导航条遮挡 + 监听避让区动态变化 + 沉浸光感/背景流光等系统视效。
- **落地**：`EntryAbility.onWindowStageCreate` 里 `setWindowLayoutFullScreen(true)`，取 `getWindowAvoidArea(TYPE_SYSTEM/TYPE_NAVIGATION_INDICATOR)` 写入 `AppStorage('topRectHeight'/'bottomRectHeight')`，并 `on('avoidAreaChange')` 动态更新；页面用 `.padding({ top: this.topRectHeight })` 或 `.expandSafeArea([SafeAreaType.SYSTEM], [...])` 避让。
- **注意**：避让高度从 px 转 vp（`px2vp`）；2in1 PC 窗口模式额外隐藏系统标题栏（`setWindowDecorVisible(false)`）并自绘 `WindowTopBar`；`Navigation`/`Tabs` 自 API 11 默认开启安全区避让。HarmonyOS 6.0/6.1 的沉浸光感（HDS `systemMaterialEffect`）、背景流光（`hdsEffect`）属 `@kit.UIDesignKit` 闭源能力，按设备能力降级使用。
- 详见 `references/immersive-and-light-effects.md`（官方视效体系：沉浸式/沉浸光感/背景流光/深色模式/拖动模糊）与 `references/state-and-conventions.md`（避让与状态）。

---

### 10. UI Design Kit（HDS）系统级组件与视效

- **问题**：需要与系统观感完全一致的标题栏/列表/页签/侧边栏（自带模糊、材质、分割线），以及点光源、按压光效、流光、自定义材质等系统级视效，自绘成本高且难对齐系统规范。
- **落地**：用 `@kit.UIDesignKit` 的 HDS 组件与视效 API（**仅 Stage 模型**，多数自 6.0.0/20 起）。
  - **视效**：`hdsEffect` 点光源（pointLight）/按压光效（pressShadow，仅 Button）/流光（shaderEffect，双边边缘流光、UV 背景流光）；`hdsMaterial` 系统材质（优先 `MaterialLevel.ADAPTIVE` 自适应）；`hdsDrawable` 分层/单层图标合成描边 → PixelMap；`symbolRegister` 注册自定义 Symbol。
  - **组件**：`HdsActionBar`（可展开操作按钮组）、`HdsTabs`（页签容器，分割线/模糊/侧边样式）、`HdsNavigation`+`HdsNavDestination`（标题栏随滚动动态模糊）、`HdsListItemCard`/`HdsListItem`（统一列表项）、`HdsSnackBar`（非模态通知）、`HdsSideMenu`/`HdsSideBar`（侧边导航/分栏）。
- **关键代码**：
  ```ts
  // 视效：链式构建后赋给 .visualEffect()
  Button('go').visualEffect(new hdsEffect.HdsEffectBuilder()
    .pressShadow(hdsEffect.PressShadowType.BLEND_WHITE).buildEffect())
  // 材质：优先查询设备能力再降级
  let types = hdsMaterial.getSystemMaterialTypes();  // 支持 IMMERSIVE→EXQUISITE/GENTLE，否则 SMOOTH
  // 通知：非模态 SnackBar
  new HdsSnackBar(this.getUIContext()).show(icon, message, operation);
  ```
- **注意**：多数 HDS 视效/组件**在 TV 上无效果**，含 TV 的多端应用要按设备类型降级；`pointLight` 不用于滚动容器；`HdsListItemCard` 用 Options 而非通用属性配置；`HdsNavDestination` 不设 zIndex/布局属性；6.0.1(21) 及之前需手动 import `HdsTabsAttribute`/`HdsNavDestinationAttribute`，6.0.2(22) 起自动导入。这套 HDS 能力与本 skill 第 9 节"沉浸式/沉浸光感/背景流光"同源，是其组件化封装。
- 详见 `references/ui-design-kit-components.md`。

---

## 标准执行流程（从 0 搭这套框架）

1. **建壳**：`EntryAbility` 里做全屏沉浸 + 避让监听 + 断点初始化，`loadContent('pages/Index')`。
2. **建断点基建**：落地 `BreakPointSystem2D.ets`（`BreakpointFunction2D`）+ 一张 `BreakPoint.ets` 配置表（Tab 位置/宽高/列数/卡片 span 等）。
3. **建状态中枢**：`AppState.ets` 定义 `AppConfig`/`UIConfig` 等持久化类 + `AppState.init()`；`Index.ets` 根组件 `@Provide` 全部跨页状态与各页 `NavPathStack`。
4. **建主框架**：`Index.ets` 用 `Tabs` + 自定义 `tabBar`，4 个 `TabContent` 指向 4 个一级页。
5. **建二级路由**：每个一级页 `Navigation(pageInfos)` + `navDestination(PagesMap)` 路由表。
6. **建模态层**：根 `Tabs` 挂 `foregroundBlurStyle` 联动 `isEnableIndexForegroundBlur`；各处 `bindSheet`/`CustomDialog` 打开即开模糊、关闭即关。
7. **建动画工具**：`Animation.ets` 的 `customAnimationUtil`，受 `uiConfig` 控制，全应用统一引用。
8. **建设计系统**：主题色 `CustomTheme` + `onWillApplyTheme`；颜色/尺寸 token 化、深色目录；抽取通用行/弹窗/空状态组件。
9. **接入 HDS 系统组件/视效（可选）**：需系统级观感时，用 `@kit.UIDesignKit` 替换/增强对应部位 —— 页签换 `HdsTabs`（分割线/渐变模糊/悬浮/半屏居中）、子页根容器换 `HdsNavDestination`（标题栏随滚动动态模糊）、列表项换 `HdsListItemCard`、通知用 `HdsSnackBar`、操作按钮组用 `HdsActionBar`；视效用 `hdsEffect`（点光源/按压光效/流光）、`hdsMaterial`（系统材质，优先 ADAPTIVE）。先确认 Stage 模型 + SDK 版本，含 TV 的多端按设备降级。
10. **验证**：逐设备形态（手机竖/横、折叠、平板、2in1、外屏、TV）走查导航位置、避让、模糊、动画开关、HDS 视效降级。

---

## 交付自检 Checklist

- [ ] 一级导航用 `Tabs`，`barPosition/vertical/barWidth/barHeight` 全部走二维断点，未写死
- [ ] `barHeight` 区分了有无系统导航条（`bottomRectHeight` 判断），全面屏底部不被遮挡
- [ ] 二级页面全部走 `Navigation + NavPathStack + navDestination(@Builder 路由表)`，未用 `router`
- [ ] `navDestination` 用具名 `@Builder` 引用，未写内联 lambda（避免严格模式报错）
- [ ] 所有尺寸/位置类布局值来自 `BreakpointFunction2D` 配置表，新增设备形态只改表
- [ ] 断点在 `EntryAbility` 监听 `windowSizeChange` 计算并写入 `AppStorage`，组件 `@StorageLink` 消费
- [ ] 模态（bindSheet/CustomDialog）打开置 `isEnableIndexForegroundBlur=true`，关闭复位
- [ ] 前景模糊作用在根 `Tabs`，并受 `uiConfig.isBlurr` 总开关控制
- [ ] 动画全部经 `customAnimationUtil`，受 `uiConfig.isAnimation/animationSpeed` 控制，可一键关闭
- [ ] 动画优先 transform 类（scale/translate/opacity），避免改 width/height 重排
- [ ] 跨页状态根组件 `@Provide`、子页 `@Consume`；持久化配置走 `PersistentStorage.persistProp`
- [ ] `PersistentStorage` 嵌套对象修改用 `copy()` 整体重赋值触发持久化
- [ ] `EventHub.on` 有对应 `aboutToDisappear` 的 `off`；`setInterval` 有对应 `clearInterval`
- [ ] 颜色/尺寸 token 化（`$r('app.color.*')`/`$r('app.float.*')`），深色放 `dark/` 同名覆盖
- [ ] 主题色经 `CustomTheme` + `onWillApplyTheme` 注入 `@Provide('icon_emphasize')`
- [ ] 沉浸式：`setWindowLayoutFullScreen(true)` + 避让区监听 + 页面 `padding`/`expandSafeArea` 避让
- [ ] 深色模式靠 `base`+`dark` 资源限定目录同名覆盖与系统资源，未用 `if(isDark)` 散落判断；自定义弹窗内容已显式 token 化
- [ ] 沉浸光感/背景流光（HDS，6.0/6.1+）按 `getSystemMaterialTypes()` 查询设备能力后降级使用
- [ ] 使用 HDS 组件（HdsActionBar/HdsTabs/HdsNavDestination/HdsListItemCard/HdsSnackBar 等）时：确认 Stage 模型 + SDK 版本达标，含 TV 的多端按设备降级，材质优先 ADAPTIVE，HdsListItemCard 用 Options 配置、HdsNavDestination 不设 zIndex/布局属性
- [ ] 通用列表行/弹窗/空状态抽成可复用组件，圆角/容器色统一常量

---

## 文件索引

| 文件 | 用途 |
|---|---|
| `SKILL.md` | 本文件：架构总览、核心原则、10 大主题方法论、执行流程、自检清单 |
| `references/tabbar-navigation.md` | 自适应底部/侧边 Tabbar 完整实现：自定义 tabBar、断点切换、手势返回、窗口模式 |
| `references/navigation-routing.md` | Navigation+NavDestination 二级路由、路由表分发、route_map 跨包路由、分栏模式、模态内嵌套路由 |
| `references/responsive-layout.md` | 二维断点系统源码、断点配置表范式、EntryAbility 断点计算、GridRow 卡片栅格与可编辑布局 |
| `references/modal-blur.md` | bindSheet 半模态、CustomDialog 体系、前景模糊联动、模态内嵌 Navigation 的标题栏替代方案 |
| `references/animation-system.md` | customAnimationUtil 全量动画方法、显式/属性/共享元素/关键帧动画、全局开关与性能要点 |
| `references/state-and-conventions.md` | @Provide/@Consume 状态分层、AppStorage 持久化、EventHub 事件总线、沉浸式避让、ArkTS 代码规范 |
| `references/ui-ux-design-system.md` | 主题色 CustomTheme、深浅色资源目录、token 化、通用行/弹窗/空状态组件、SymbolGlyph 图标规范 |
| `references/immersive-and-light-effects.md` | 官方视效体系：沉浸式适配（全屏+安全区）、深色模式（资源限定目录+状态栏）、沉浸光感（HDS systemMaterialEffect）、背景流光（hdsEffect）、拖动卡片背景模糊、模糊能力速查 |
| `references/ui-design-kit-components.md` | UI Design Kit（HDS）组件与视效全量速查：能力总览+版本表、hdsEffect（点光源/按压光效/流光）、hdsMaterial（系统材质+降级策略）、hdsDrawable（图标合成）、symbolRegister；HdsTabs 与 HdsListItemCard 属性/控制器详解；HdsNavDestination/HdsSnackBar/HdsSideBar/HdsSideMenu/HdsListItem(滑动)/HdsActionBar(样式)/HdsVisualComponent/MultiWindowEntryInAPP 逐组件 API 详解，含版本、设备差异、代码示例与约束清单 |

---

## 来自示例项目的补充（路由模块+动态加载、分级导航栏、登录注销流）

> 以下内容补充自示例项目研读，与上文架构范式互补。
> 与 `harmonyos-cross-device` 的职责边界：单端导航框架/Tabbar/模态 → 本技能；多端断点/一多适配/流转 → `harmonyos-cross-device`。

### HSP 路由模块化（跨模块动态加载）

```typescript
// 来源：基于路由模块和动态加载实现应用页面路由导航功能/entry/src/main/ets/pages/Index.ets
import { BuilderNameConstants, buildRouterModel, RouterModule, RouterNameConstants } from '@ohos/routermodule';

@Entry
@Component
struct EntryHap {
  @State entryHapRouter: NavPathStack = new NavPathStack();

  aboutToAppear() {
    // 注册路由名与 NavPathStack 的对应关系
    RouterModule.createRouter(RouterNameConstants.ENTRY_HAP, this.entryHapRouter);
  }

  // navDestination 路由映射：通过 builderName 动态获取各 HAR 注册的 Builder
  @Builder
  routerMap(builderName: string, param: object) {
    RouterModule.getBuilder(builderName).builder(param);
  }

  build() {
    Navigation(this.entryHapRouter) {
      // 主页面内容
    }
    .navDestination(this.routerMap)  // 注册路由映射
  }
}

// 跳转到 HAR A 中的页面 A1（携带参数）
buildRouterModel(RouterNameConstants.ENTRY_HAP, BuilderNameConstants.HARA_A1, { origin: 'Entry' });

// 跳转到 HAR B 的页面（无参数）
buildRouterModel(RouterNameConstants.ENTRY_HAP, BuilderNameConstants.HARB_B1);
```

> **优势**：各 HAR 模块在自身内部注册 Builder，主 entry 无需知道页面细节，实现真正解耦的按需加载。
> **陷阱**：`RouterModule.getBuilder(name)` 若 builderName 未注册返回 `undefined`，调用 `.builder()` 会崩溃；首次加载 HSP 有延迟，频繁使用的页面可预加载。

### Navigation 登录注销流（@StorageLink + bindSheet）

```typescript
// 来源：基于Navigation组件实现模拟登录和注销的场景/entry/src/main/ets/pages/Index.ets

@StorageLink('isLogin') loginStatus: boolean = false;  // 双向绑定全局登录状态
@Provide isShowSheet: boolean = false;                  // 控制设置 Sheet 显示
pathStack: NavPathStack = new NavPathStack();           // 页面路由栈

// 未登录时跳转到登录页
.onClick(() => {
  if (!this.loginStatus) {
    this.pathStack.pushPathByName('Login', null, false);  // false=无动画
  }
})

// 登录成功后（Login 页面内）
AppStorage.setOrCreate('isLogin', true);
this.pathStack.pop();

// 注销（Settings Sheet 内）
AppStorage.setOrCreate('isLogin', false);
this.isShowSheet = false;

// 设置页通过 bindSheet 弹出（按断点选择底部/居中）
.bindSheet(this.isShowSheet, this.mySheet(), {
  height: this.center ? $r('app.float.bindSheet_height_widescreen') : $r('app.float.bindSheet_height'),
  preferType: this.center ? SheetType.CENTER : SheetType.BOTTOM,
  onDisappear: () => { this.isShowSheet = false; }
})
```

> **模式**：`@StorageLink('isLogin')` 驱动 UI 状态，登录/注销只需 `AppStorage.setOrCreate`，所有订阅该 key 的组件自动更新。

### 分级导航栏（一多场景：手机底部 Tabs → 平板侧边）

```typescript
// 来源：基于Navigation组件实现模拟登录和注销的场景/entry/src/main/ets/pages/Index.ets
@StorageProp('currentBreakpoint') curBp: string = 'sm';
@State isLg: boolean = false;

aboutToAppear(): void {
  if (this.curBp === 'lg') this.isLg = true;
  if (this.curBp === 'lg' || this.curBp === 'md') this.center = true;
}

Tabs({
  barPosition: this.isLg ? BarPosition.Start : BarPosition.End  // lg 时侧边，sm 时底部
}) {
  // TabContent...
}
.vertical(this.isLg ? true : false)          // lg 竖向侧边，sm 横向底部
.barWidth(this.isLg ? 56 : '100%')
.barHeight(this.isLg ? '100%' : 56)
```

> 完整的多端 Tabs 适配（断点配置、二维断点函数）见本 skill 主体第 1、3 节；跨端一多适配 → 参考 `harmonyos-cross-device`。

### 来源（Sources）

- `基于路由模块和动态加载实现应用页面路由导航功能/entry/src/main/ets/pages/Index.ets`
- `基于Navigation组件实现模拟登录和注销的场景/entry/src/main/ets/pages/Index.ets`
- `一次开发，多端部署-分级导航栏/`（SideBarContainer + 断点导航切换）

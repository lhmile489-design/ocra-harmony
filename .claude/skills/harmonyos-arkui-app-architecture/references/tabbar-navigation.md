# Tabbar 主导航（底部 / 侧边自适应）

> 本篇结合 `docs/develop-doc` 官方文档校准：`Tabs.md`、`TabContent.md`、`ArkUI/控件/导航类/{底部页签,子页签}.md`。

一级导航用 `Tabs` 承载 4 个 `TabContent`，标签栏位置/方向/尺寸全部由二维断点决定：手机底部横排、平板/横屏/PC 侧边竖排。

> 官方要点：`Tabs` 仅支持 `TabContent` 子组件（含 `if/else`、`ForEach`）；TabContent 隐藏后**不会销毁**（需懒加载释放见官方示例13）；`index` 支持 `$$` 双向绑定，避免深浅色/字体切换或重建时跳回 index。

## 1. 主框架结构

根 `@Entry` 组件 `Index` 的 `build()` 关键骨架：

```ts
@Entry
@Component
struct Index {
  @StorageLink('currentHeightBreakpoint') @Watch('onWindowChange') heightBp: HeightBreakpoint = 0
  @StorageLink('currentWidthBreakpoint')  @Watch('onWindowChange') widthBp: WidthBreakpoint = 1
  @StorageProp('bottomRectHeight') bottomRectHeight: number = 0   // 系统导航条高度
  @StorageProp('topRectHeight')    topRectHeight: number = 0      // 状态栏高度
  @StorageProp('WindowMode')       windowMode: boolean = false    // 2in1 窗口模式

  @Provide('icon_emphasize') icon_emphasize: ResourceColor = $r('app.color.theme_color_main_yellow')
  @Provide IndexCurrentindex: number = 0
  @Provide @Watch('isSecondaryChange') isSecondary: boolean = false  // 是否进入二级页
  @Provide('isEnableIndexForegroundBlur') isEnableIndexForegroundBlur: boolean = false
  @StorageLink('uiConfig') uiConfig: UIConfig = new UIConfig()

  @State tabList: TabBuild[] = [
    { name: $r('app.string.Home'),          icon: $r('sys.symbol.house_fill') },
    { name: $r('app.string.Proxy'),         icon: $r('sys.symbol.list_bullet_square_fill') },
    { name: $r('app.string.Configuration'), icon: $r('sys.symbol.folder_fill') },
    { name: $r('app.string.More'),          icon: $r('sys.symbol.square_fill_grid_2x2') }
  ]

  build() {
    Stack({ alignContent: Alignment.TopEnd }) {
      if (this.windowMode) { WindowTopBar().zIndex(2) }   // PC 窗口模式自绘标题栏

      Tabs({
        barPosition: TabBarPosition(this.widthBp, this.heightBp),  // 断点决定 Start/End
        index: this.IndexCurrentindex,
        controller: indexController
      }) {
        ForEach(this.tabList, (item: TabBuild, index: number) => {
          TabContent() { this.TabContentBuilder(index) }
            .tabBar(this.TabBarBuilder(item.name, index, item.icon))
            .gesture(
              // 二级页第一个页签下拉手势 → 跳回首页页签（竖排时不触发）
              PanGesture({ direction: !TabBarVertical(this.widthBp, this.heightBp) ? PanDirection.Down : PanDirection.None })
                .onActionEnd(() => {
                  if (this.isLandscapePhone || this.istabletLandscape) {
                    if (this.IndexCurrentindex == 0) { indexController.changeIndex(1) }
                  }
                })
            )
        })
      }
      .barOverlap(false)
      .scrollable(this.isSecondary ? false : true)                          // 进二级页禁止滑动切页签
      .vertical(TabBarVertical(this.widthBp, this.heightBp))                // 竖排 / 横排
      .barWidth(this.windowMode ? WindowTabBarWidth(this.widthBp, this.heightBp) : TabBarWidth(this.widthBp, this.heightBp))
      .barHeight(this.bottomRectHeight == 0 ? TabBarHeight(this.widthBp, this.heightBp) : TabBarAvoidHeight(this.widthBp, this.heightBp))
      .onChange((index: number) => {
        this.IndexCurrentindex = index
        this.isHomePage = (index == 0)
      })
      .onAnimationStart((index: number, targetIndex: number) => {
        animateTo({ duration: this.uiConfig.animationSpeed, curve: curves.springMotion() }, () => {
          if (index == targetIndex) return
          this.IndexCurrentindex = targetIndex
        })
      })
      .width('100%').height('100%')
      .backgroundColor($r('app.color.background'))
      .foregroundBlurStyle(                                                  // 模态时聚焦模糊
        this.isEnableIndexForegroundBlur && this.uiConfig.isBlurr ? BlurStyle.Thin : BlurStyle.NONE,
        { colorMode: ThemeColorMode.SYSTEM, adaptiveColor: AdaptiveColor.DEFAULT, scale: 0.3 }
      )
      .padding({ top: this.topRectHeight })                                 // 状态栏避让
    }
    .width('100%').height('100%')
  }
}

// 全局 Tabs 控制器，便于跨页 changeIndex
export const indexController: TabsController = new TabsController()
```

## 2. 自定义 tabBar Builder

选中态用主题色、上浮位移与分层渲染，文字随断点变字号：

```ts
@Builder
TabBarBuilder(title: ResourceStr, index: number, TabIcon: Resource) {
  Flex({
    direction: FlexDirection.Column,
    justifyContent: TabBarJustifyContent(this.widthBp, this.heightBp),
    alignItems: this.windowMode ? ItemAlign.Center : TabBarAlignItems(this.widthBp, this.heightBp),
    space: { main: LengthMetrics.vp(3) }
  }) {
    SymbolGlyph(TabIcon)
      .fontColor([this.IndexCurrentindex === index ? this.icon_emphasize : icon_tertiary])
      .renderingStrategy(SymbolRenderingStrategy.MULTIPLE_OPACITY)        // 分层颜色
      .fontSize(TabIconFontSize(this.widthBp, this.heightBp))
      .transition(customAnimationUtil.isTranslate(this.uiConfig))
      .translate({ y: this.IndexCurrentindex == index ? -3 : 0 })        // 选中上浮

    Text(title)
      .fontColor(this.IndexCurrentindex === index ? this.icon_emphasize : icon_tertiary)
      .fontWeight(FontWeight.Medium)
      .fontSize(TabTitleFontSize(this.widthBp, this.heightBp))
      .transition(customAnimationUtil.isTranslate(this.uiConfig))
  }
  .width('100%').height('100%')
  .padding({ top: 8 })
}

@Builder
TabContentBuilder(index: number) {
  if (index == 0)      { Home() }
  else if (index == 1) { ProxyPage() }
  else if (index == 2) { ConfigurationPage() }
  else                 { MorePage() }
}
```

## 3. 断点配置表（位置/方向/宽高自适应）

标签栏的每个属性都是一张 `{宽断点} × {高断点}` 表（见 `responsive-layout.md` 的 `BreakpointFunction2D`）。手机（sm）始终底部横排，平板/PC（lg/xl）始终侧边竖排：

```ts
/** 标签栏位置：sm 底部(End)，md 横屏/小平板侧边(Start)，lg/xl 侧边 */
export const TabBarPosition = BreakpointFunction2D<number>({
  ['sm']: {['hsm']: BarPosition.End,   ['hmd']: BarPosition.End,   ['hlg']: BarPosition.End},
  ['md']: {['hsm']: BarPosition.Start, ['hmd']: BarPosition.End,   ['hlg']: BarPosition.End},
  ['lg']: {['hsm']: BarPosition.Start, ['hmd']: BarPosition.Start, ['hlg']: BarPosition.Start},
  ['xl']: {['hsm']: BarPosition.Start, ['hmd']: BarPosition.Start, ['hlg']: BarPosition.Start},
})

/** 是否竖排（侧边） */
export const TabBarVertical = BreakpointFunction2D<boolean>({
  ['sm']: {['hsm']: false, ['hmd']: false, ['hlg']: false},
  ['md']: {['hsm']: true,  ['hmd']: false, ['hlg']: false},
  ['lg']: {['hsm']: true,  ['hmd']: true,  ['hlg']: true },
  ['xl']: {['hsm']: true,  ['hmd']: true,  ['hlg']: true },
})

/** 高度：避让底部导航条版本 vs 不避让版本 */
export const TabBarHeight = BreakpointFunction2D<string>({
  ['sm']: {['hsm']: '57vp', ['hmd']: '57vp', ['hlg']: '57vp'},
  ['md']: {['hsm']: '100%', ['hmd']: '57vp', ['hlg']: '57vp'},
  ['lg']: {['hsm']: '100%', ['hmd']: '100%', ['hlg']: '100%'},
  ['xl']: {['hsm']: '100%', ['hmd']: '100%', ['hlg']: '100%'},
})
export const TabBarAvoidHeight = BreakpointFunction2D<string>({
  ['sm']: {['hsm']: '67vp', ['hmd']: '77vp', ['hlg']: '77vp'},
  ['md']: {['hsm']: '100%', ['hmd']: '77vp', ['hlg']: '77vp'},
  ['lg']: {['hsm']: '100%', ['hmd']: '100%', ['hlg']: '100%'},
  ['xl']: {['hsm']: '100%', ['hmd']: '100%', ['hlg']: '100%'},
})
```

## 4. 官方 Tabs 关键属性补充

本项目用自定义 `tabBar`（`@Builder`），但官方还提供内置样式与布局能力，按需取用：

| 能力 | API | 说明 |
|---|---|---|
| 内置底部页签样式 | `.tabBar(new BottomTabBarStyle(icon, text))` | 系统标准底部页签（图标+文字），含选中态 |
| 内置子页签样式 | `.tabBar(new SubTabBarStyle(text))` | 顶部文字子页签 |
| 标签栏布局模式 | `.barMode(BarMode.Fixed / BarMode.Scrollable, options)` | Fixed 均分；Scrollable 超出可滑动（页签多时用） |
| 切换动画时长 | `.animationDuration(300)` | BottomTabBarStyle 默认 0（无动画），其他默认 300 |
| 切换动画形式 | `.animationMode(AnimationMode.CONTENT_FIRST)` | 先加载目标页内容再播切换动画 |
| 翻页动画曲线 | `.animationCurve(curves.springMotion())` | 自定义切页曲线 |
| 标签栏毛玻璃 | `.barOverlap(true).barBackgroundBlurStyle(BlurStyle.COMPONENT_THICK)` | TabBar 叠在内容上并模糊 |
| 分隔线 | `.divider({ strokeWidth, color } \| null)` | TabBar 与内容间分隔线 |
| 渐隐 | `.fadingEdge(true)` | 页签超容器宽度时末端渐隐 |
| 鼠标滚轮翻页 | `.pageFlipMode(PageFlipMode.xxx)` | PC 场景 |

> `barOverlap(true)` 时 TabBar 默认模糊材质为 `BlurStyle.COMPONENT_THICK`，可与沉浸光感配合（见 `immersive-and-light-effects.md`）。本项目当前 `barOverlap(false)`，模糊统一交给根 Tabs 的 `foregroundBlurStyle` 处理。

## 5. 2in1 / PC 窗口模式

PC 自由窗口模式下隐藏系统标题栏并自绘窗口控制按钮（最大/最小/关闭）：

```ts
// EntryAbility.onWindowModeChange
windowClass.setWindowDecorVisible(false)            // 隐藏默认标题栏
windowClass.setWindowTitleButtonVisible(false, false, false)
windowClass.setTitleAndDockHoverShown(false, false)
AppStorage.setOrCreate('WindowMode', true)
```

```ts
// WindowTopBar：自绘最大化/最小化/关闭
getWindowDecorButtonModel(): FunctionInfo[] {
  return [
    { icon: this.WindowMaximize ? $r('sys.symbol.arrow_down_right_and_arrow_up_left')
                                : $r('sys.symbol.arrowshape_up_left_and_arrowshape_down_right'),
      onClick: async () => { this.WindowMaximize ? this.windowClass.recover() : this.windowClass.maximize() } },
    { icon: $r('sys.symbol.minus'),  onClick: async () => { this.windowClass.minimize() } },
    { icon: $r('sys.symbol.xmark'),  onClick: () => {
        this.uiConfig.exitWindowMode === 1
          ? this.getUIContext()?.getHostContext()?.getApplicationContext().killAllProcesses()
          : this.windowClass.minimize()
      } },
  ]
}
```

## 注意事项

> - `barHeight` 必须用 `bottomRectHeight == 0 ? 普通高 : 避让高` 区分两套值，否则全面屏底部会被系统导航条压住。
> - `scrollable(this.isSecondary ? false : true)`：进入二级路由页后禁用左右滑切页签，避免与页内手势冲突。
> - `onAnimationStart` 里用 `animateTo + springMotion()` 接管切页动画，保证与全应用动画基调一致。
> - 用一个全局 `TabsController`（`indexController`）便于在子页（如 ProxyPage 滑到边界）调用 `changeIndex` 跳回相邻页签。
> - 选中色统一用 `@Provide('icon_emphasize')` 主题色，非选中用三级图标色 `icon_tertiary`，深浅色自动适配。

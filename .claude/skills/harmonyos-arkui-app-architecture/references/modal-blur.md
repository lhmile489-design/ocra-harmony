# 模态体系：bindSheet / CustomDialog + 前景模糊联动

> 本篇结合 `docs/develop-doc` 官方文档校准：`ArkUI/半模态.md`、`ArkUI/弹出窗.md`、`ArkUI/控件/容器类/{半模态面板,弹出框}.md`。

模态分三类：**半模态 `bindSheet`**（设置/配置编辑/提供者/卡片编辑）、**弹窗 `CustomDialog`**（确认/输入/免责声明）、**底层模糊联动**（任何模态打开时根 `Tabs` 前景模糊聚焦）。

> 官方生命周期（bindSheet）：`onWillAppear → onAppear → onWillDisappear → onDisappear`。复杂/冗长流程建议改用全模态 `bindContentCover` 或 Navigation 转场，半模态只用于简单任务面板。

## 1. 前景模糊联动（核心机制）

根 `Tabs` 挂一个受全局布尔量与总开关控制的 `foregroundBlurStyle`：

```ts
// Index.ets 根 Tabs
.foregroundBlurStyle(
  this.isEnableIndexForegroundBlur && this.uiConfig.isBlurr ? BlurStyle.Thin : BlurStyle.NONE,
  { colorMode: ThemeColorMode.SYSTEM, adaptiveColor: AdaptiveColor.DEFAULT, scale: 0.3 }
)
```

- `isEnableIndexForegroundBlur`：根组件 `@Provide('isEnableIndexForegroundBlur')`，子页 `@Consume` 后任意处可改。
- `uiConfig.isBlurr`：用户可关的"背景模糊"总开关。
- **约定**：任何模态/弹窗"打开即 `true`、关闭即 `false`"，形成统一的"模态聚焦"观感。

```ts
// 打开设置半模态时：
this.isShowSettings = true
this.isEnableIndexForegroundBlur = true
// 关闭回调里：
this.isEnableIndexForegroundBlur = false
```

`@CustomDialog` 更优雅，直接在生命周期里开关：

```ts
@CustomDialog
export struct CustomDownloadingDialog {
  @Consume('isEnableIndexForegroundBlur') private isEnableIndexForegroundBlur: boolean
  aboutToAppear(): void   { this.isEnableIndexForegroundBlur = true }
  aboutToDisappear(): void{ this.isEnableIndexForegroundBlur = false }
  // …
}
```

## 2. bindSheet 半模态标准配置

```ts
.bindSheet($$this.isShowSettings, this.SettingsSheet(), {
  detents: [BIND_SHEET_CONTAINER_HEIGHT, SheetSize.LARGE],  // 固定高 + 可上拉放大
  dragBar: false,
  backgroundColor: $r('app.color.background'),
  keyboardAvoidMode: SheetKeyboardAvoidMode.RESIZE_ONLY,    // 键盘弹起时压缩而非顶起
  scrollSizeMode: ScrollSizeMode.CONTINUOUS,
  preferType: SheetType.CENTER,                             // 平板/PC 居中卡片式
  onWillDismiss: () => {
    this.isShowSettings = false
    this.isEnableIndexForegroundBlur = false
    this.SettingsPageInfos.clear()                          // 清模态内路由栈
  }
})

@Builder
SettingsSheet() {
  Column() { Settings() }.width('100%').height('100%')
}
```

带"模态内多级路由"的交互式关闭（配置编辑页）：在二级页时只允许点关闭按钮关闭：

```ts
.bindSheet($$this.isShowConfigAddBindSheet, this.ConfigAddBindSheetBuilder(), {
  detents: [BIND_SHEET_CONTAINER_HEIGHT, SheetSize.LARGE],
  showClose: true,
  preferType: SheetType.CENTER,
  onWillAppear: () => { this.isEnableIndexForegroundBlur = true },
  onWillDismiss: async (dismiss: DismissSheetAction) => {
    // 栈深 <= 0 或点了关闭按钮才真正关闭
    if (this.configAddPageInfos.size() <= 0 || dismiss.reason === DismissReason.CLOSE_BUTTON) {
      dismiss.dismiss()
      this.isShowConfigAddBindSheet = false
      this.isEnableIndexForegroundBlur = false
      this.configAddPageInfos.clear(true)
    }
  },
  onWillSpringBackWhenDismiss: (sb: SpringBackAction) => { sb.springBack() }
})
```

## 3. 欢迎/崩溃页：单 bindSheet 多内容分发

一个 `bindSheet` 通过 `@Builder` 内 `if/else` 复用为多种内容：

```ts
.bindSheet($$this.isShowWelcome, this.WelcomeSheet(), {
  detents: [BIND_SHEET_CONTAINER_HEIGHT],
  showClose: (AppStorage.get<boolean>('crash') === true && !this.uiConfig.isFirstStart) || this.openLinkConfigUrl != '',
  preferType: SheetType.CENTER,
  onWillDismiss: (action: DismissSheetAction) => {
    if (!this.isShowWelcome || action.reason === DismissReason.CLOSE_BUTTON || this.openLinkConfigUrl != '') {
      this.isEnableIndexForegroundBlur = false
      action.dismiss()
    }
  }
})

@Builder
WelcomeSheet() {
  if (AppStorage.get<boolean>('crash') == true && !this.uiConfig.isFirstStart) { CrashPage() }
  else if (this.openLinkConfigUrl != '') { ImportConfigFromURL({ configData: this.currentTouchConfigData }) }
  else { WelcomeUserAgreement() }
}
```

## 4. bindSheet 内嵌 Navigation 的标题栏替代方案

`bindSheet` 内套 `Navigation` 时，NV 自带返回按钮 / 标题栏与 `bindSheet` 的关闭按钮在多设备下对不齐、切换闪烁。解决：`NavDestination.hideTitleBar(true)` 隐藏系统标题栏，改用自定义 `@Builder` 标题栏 `BindSheetTitleCustomBuilder`：

```ts
@Builder
export function BindSheetTitleCustomBuilder(param: BindSheetTitleCustomBuilderParam) {
  Row() {
    if (param.isSubPage) {                       // 子页才显示返回按钮
      Button({ type: ButtonType.Circle }) {
        SymbolGlyph($r('sys.symbol.chevron_left')).fontSize(24).fontColor([$r('sys.color.icon_secondary')])
      }
      .width(40).height(40)
      .backgroundColor($r('app.color.settings_container_background'))
      .onClick(() => { param.pageInfos.pop(true) })
    }
    Column() {
      Text(param.mainTitle).fontWeight(FontWeight.Bold).fontSize(param.mainTitleFontSize).maxLines(1)
      if (param.subTitle) { Text(param.subTitle).fontSize(14).fontColor($r('sys.color.font_secondary')) }
    }
    .alignItems(HorizontalAlign.Start)
    .width(`calc(100% - ${(40 + 10) * (param.menus.length + 1)}vp)`)  // 给菜单 + 返回让位
    // …右侧菜单按钮 ForEach(param.menus)
  }
  .height(BIND_SHEET_TITLE_CONTAINER_HEIGHT + BIND_SHEET_DRAG_BAR_HEIGHT)
  .padding(param.isSubPage ? param.padding : 15)
}
```

## 5. CustomDialog 体系

统一的确认弹窗（横排按钮、主题色确认键）：

```ts
@CustomDialog
export struct CustomConfirmDialog {
  @Consume('icon_emphasize') icon_emphasize: ResourceColor
  title: ResourceStr = 'No Title!'
  controller?: CustomDialogController
  cancel: () => void = () => {}
  confirm: () => void = () => {}
  cancelText: ResourceStr = 'Cancel'
  confirmText: ResourceStr = 'Confirm'

  build() {
    Column({ space: 16 }) {
      Text(this.title).fontSize(20).fontWeight(FontWeight.Bold).fontColor($r('sys.color.font_primary'))
      Row() {
        Button(this.cancelText).width(144).fontColor($r('sys.color.warning')).backgroundColor(Color.Transparent)
          .onClick(() => { this.cancel(); this.controller?.close() })
        Text(' ').width(8)
        Button(this.confirmText).width(144).fontColor($r('sys.color.font_on_primary'))
          .backgroundColor(this.icon_emphasize)                 // 主题色
          .onClick(() => { this.confirm(); this.controller?.close() })
      }.height(40)
    }
  }
}
```

挂载（注意防误触：`TOUCH_OUTSIDE` 不关闭）：

```ts
configCustomDialogController: CustomDialogController = new CustomDialogController({
  builder: CustomConfirmDialog({ title: $r('app.string.delete_current_configuration'),
    cancel: () => { this.isEnableIndexForegroundBlur = false; this.deleteConfig() },
    confirm: () => { this.isEnableIndexForegroundBlur = false } }),
  cancel: () => { this.isEnableIndexForegroundBlur = false },
  autoCancel: true,
  alignment: DialogAlignment.Center,
  width: 328,
  backgroundColor: $r('app.color.list_item_background_color'),
})
// 打开：this.configCustomDialogController?.open(); this.isEnableIndexForegroundBlur = true
```

其他可复用弹窗：`theCustomDialog`（单值文本输入，单/多行）、`KVCustomDialog`（键值输入）、`theRowCustomDialog`（横排自定义左按钮）、`DisclaimerCustomDialog`（免责声明/更新日志）。

## 6. 长按上下文菜单 + 预览（bindContextMenu）

配置列表项长按弹出菜单，带图片预览缩放动画：

```ts
.bindContextMenu(this.isShowMenu && this.currentTouchConfigData.configId == item.configId, this.ctxMenuBuilder(item), {
  preview: MenuPreviewMode.IMAGE,
  previewAnimationOptions: { scale: [1.0, 1.1] },
  placement: Placement.BottomRight,
  aboutToAppear: () => { if (this.uiConfig.isVibrate) customVibrator.vibratorTriggerOfHapticClockTimer() },
  aboutToDisappear: () => { this.isShowMenu = false }
})
.gesture(LongPressGesture().onAction(() => { this.currentTouchConfigData = item; this.isShowMenu = true }))
.onMouse((e) => { if (e.action == MouseAction.Press && e.button == MouseButton.Right) { /* 右键也弹 */ } })
```

> 官方补充（`弹出窗.md`）：
> - `bindContextMenu` **设了预览图 → 有蒙层（模态）**；`bindMenu` 或未设预览图 → 无蒙层（非模态）。
> - 菜单振动（API 18+）：`{ hapticFeedbackMode: HapticFeedbackMode.ENABLED }`，需 `ohos.permission.VIBRATE` 且用户开启触感反馈。
> - 指定位置弹出（API 20+）：`{ anchorPosition: { x, y } }` 相对绑定组件左上角，可覆盖在组件上。
> - 子窗事件透传（API 20+）：`{ modalMode: ModalMode.TARGET_WINDOW }` 阻断菜单周围事件。
> - 菜单生命周期：`aboutToAppear → onAppear → aboutToDisappear → onDisappear`。

## 7. 嵌套滚动（半模态内放 List/Scroll）

bindSheet 内容区放滚动容器时，需给容器设嵌套滚动属性，才能与档位切换正确联动（本项目 List 均如此配置）：

```ts
@Builder SheetBuilder() {
  Column() {
    List({ space: '10vp' }) { /* ForEach items */ }
      .nestedScroll({
        scrollForward:  NestedScrollMode.PARENT_FIRST,   // 上滑：先扩展面板档位，无档位再滚内容
        scrollBackward: NestedScrollMode.SELF_FIRST,     // 下滑：先滚内容，到顶再收面板
      })
  }
}
// detents 多档位：[SheetSize.MEDIUM, SheetSize.LARGE, 600]
```

## 8. 中轴避让（2in1 瀑布窗）

半模态/菜单自 API 14/18 起支持中轴避让，2in1 瀑布模式默认开启：

```ts
.bindSheet($$this.isShow, this.myBuilder(), {
  preferType: SheetType.CENTER,
  enableHoverMode: true,                          // 是否避让中轴
  hoverModeArea: HoverModeAreaType.TOP_SCREEN     // 避让后显示在上半屏 / BOTTOM_SCREEN
})
```

## 注意事项

> - **`bindSheet` 内的 `Navigation` 一律 `hideTitleBar(true)` + 自绘标题栏**，否则返回按钮与关闭叉号不在同一水平线、切换时闪烁。
> - `detents: [固定高, SheetSize.LARGE]` 支持半屏 → 全屏上拉；`preferType: SheetType.CENTER` 在平板/PC 上呈居中卡片。
> - `keyboardAvoidMode: SheetKeyboardAvoidMode.RESIZE_ONLY` 避免键盘把整个 sheet 顶飞。
> - 模态关闭务必同时：复位 `isEnableIndexForegroundBlur=false` + `pathStack.clear()` 清模态内路由。
> - 弹窗防误触：`onWillDismiss` 里对 `DismissReason.TOUCH_OUTSIDE` 不做 `dismiss()`，只允许按钮/返回关闭。
> - 模糊作用在根 `Tabs`（前景模糊 `foregroundBlurStyle`），不是给每个模态单独加背板，统一且省事。
> - **声明 `onWillDismiss` 后所有关闭行为（侧滑/关闭按钮/点蒙层/下拉）都必须调 `dismiss()` 才生效**，否则关不掉；可按 `DismissReason`（`SLIDE_DOWN`/`CLOSE_BUTTON`/`TOUCH_OUTSIDE`/`PRESS_BACK`）选择性放行。无二次确认/自定义关闭需求时不要用 `onWillDismiss`。
> - 二次确认：在 `onWillDismiss` 里弹 `showAlertDialog`，用户确认后再 `DismissSheetAction.dismiss()`；配合 `onWillSpringBackWhenDismiss` 的 `springBack()` 控制下滑回弹。
> - 半模态内嵌 `UIExtension` 时不支持再拉起半模态/弹窗。

# UI/UX 设计系统：主题色 / 深浅色 / token / 通用组件

## 1. 多主题色（CustomTheme + onWillApplyTheme）

7 套主题色，每套实现 `CustomTheme`，运行时一键切换。主题色统一暴露为 `iconEmphasize`。

```ts
// AppThemeManager.ets
import { CustomColors, CustomTheme } from '@ohos.arkui.theme'
import { HashMap } from '@kit.ArkTS'

class YellowAppThemeColors implements CustomColors {
  iconEmphasize: ResourceColor = $r('app.color.theme_color_main_yellow')
}
class YellowAppTheme implements CustomTheme { public colors = new YellowAppThemeColors() }
// …blue / catBlue / red / purple / pink / green 同理

export type CustomThemeName =
  'blueAppTheme' | 'catBlueAppTheme' | 'yellowAppTheme' | 'redAppTheme' |
  'purpleAppTheme' | 'pinkAppTheme' | 'greenAppTheme';

let _MAP = new HashMap<CustomThemeName, CustomTheme>()
_MAP.set('yellowAppTheme', new YellowAppTheme())
// …
export const CUSTOM_THEME_MAP = _MAP
```

切换 + 注入：

```ts
// 切换（页面 build 前调用）
import { ThemeControl } from "@kit.ArkUI"
export function Xb_ChangeThemeColor(name: CustomThemeName) {
  ThemeControl.setDefaultTheme(CUSTOM_THEME_MAP.get(name))
}
// Index.aboutToAppear: Xb_ChangeThemeColor(this.uiConfig.themeColor)

// 注入到全局 Provide，供所有组件取用
onWillApplyTheme(theme: Theme) {
  this.icon_emphasize = theme.colors.iconEmphasize        // @Provide('icon_emphasize')
  Xb_Global.icon_emphasize = theme.colors.iconEmphasize   // 子模块同步
}
```

组件用主题色：`@Consume('icon_emphasize') icon_emphasize: ResourceColor` → 选中态、确认按钮、单选/开关选中色全用它。

## 2. 深浅色（资源限定目录同名覆盖）

`resources/base/element/color.json` 放浅色，`resources/dark/element/color.json` 放**同名**深色，系统按当前模式自动选取。代码只引 `$r('app.color.xxx')`，零分支。

```jsonc
// base/element/color.json（浅色）
{ "color": [
  { "name": "background",           "value": "#F1F3F5" },
  { "name": "container_background", "value": "#FFFFFFFF" },
  { "name": "settings_container_background", "value": "#E6E8E9" },
  { "name": "theme_color_main_yellow", "value": "#ff9926" },
  { "name": "home_card_background", "value": "#0D000000" },
  { "name": "shadow",               "value": "#1A000000" }
]}
```

```jsonc
// dark/element/color.json（深色，同名覆盖）
{ "color": [
  { "name": "background",           "value": "#FF000000" },
  { "name": "container_background", "value": "#1A1A1A" },
  { "name": "settings_container_background", "value": "#1A1A1A" },
  { "name": "theme_color_main_yellow", "value": "#ff9926" },
  { "name": "home_card_background", "value": "#26FFFFFF" },
  { "name": "shadow",               "value": "#1AFFFFFF" }
]}
```

主动切换深浅色模式：

```ts
Xb_ColorModeManager.setThemeColorMode(context, this.uiConfig.darkMode)  // SYSTEM/LIGHT/DARK
// 监听系统变化：onConfigurationUpdate 里更新 AppStorage('currentColorMode')
```

## 3. 设计 token（颜色 + 尺寸常量集中）

- **颜色** 全在 `color.json`，命名语义化：`background`（页背景）、`container_background`（卡片/容器）、`settings_container_background`（次级容器/图标按钮底）、`theme_color_main_*`（主题候选色）、`home_card_background`、`shadow`、`divider`。
- **系统色** 用 `$r('sys.color.font_primary/font_secondary/icon_primary/icon_secondary/icon_tertiary/font_on_primary)` 保证深浅色一致性。
- **尺寸常量** 在 `Constants.ets`：`BORDER_RADIUS_20`（统一圆角）、`TAB_CONTENT_TITLE_HEIGHT=56`、`TAB_CONTENT_TITLE_FONT_SIZE=30`、`BIND_SHEET_CONTAINER_HEIGHT=684`、`FONT_SIZE_14/16`、`ANIMATION_DURATION_300` 等。
- **布局尺寸** 走 `index_layout_length.json`（`integer`）：如悬浮按钮 `vp_proxy_not_start_button_width=50`、`vp_proxy_started_button_width=150`，代码 `$r('app.integer.vp_proxy_not_start_button_width')`。

## 4. 通用列表行组件（统一观感）

`Common.ets` 抽取了一组复用行组件，统一圆角 20、容器色、点击动效。圆角/底色统一靠 `@Extend(Row) RowStyle()`：

```ts
@Extend(Row)
function RowStyle() {
  .width('100%').borderRadius(20).constraintSize({ minHeight: 53 })
  .padding({ left: 12, right: 12, top: 6, bottom: 6 })
  .backgroundColor($r('app.color.container_background'))
}
```

| 组件 | 用途 | 关键点 |
|---|---|---|
| `skipRowList` | 跳转行（图标+标题+副标题+右箭头） | `tips` 支持 `@BuilderParam` 自定义提示；实验功能标 `ExperimentalFunction()` |
| `toggleRowList` | 开关行 | `toggle` 用 `@BuilderParam`，开关选中色 `icon_emphasize` |
| `menuRowList` | 菜单行 | `menu`/`tips` 均可 `@BuilderParam` 注入 |
| `checkoutRowListItem` | 多选行 | 圆形 `Checkbox`，`hitTestBehavior(None)` 让点击落到整行 |
| `Nothing` | 空状态 | `doc` 图标 + "暂无 XX"，带入场转场 |
| `ButtonBuilder` | 圆形图标按钮 | 40×40，窗口模式透明底，`clickEffect` |

示例（跳转行）：

```ts
skipRowList({
  icons: item.icons, name: item.name, title: item.title, subtitle: item.subtitle, isPrimaryIcons: true
})
// 副标题溢出按 uiConfig.stringDisplayIndex 决定省略号 or 折两行
```

## 5. 悬浮主操作按钮（RoundButton）

右下角悬浮的代理启停/测速按钮，启动态展开显示计时文本，带阴影与位置切换动画：

```ts
@Component
export struct RoundButton {
  @Consume('icon_emphasize') icon_emphasize: ResourceColor
  @Prop Switch: boolean
  @Prop SubText: string          // 计时文本
  @Prop Icon1: Resource; @Prop Icon2: Resource

  build() {
    Column() {
      Row() {
        Stack() { SymbolGlyph(this.Switch ? this.Icon1 : this.Icon2).fontSize(24).fontColor([Color.White]) }
          .width($r('app.integer.vp_proxy_not_start_button_height')).height($r('app.integer.vp_proxy_not_start_button_height'))
        Text(this.SubText).fontSize(20)
          .fontColor(this.Switch ? Color.White : Color.Transparent)  // 透明度控显隐，避免 visibility 延迟
      }.width('100%')
    }
    .borderRadius(100)
    .backgroundColor(this.icon_emphasize)
    .shadow({ radius: 10, color: this.icon_emphasize, offsetY: 4, type: ShadowType.BLUR })
    .width(this.Switch ? $r('app.integer.vp_proxy_started_button_width') : $r('app.integer.vp_proxy_not_start_button_width'))
    .height($r('app.integer.vp_proxy_not_start_button_height'))
    .clip(true)
    .animation({ duration: this.uiConfig.animationSpeed, curve: curves.springMotion() })
    .transition(customAnimationUtil.isSlideSwitch(this.uiConfig))
    .clickEffect(customAnimationUtil.isClickEffect(this.uiConfig))
  }
}
```

> 悬浮按钮会遮挡列表末项，列表用 `.contentEndOffset(CONTENT_END_OFFSET_150)` 预留底部空间。

## 6. SymbolGlyph 图标规范

- 一律用系统 Symbol 字体 `$r('sys.symbol.xxx')`（如 `house_fill`/`gearshape`/`square_and_pencil`/`plus`/`xmark`/`chevron_right`/`trash_fill`），不用 emoji 当图标。
- 颜色用数组：`.fontColor([this.icon_emphasize])`；分层渲染 `.renderingStrategy(SymbolRenderingStrategy.MULTIPLE_OPACITY)`。
- 菜单项图标用 `SymbolGlyphModifier($r('sys.symbol.xxx')).fontSize(...).fontColor([...])`。
- 一级图标用 `sys.color.icon_primary`，强调用主题色 `icon_emphasize`，三级用 `icon_tertiary`。

## 7. 外观设置项（数据驱动 UI）

设置页"外观"用一份配置数组描述所有可选项，UI 遍历渲染，选择即写 `uiConfig`：

```ts
export const AppearanceList: AppearanceListItemProp[] = [
  { title: $r('app.string.dark_mode'), children: [
      { title: $r('app.string.follow_system'), colorMode: ThemeColorMode.SYSTEM },
      { title: $r('app.string.always_light'),  colorMode: ThemeColorMode.LIGHT },
      { title: $r('app.string.always_dark'),   colorMode: ThemeColorMode.DARK } ] },
  { title: $r('app.string.theme_color'), children: [
      { title: $r('app.string.star_river_blue'), customThemeName: 'blueAppTheme', startSymbolFontColor: [$r('sys.color.icon_emphasize')] },
      { title: $r('app.string.yellow'),          customThemeName: 'yellowAppTheme', startSymbolFontColor: [$r('app.color.theme_color_main_yellow')] },
      /* …其余主题 */ ] },
  { title: $r('app.string.animation_speed'), children: [
      { title: $r('app.string.fast') }, { title: $r('app.string.normal') },
      { title: $r('app.string.low') },  { title: $r('app.string.close') } ] },
  /* 悬浮按钮位置 / 字符显示偏好 / 退出窗口行为 … */
]
```

## 注意事项

> - 业务色全部 token 化进 `color.json`，深色放 `dark/` 同名覆盖；绝不在 `.ets` 写死十六进制（主题候选色除外，它们本就是 token）。
> - 主题强调色统一走 `@Provide('icon_emphasize')`，切主题只改一个值，全局响应。
> - 圆角统一 `BORDER_RADIUS_20`，容器色统一 `container_background`，页背景统一 `background` —— 视觉一致性的关键。
> - 图标全用 `sys.symbol.*`，禁用 emoji；图标尺寸/字号走断点函数，避免不同设备图标大小错乱。
> - 文本溢出策略由 `uiConfig.stringDisplayIndex` 全局控制（省略号 vs 折行），在通用行组件里统一处理。

---
name: harmonyos-markdown-contextmenu
description: >-
  HarmonyOS ArkUI 实战技巧（通用，可用于任意鸿蒙项目）：①第三方原生 Markdown 渲染库 @luvi/lv-markdown-in 的安装与使用；
  ②Markdown / 任意文字的深色模式适配（mediaquery 检测 + lvText/lvCode 主题 + 强制重渲染）；
  ③鸿蒙官方 bindContextMenu 长按上下文菜单（全屏模糊预览 MenuPreviewMode.IMAGE）的两种签名、与自定义拖拽手势的冲突及解法。
  触发：markdown 渲染、聊天/富文本展示、深色模式文字不适配、长按菜单、收藏/添加桌面菜单、长按全屏模糊、bindContextMenu、ResponseType.LongPress、lvMarkdownIn。
---

# HarmonyOS Markdown 渲染 / 深色模式适配 / bindContextMenu 实战

## 何时加载（When to load）

- 当需要在 ArkUI 原生渲染 Markdown（不用 WebView）时加载。
- 当需要实现 `bindContextMenu` 长按菜单（含全屏模糊预览）时加载。
- 当 Markdown 内容深色模式下显示异常时加载。

## 何时不加载 / 边界（Boundaries）

- 通用深色模式切换（`setColorMode`）→ 用 `harmonyos-immersive-light` 的 `references/dark-mode-and-compat.md`。
- 系统级长按菜单与拖拽动效 → 同时参考 `harmonyos-animation-gesture`。

---

> 适用于任意 HarmonyOS NEXT（ArkTS / ArkUI）项目。以下为已通过 hvigor 构建验证的可复用方案。

---

## 一、第三方原生 Markdown 库 `@luvi/lv-markdown-in`

ArkTS 原生 Markdown 渲染引擎（**不依赖 WebView**），支持 CommonMark + GFM（标题/列表/代码块/表格/链接等）。

### 1.1 安装

```bash
# DevEco 内置终端（ohpm 在 DevEco/tools 下，普通 PowerShell 可能找不到）
ohpm install @luvi/lv-markdown-in
```

或手动在根 `oh-package.json5` 的 `dependencies` 加入后 Sync：

```json5
"dependencies": {
  "@luvi/lv-markdown-in": "^3.4.3"
}
```

> 会自动拉取传递依赖 `@luvi/html2md`、`@cangjie-tpc/formula_hybrid`。最新版本可查 ohpm 仓库 `https://ohpm.openharmony.cn/ohpm/@luvi/lv-markdown-in`。

### 1.2 基本渲染

```typescript
import { lvMarkdownIn } from '@luvi/lv-markdown-in';

// 在 build() 里像普通组件一样调用（@Component struct，非 @Builder）
Column() {
  lvMarkdownIn({ text: this.markdownContent })
}
.constraintSize({ maxWidth: '82%' })  // 代码块/表格较宽，气泡场景放宽 maxWidth
```

- `lvMarkdownIn({ text })` 是 3.x **已 deprecated 但仍可用**的简单组件，适合静态展示（如 AI 回复气泡）。
- 新版推荐 `Markdown` 组件 + `MarkdownController`（功能更强：流式增量、代码高亮主题、点击回调），按需迁移。

### 1.3 流式 / 打字机场景的性能要点（重要）

聊天打字机效果**不要**每帧都用 markdown 重新解析（每 16ms re-parse 整段会卡顿）：

- **流式进行中**：用普通 `Text(this.streamingContent)` 纯文本逐字显示。
- **回复完成固化后**：才用 `lvMarkdownIn({ text })` 渲染最终 markdown。

---

## 二、Markdown / 文字的深色模式适配

### 2.1 坑：`context.config.colorMode` 不可靠

"跟随系统"模式下，`AbilityContext.config.colorMode` 可能返回 `COLOR_MODE_NOT_SET` 而非解析后的 `DARK`，导致判断深色失败、文字仍为黑色。

### 2.2 正解：用 `mediaquery` 检测真实生效的深浅色

```typescript
import { mediaquery } from '@kit.ArkUI';
import { lvText, lvCode } from '@luvi/lv-markdown-in';

private darkListener: mediaquery.MediaQueryListener | null = null;
@State renderKey: number = 0;   // 用于强制重渲染

aboutToAppear(): void {
  this.darkListener = this.getUIContext().getMediaQuery().matchMediaSync('(dark-mode: true)');
  this.applyMarkdownTheme(this.darkListener.matches);   // 初始
  this.darkListener.on('change', (res: mediaquery.MediaQueryResult) => {
    this.applyMarkdownTheme(res.matches);
    this.renderKey++;                                    // 触发已渲染内容重建
  });
}

aboutToDisappear(): void {
  this.darkListener?.off('change');
}

private applyMarkdownTheme(isDark: boolean): void {
  // lvText/lvCode 是全局单例，setTextColor 只接受 hex 字符串（不能传 $r()）
  lvText.setTextColor(isDark ? '#FFFFFF' : '#000000');
  lvCode.setTheme(isDark ? 'dark' : 'light');   // Theme 类型仅 'light' | 'dark'
}
```

### 2.3 让已渲染的 markdown 在切换深浅色时换色

`lvText.setTextColor` 是全局单例，**改它不会让已经渲染的 lvMarkdownIn 实例自动重绘**。解决：在 `ForEach` 的 key 里拼上 `renderKey`，主题切换时 `renderKey++` 使 key 变化、强制重建：

```typescript
ForEach(this.messages, (m: ChatMessage) => {
  ListItem() { /* lvMarkdownIn({ text: m.content }) */ }
}, (m: ChatMessage) => `${m.id}_${this.renderKey}`)   // key 含 renderKey
```

### 2.4 普通文字/输入框适配

- 普通 `Text`/`TextInput` 直接用带深色变体的资源色：`.fontColor($r('app.color.font_main_color'))`、`.placeholderColor($r('app.color.font_third_color'))`（`color.json` 的 `base` 与 `dark` 同名覆盖，自动切换）。
- 不要写死 `#000000`/`Color.Black`。

---

## 三、官方 `bindContextMenu` 长按上下文菜单（全屏模糊预览）

效果：长按元素 → 系统自动产生**全屏高斯模糊** + 被按元素**悬浮放大预览** + 弹出菜单（如「收藏应用 / 添加到桌面」）。这是参考图那种 iOS 风格长按菜单的原生实现。

### 3.1 两种签名

```typescript
// 形式 A：响应类型触发（推荐，长按/右键自动弹出，带全屏模糊预览）
.bindContextMenu(this.MenuBuilder(), ResponseType.LongPress, {
  preview: MenuPreviewMode.IMAGE,                 // 关键：自动截图悬浮预览 + 全屏模糊
  previewAnimationOptions: { scale: [1.0, 1.05] }
})

// 形式 B：受控显隐（boolean）
.bindContextMenu(this.isShow, this.MenuBuilder(), { /* options */ })
```

> ️ **形式 B（受控 boolean）通常不渲染全屏模糊预览**；要全屏模糊必须用**形式 A（ResponseType.LongPress + preview: MenuPreviewMode.IMAGE）**。

### 3.2 菜单 Builder

```typescript
@Builder
MenuBuilder() {
  Menu() {
    MenuItem({ content: '收藏应用', startIcon: $r('sys.symbol.star') })
      .onClick(() => { /* ... */ })
    MenuItem({ content: '添加到桌面', startIcon: $r('sys.symbol.plus_square_on_square') })
      .onClick(() => { /* ... */ })
  }
  .width(200)
}
```

### 3.3 与"长按拖拽"的根本冲突 ️

`bindContextMenu(ResponseType.LongPress)` 和自定义的 `GestureGroup(Sequence, LongPressGesture, PanGesture)` **共用长按手势会互相抢占**：
- 两者都挂同一节点 → 菜单弹不出（手势赢）或闪一下消失。
- 不能用 `.gesture(cond ? g : undefined)`（`.gesture()` 不接受 undefined）。
- 受控式 `bindContextMenu(boolean,...)` 又拿不到全屏模糊。

**解法：用 `if/else` 渲染两套节点，按"模式"分离**（推荐做法）：

```typescript
ForEach(list, (item, index) => {
  if (this.isEditMode) {
    // 编辑态：只挂拖拽手势，无菜单
    GridItem() { Card({ editing: true }) }
      .gesture(GestureGroup(GestureMode.Sequence,
        LongPressGesture({ duration: 150 }).onAction(...),
        PanGesture({ distance: 0 }).onActionStart(...).onActionUpdate(...).onActionEnd(...)
      ))
  } else {
    // 普通态：只挂长按菜单（全屏模糊）
    GridItem() { Card({ editing: false }) }
      .bindContextMenu(this.MenuBuilder(item), ResponseType.LongPress, {
        preview: MenuPreviewMode.IMAGE
      })
  }
}, (item) => item.id.toString())
```

通过显式「编辑态」开关切换，两个能力都保留、互不冲突。

### 3.4 拖拽中关闭已弹出的菜单

若确需在同一节点协调，拖拽 `PanGesture.onActionStart` 里可调用全局 `ContextMenu.close()` 关闭菜单。

### 3.5 多个 bindSheet / bindContextMenu 不要叠在同一节点

同一组件叠多个 `bindSheet`（或多个 `$$` 双向绑定）会互相错乱（点击无反应/弹错）。**拆到不同子节点**，或合并为单个 sheet 用 `sheetType` 状态切换内容。

---

## 四、避坑速查

| 现象 | 原因 | 解法 |
|---|---|---|
| markdown 文字深色模式仍黑色 | `config.colorMode` 返回 NOT_SET；或全局色已改但实例未重绘 | 用 `mediaquery` 检测 + `renderKey` 强制重建 |
| `lvCode.setTheme('github-dark')` 报类型错 | `Theme` 仅 `'light'|'dark'` | 传 `'dark'`/`'light'` |
| 长按菜单弹不出/闪退 | 与自定义长按手势冲突 | if/else 分两套节点 |
| 长按无全屏模糊 | 用了受控 boolean 形式 | 改 `ResponseType.LongPress` + `MenuPreviewMode.IMAGE` |
| `sys.symbol.xxx` 资源 not found | 该符号在当前 SDK 不存在 | 换已验证符号 / 用 Image / 用 unicode（如 ``） |
| `.gesture(cond ? g : undefined)` 报错 | `.gesture()` 不接受 undefined | if/else 分支渲染 |

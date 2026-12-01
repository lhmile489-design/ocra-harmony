# 深色模式 / TabBar 模糊 / 输入法沉浸 参考

> 本文件为 `harmonyos-immersive-light/SKILL.md` 的补充细节，覆盖不依赖 API 26 / UIDesignKit 的沉浸式场景。

---

## 1. 深色模式三态切换

### 1.1 应用级颜色模式设置

```typescript
// 来源：实现深色模式功能/entry/src/main/ets/viewmodel/ColorModeChangeFunctions.ets
import { ConfigurationConstant, common } from '@kit.AbilityKit';

// 跟随系统（默认，推荐）
export const setAutoColorMode = (context: common.UIAbilityContext) => {
  context.getApplicationContext()
    .setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET);
};

// 强制深色
export const setDarkColorMode = (context: common.UIAbilityContext) => {
  context.getApplicationContext()
    .setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_DARK);
};

// 强制浅色
export const setLightColorMode = (context: common.UIAbilityContext) => {
  context.getApplicationContext()
    .setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT);
};
```

### 1.2 资源目录结构（深色颜色/图片覆盖）

```
entry/src/main/resources/
  base/
    element/color.json    → 浅色模式颜色（所有颜色的默认值）
    media/icon.png        → 浅色模式图片
  dark/
    element/color.json    → 深色模式颜色（同名 key 覆盖 base）
    media/icon.png        → 深色模式图片（可选，需要时提供）
```

**color.json 示例**：

```json
// base/element/color.json
{
  "color": [
    { "name": "page_bg", "value": "#F1F3F5" },
    { "name": "card_bg", "value": "#FFFFFF" },
    { "name": "text_primary", "value": "#000000" }
  ]
}

// dark/element/color.json（同名键覆盖）
{
  "color": [
    { "name": "page_bg", "value": "#1A1A1A" },
    { "name": "card_bg", "value": "#2C2C2E" },
    { "name": "text_primary", "value": "#FFFFFF" }
  ]
}
```

**组件中使用**（系统自动选取当前模式对应值）：

```typescript
Column()
  .backgroundColor($r('app.color.page_bg'))   // 无需代码判断深/浅色

Text('标题')
  .fontColor($r('app.color.text_primary'))
```

### 1.3 常见陷阱

| 陷阱 | 正确做法 |
|------|---------|
| 硬编码 `Color.White` | 改用 `$r('app.color.card_bg')` |
| 硬编码 `'#FFFFFF'` | 改用资源引用 `$r('app.color.xxx')` |
| `setColorMode` 期望改系统全局 | `setColorMode` 只影响本应用，不改系统全局颜色 |
| 自定义弹窗内硬编码颜色 | 弹窗内容也需要用 `$r()` token，否则深色下不生效 |
| 没有 `dark/media/` 图片 | 若图片需深色版本，须在 `dark/media/` 下提供同名文件 |

---

## 2. TabBar 背景模糊（不依赖 HDS，API 12+ 可用）

```typescript
// 来源：TabBar背景模糊效果/entry/src/main/ets/pages/HomePage.ets
@StorageProp('bottomRectHeight') bottomRectHeight: number = 0;

Tabs() {
  // TabContent...
}
.barPosition(BarPosition.End)
.barOverlap(true)                             // 关键：TabBar 浮悬于内容上方
.barBackgroundBlurStyle(BlurStyle.Thin)       // 毛玻璃效果（无需 UIDesignKit）
// 内容区需补底部 padding，否则最后一项被 TabBar 遮挡
.safeAreaPadding({
  bottom: this.getUIContext().px2vp(this.bottomRectHeight)
})
```

**BlurStyle 可选档位**（从弱到强）：

| BlurStyle | 效果 | 适用场景 |
|-----------|------|---------|
| `BlurStyle.THIN` | 轻度模糊 | TabBar（推荐） |
| `BlurStyle.REGULAR` | 中度模糊 | 悬浮卡片 |
| `BlurStyle.THICK` | 较强模糊 | 弹窗背景 |
| `BlurStyle.BACKGROUND_THIN` | 背景轻度 | 背景层模糊 |

> **`barOverlap` + `barBackgroundBlurStyle` 是 API 12+ 的普通 Tabs 能力**，不依赖 `@kit.UIDesignKit`，任意项目可用。

---

## 3. 输入法沉浸模式（KeyboardAvoidMode）

```typescript
// 来源：输入法应用沉浸模式/（示例项目）

// EntryAbility 设置全屏（已在安全区章节覆盖）
windowClass.setWindowLayoutFullScreen(true);

// ① 让内容区自动跟随键盘弹起（expandSafeArea）
Column() {
  // 聊天输入框等...
}
.expandSafeArea([SafeAreaType.KEYBOARD])    // 键盘弹起时内容区自动适配

// ② 或设置键盘避让模式
this.getUIContext().setKeyboardAvoidMode(KeyboardAvoidMode.OFFSET);
// KeyboardAvoidMode.RESIZE  → 压缩内容区高度（适合固定布局表单）
// KeyboardAvoidMode.OFFSET  → 整个页面内容上移（适合聊天/输入场景）
```

**选择指南**：

| 场景 | 推荐方案 |
|------|---------|
| 表单页（输入框在中部） | `KeyboardAvoidMode.RESIZE` + `expandSafeArea([SafeAreaType.KEYBOARD])` |
| 聊天页（输入框在底部） | `KeyboardAvoidMode.OFFSET` |
| 输入法皮肤/键盘应用 | `setWindowLayoutFullScreen(true)` + `expandSafeArea([KEYBOARD])` |

---

## 来源（Sources）

- `实现深色模式功能/entry/src/main/ets/viewmodel/ColorModeChangeFunctions.ets`
- `TabBar背景模糊效果/entry/src/main/ets/pages/HomePage.ets`
- `输入法应用沉浸模式/`（KeyboardAvoidMode + expandSafeArea）

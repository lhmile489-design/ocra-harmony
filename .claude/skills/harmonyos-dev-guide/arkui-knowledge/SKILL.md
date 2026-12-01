---
name: arkui-knowledge
description: >-
  Load this skill when answering ArkUI UI questions or when writing/modifying ArkUI components, layouts,
  state-driven UI, rendering control, navigation, dialogs, interactions, component APIs, or ArkUI declarative UI in .ets files.
  触发：ArkUI / Grid布局 / Grid嵌套 / 自定义弹窗 / openCustomDialog / ComponentContent / 计时器 / TextTimer / TabBar模糊 / barOverlap / barBackgroundBlurStyle / 组件示例 / 弹窗选型
  场景：Grid嵌套List联动滚动、openCustomDialog弹窗、TextTimer自定义计时器、TabBar毛玻璃沉浸效果、人机验证图形弹窗。
---

# ArkUI Knowledge

Use this skill for ArkUI UI knowledge and implementation guidance. It helps answer ArkUI questions and helps agents write correct, polished ArkUI code on the first pass.

## When to load

Load this skill when the task involves:

- ArkUI components, component modifiers, component nesting, or declarative UI structure.
- Layout with `Column`, `Row`, `Stack`, `Flex`, `Grid`, `List`, `Scroll`, `Tabs`, or `TabContent`.
- UI state refresh with `@State`, `@Prop`, `@Link`, `@Local`, `@Param`, `@Provide`, `@Consume`, or related decorators.
- Rendering control with `ForEach`, `LazyForEach`, conditional UI, builders, or reusable UI blocks.
- Navigation, dialogs, toast prompts, menus, gestures, animation, visual styling, or UI quality.
- Writing or modifying `.ets` files that render visible ArkUI surfaces.

Do not load this skill for:

- Plain ArkTS syntax restrictions with no UI component concern; use `arkts-grammar-standards`.
- Build or type errors after compilation fails; use `arkts-error-fixes`.
- Runtime crashes, white screens, jscrash logs, or uncaught exceptions; use `arkts-runtime-fix`.
- New project creation or empty project initialization; use `deveco-create-project`.

## Responsibilities

- Explain ArkUI concepts, APIs, component choices, and correct usage.
- Guide page and component structure while preserving the current project style.
- Prevent high-frequency ArkUI mistakes before code is written.
- Improve UI quality: visible required text, clickable required controls, stable layout, state refresh, and minimal unrelated edits.
- Keep ArkUI guidance separate from ArkTS language restrictions and post-build error repair.

## Before answering or coding

1. Identify the ArkUI topic: component, layout, state, rendering, navigation, dialog, interaction, animation, or visual quality.
2. For questions, answer directly, then add the correct usage, common trap, and applicable boundary.
3. For code changes, read the target `.ets` file first. Keep the existing state-management style, navigation style, directory style, and business flow.
4. Check the relevant reference before using a high-risk API:
   - `references/component-cookbook.md`
   - `references/api-guardrails.md`
   - `references/common-mistakes.md`
   - `references/ui-quality-checklist.md`
5. If a component signature, enum, callback parameter, or modifier owner is unclear and the local references do not cover it, inspect official/project documentation or existing project usage before writing code.

## ArkUI component guardrails

- `Tabs` can contain `TabContent` directly. Build tabs with `Tabs(...) { TabContent() { ... }.tabBar(...) }`.
- Do not pass a `builder` object into `TabContent`; use `TabContent()` and set the label with `.tabBar(...)`.
- `ForEach` and `LazyForEach` key generators should return a stable string key from the item. Avoid `void` keys and index keys for business data.
- Place ArkUI state decorators only on component member declarations with the correct V1 or V2 decorator family. Do not mix V1 and V2 decorators in one component.
- Do not invent modifier names. Use full ArkUI names including `.backgroundColor()`, `.borderRadius()`, `.fontSize()`, and `.fontColor()`.
- Match modifiers to component owners. For example, text modifiers belong on `Text`, image fitting belongs on `Image`, and layout alignment differs by container.
- Prefer the existing navigation approach in the project. Do not replace router, `Navigation`, or custom app routers without a clear requirement.
- For dialogs, toast prompts, navigation, and animation, prefer valid UI context usage when the current project already follows that pattern.

## Common mistakes

Read `references/common-mistakes.md` before implementing UI with tabs, lists, decorators, dialogs, navigation, or custom builders.

High-risk mistakes to avoid:

- `TabContent` with a fake object parameter.
- `Tabs` containing direct non-`TabContent` children.
- `ForEach` key generator with a block body that does not return a string.
- `@State` on top-level variables, local variables, plain classes, or component inputs.
- `@ComponentV2` using V1 decorators including `@State`.
- Component modifiers borrowed from web, Android, other UI frameworks, or CSS shorthand.
- Dialog button fields with the wrong key names.
- Required UI text hidden by layout, overlay, tiny size, or unreachable navigation.

## UI quality checklist

Use `references/ui-quality-checklist.md` before finalizing UI work. At minimum:

- Required labels, buttons, cards, tabs, and dialog text are visible on the target screen.
- Required clicks update state, open the dialog, switch the tab, navigate, or show the expected response.
- New UI fits the current page density, spacing, color, and component style.
- Layout has stable dimensions where dynamic content could otherwise shift or overlap.
- The change is limited to files needed by the UI request.

## Boundaries with other skills

- Use `arkts-grammar-standards` for ArkTS language rules, TypeScript-to-ArkTS differences, template literals, dynamic property access, object literal typing, and syntax compliance.
- Use `arkts-error-fixes` only after compilation reports errors or when directly fixing build/type failures.
- Use `arkts-runtime-fix` for runtime stack traces, white screens, uncaught exceptions, and jscrash logs.
- Use `deveco-create-project` for project initialization.
- Do not perform state-management migration unless the user explicitly asks for that migration.

---

## 来自示例项目的补充（蒸馏自官方 Demo）

### Grid 嵌套 List 联动滚动

实现"固定 Grid 头部 + 可滚动 List 列表"嵌套滚动，核心是外层 `Scroll` + 内层 `List` 各持一个 `Scroller`，通过 `onScrollFrameBegin` 协调滚动方向。

```typescript
// 来源：基于Grid的嵌套混合布局/entry/src/main/ets/pages/GridNestListIndex.ets
@State listPosition: number = ScrollPosition.start;   // 0=start, 1=center, 2=end
@State scrollPosition: number = ScrollPosition.start;
private scrollerForScroll: Scroller = new Scroller();
private scrollerForList: Scroller = new Scroller();

Scroll(this.scrollerForScroll) {
  Column() {
    GridComponent({ gridData: featureGridData })  // 固定 Grid 头部
    List({ scroller: this.scrollerForList }) {
      ForEach(otherGridDataList, ...)
    }
    .edgeEffect(EdgeEffect.None)
    .onScrollFrameBegin((offset: number) => {
      // 列表未到顶且页面已到底，拦截列表继续向上（由外层Scroll接手）
      if (this.scrollPosition === ScrollPosition.end &&
          (this.listPosition != ScrollPosition.start || offset > 0)) {
        return { offsetRemain: offset };  // 传给List处理
      } else {
        this.scrollerForScroll.scrollBy(0, offset);  // 交给外层Scroll
        return { offsetRemain: offset };
      }
    })
  }
}
```

> **陷阱**：Grid 在 Scroll 内部必须固定或动态计算高度，否则嵌套滚动完全失效。动态计算公式：行数 × 行高 + (行数-1) × rowsGap + 上下padding。
> 来源：`基于Grid的嵌套混合布局/entry/src/main/ets/view/GridComponent.ets`

### openCustomDialog + ComponentContent（推荐弹窗模式）

替代旧 `@CustomDialog` 的无侵入弹窗方案，支持动态更新内容：

```typescript
// 来源：自定义弹窗选型与开发/entry/src/main/ets/utils/PromptActionClass.ets
// 1. 在 aboutToAppear 中预创建（不可在字段初始化时创建）
contentNode = new ComponentContent(getUIContext, wrapBuilder(customDialogComponent));

// 2. 打开弹窗
uiContext.getPromptAction().openCustomDialog(contentNode, options);

// 3. 动态更新弹窗内容（无需关闭重开）
contentNode.update(new Params(newData));

// 4. 关闭弹窗（关闭后必须 dispose() 防内存泄漏）
uiContext.getPromptAction().closeCustomDialog(contentNode)
  .then(() => { contentNode.dispose(); });
```

**弹窗选型速查**：
- 纯文字提示（Toast）→ `getPromptAction().showToast()`
- 操作列表/底部面板 → `uiContext.openBindSheet()` + `SheetSize.MEDIUM`
- 模态确认/内容弹窗 → `openCustomDialog` + `ComponentContent`
- 路由型弹窗（支持返回栈）→ `NavDestinationMode.DIALOG`

> 来源：`自定义弹窗选型与开发/entry/src/main/ets/pages/Index.ets`，`PromptActionClass.ets`

**陷阱**：
- `ComponentContent` 必须在 `aboutToAppear` 中创建，字段初始化时 `getUIContext()` 未绑定会报错。
- `closeCustomDialog` 后务必调用 `.dispose()` 释放节点，否则内存泄漏。

### TextTimer + ContentModifier 自定义计时器

```typescript
// 来源：自定义计时器/entry/src/main/ets/viewmodel/TextTimerModifier.ets

// 实现 ContentModifier 接口自定义计时器外观
export class TextTimerModifier implements ContentModifier<TextTimerConfiguration> {
  applyContent(): WrappedBuilder<[TextTimerConfiguration]> {
    return wrapBuilder(buildTextTimer);
  }
}

@Builder
function buildTextTimer(config: TextTimerConfiguration) {
  Column() {
    Text(config.isCountDown ? getCountDownTime(config.elapsedTime) : getCountUpTime(config.elapsedTime))
      .fontSize(48)
  }
}

// 使用（双计时器 Stack 叠加，通过 zIndex 切换可见）
Stack() {
  TextTimer({ isCountDown: false, controller: this.countUpController })
    .contentModifier(this.myTimerModifier)
    .zIndex(this.isCountUp ? 1 : 0)
  TextTimer({ isCountDown: true, count: this.countDown * 1000, controller: this.countDownController })
    .contentModifier(this.myTimerModifier)
    .zIndex(this.isCountUp ? 0 : 1)
}
```

> **陷阱**：`TextTimer.elapsedTime` 单位是 1/100 秒（非毫秒），除以 100 才得到秒数。
> 来源：`自定义计时器/entry/src/main/ets/pages/Timer.ets`

### TabBar 背景模糊（barOverlap + barBackgroundBlurStyle）

```typescript
// 来源：TabBar背景模糊效果/entry/src/main/ets/pages/HomePage.ets
Tabs() { ... }
  .barPosition(BarPosition.End)
  .barOverlap(true)                                    // 浮悬于内容上方
  .barBackgroundBlurStyle(BlurStyle.Thin)              // 毛玻璃效果
  .safeAreaPadding({ bottom: this.getUIContext().px2vp(this.bottomRectHeight) })  // 必须补底部 padding
```

> **陷阱**：`barOverlap(true)` 时内容延伸到 TabBar 下方，**必须**为内容区设置底部 padding 或 safeAreaPadding，否则最后一项内容被 TabBar 遮挡。`barBackgroundBlurStyle` 需配合 `barOverlap(true)` 才有视觉效果。

### 来源（Sources）

- `基于Grid的嵌套混合布局/entry/src/main/ets/`（Grid嵌套List联动滚动）
- `自定义弹窗选型与开发/entry/src/main/ets/`（openCustomDialog弹窗选型）
- `自定义计时器/entry/src/main/ets/`（TextTimer + ContentModifier）
- `TabBar背景模糊效果/entry/src/main/ets/`（barOverlap + barBackgroundBlurStyle）
- `基于Text和弹窗实现人机验证/entry/src/main/ets/`（ComponentContent图形验证码）
- `基于ArkUI实现常用组件示例效果/products/phone/src/main/ets/`（@ComponentV2 多端组件）

---
name: harmonyos-page-architecture
description: >-
  鸿蒙 ArkUI 页面架构与生成规范：Navigation 路由注册、主页面(Tab)与二级页面布局骨架、
  沉浸光感(systemMaterialEffect/GRADIENT_BLUR)统一配方、大屏宽度约束、响应式断点、
  SVG 图标生成规则、入场动效、ArkTS 编译铁律。适用于任何鸿蒙应用的页面生成。
  触发：新建页面 / 新增二级页 / 加路由 / 写 .ets 页面 / 沉浸光感 / 标题栏 /
  页面骨架 / NavDestination / 大屏适配 / 生成图标 / SVG 图标 / 统一 UI / 鸿蒙页面模板。
keywords: >-
  鸿蒙, HarmonyOS, ArkUI, 页面架构, Navigation, 路由, NavPathStack, HdsNavDestination,
  沉浸光感, systemMaterialEffect, GRADIENT_BLUR, 标题栏, titleBar, 二级页面,
  ToolPageBody, 响应式布局, 大屏适配, SVG图标, 入场动效, ArkTS编译, 页面模板, 页面骨架
---

# 鸿蒙页面架构与生成规范

## 何时加载（When to load）

- 当需要新建一个符合统一规范的 ArkUI 页面（NavDestination、标题栏、沉浸光感）时加载。
- 当需要给 Navigation 添加新的路由页面时加载。
- 当需要大屏/折叠屏宽度约束、响应式断点适配时加载（与 `harmonyos-cross-device` 互补）。

## 何时不加载 / 边界（Boundaries）

- 应用整体架构（Tabs + Navigation 框架）→ 用 `harmonyos-arkui-app-architecture`。
- 多端响应式布局（GridRow 断点）→ 用 `harmonyos-cross-device`。
- 沉浸光感细节（API 26 UIDesignKit）→ 用 `harmonyos-immersive-light`。

---

> 本技能是**照着抄就能生成统一风格页面**的 playbook，适用于任何鸿蒙应用的页面生成。

## 核心原则

1. **骨架优先**：二级页统一用 A 类（工具页 `ToolPageBody`）或 B 类（富页面 `Stack>Scroll>Column`），不自造骨架。
2. **沉浸光感只在标题栏/底栏/胶囊**：`systemMaterialEffect` 仅用于这三个位置，列表项逐帧模糊会严重掉帧。
3. **宽度统一靠 `constraintSize` + 居中**：手机满宽、平板/折叠屏居中不撑满，不用百分比硬编码。
4. **颜色全走 Design Token**：用 `$r('app.color.xxx')` 资源引用，深色模式靠 base/dark 同名覆盖，禁用 `if(isDark)`。
5. **SVG 优先，禁 emoji**：图标统一 SVG + `$r('app.media.xxx')`，品牌入口图标用统一底板规格。
6. **路由注册两步缺一不可**：`import` + `pageMap` 分支，漏一步 `pushPathByName` 就报"找不到路由"。

---

## 1. 心智模型（先建立全局认知）

- 全应用**唯一 `@Entry` 真入口**是主页面容器（如 `pages/Index.ets`）：内含 Tab 导航 + `@Provide('pageStack') NavPathStack`（二级页路由栈）。
- **主页面（Tab 页）**：写在业务模块目录下，由主入口的 Tab 容器挂载，**不注册路由**。
- **二级页面（路由页）**：通过 `pageStack.pushPathByName('路由名', 参数)` 进入，在主入口的路由分发函数注册。
- **二级页面有两种骨架**：
  - **A 类（工具页，推荐默认）**：`HdsNavDestination` + `ToolPageBody`（骨架封装，最省事）。
  - **B 类（富页面）**：`HdsNavDestination` + 自定义 `Stack>Scroll>Column`（需要顶部概览卡 / 入场动效 / 大屏宽度约束时）。
- 两类**共用同一套 `.titleBar(...)` 沉浸光感配方**（见 3）。

---

## 2. 文件创建规范

| 页面类型 | 放置目录 | 命名 | 是否注册路由 |
|---|---|---|---|
| 主页面（Tab） | `features/<模块>/` | PascalCase，与 struct 同名 | 否（在 Tab 容器挂载） |
| 二级路由页 | `features/<模块>/XxxPage.ets` | PascalCase + Page 后缀 | **是**（3） |
| 公共组件 | `widgets/` 或 `components/` | PascalCase | 否 |
| 数据/接口层 | `data/` 或 `api/` | PascalCase + Api | 否 |

> **按需替换**：`features/`、`widgets/`、`data/` 等目录名按项目实际结构调整。

**创建规则**：
- 一个 `.ets` 一个主 struct，`@Component` 必加；作为路由页/Tab 页再加 `@Entry`。
- 文件头写简短中文注释（功能说明）。
- 新建后建议用工具验证括号平衡；IDE 诊断仅供参考（`@kit.UIDesignKit` 误报已知）。

---

## 3. Navigation 路由（新增二级页必做的两步）

二级页**必须**在主入口（如 `pages/Index.ets`）同步两处，否则 `pushPathByName` 报"找不到路由"：

### 步骤 1：顶部加 import
```typescript
import XxxPage from '../features/<模块>/XxxPage';
```

### 步骤 2：在路由分发函数 `pageMap(url, params)` 加分支
```typescript
} else if (url === 'XxxPage') {
  XxxPage()
}
```

### 跳转方式
```typescript
// 无参数页
this.pageStack.pushPathByName('XxxPage', null);

// 带参数页
const p: Record<string, number | string> = {};
p['id'] = 0;
this.pageStack.pushPathByName('DetailPage', p);

// 需要回调
this.pageStack.pushPathByName('EditPage', data, (r: PopInfo) => {
  // 处理返回结果
});
```

### 接收参数（在二级页内）
```typescript
@Consume('pageStack') pageStack: NavPathStack;
aboutToAppear(): void {
  const params = this.pageStack.getParamByName('XxxPage') as Xxx[];
}
```

> 需要登录的页面：进页前或 `aboutToAppear` 校验登录态（如 `AppStorage.get('isLoggedIn')`），未登录跳登录页。

---

## 4. 沉浸光感统一配方（所有二级页标题栏照抄）

这是「统一效果」的核心。**A/B 两类骨架都用这一段** `.titleBar(...)`：

```typescript
import { HdsNavDestination, HdsNavDestinationTitleMode, ScrollEffectType, hdsMaterial } from '@kit.UIDesignKit';
import { LengthMetrics } from '@kit.ArkUI';

// build() 里 HdsNavDestination 的尾链：
.titleBar({
  avoidLayoutSafeArea: true,
  style: {
    scrollEffectOpts: {
      enableScrollEffect: true,
      scrollEffectType: ScrollEffectType.GRADIENT_BLUR,   // 渐变模糊，边界柔和
      blurEffectiveStartOffset: LengthMetrics.vp(0),
      blurEffectiveEndOffset: LengthMetrics.vp(0)
    },
    systemMaterialEffect: {
      materialType: hdsMaterial.MaterialType.ADAPTIVE,     // 自适应材质
      materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE
    },
    originalStyle: {
      contentStyle: {
        backIconStyle: {
          backgroundColor: Color.Transparent,
          iconColor: $r('sys.color.icon_primary')
        }
      }
    }
  },
  content: { title: { mainTitle: '页面标题' } }
})
.titleMode(HdsNavDestinationTitleMode.MINI)
.expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
```

### 沉浸光感铁律
- `systemMaterialEffect` **只能**用于 `HdsNavDestination/HdsNavigation` 的 `titleBar`、Tab 底栏。**不能**套到普通 Column/Stack/图标芯片。
- **筛选/分类胶囊**（未选中态）用 `uiMaterial.ImmersiveMaterial`，选中态切回纯色品牌色（见 7）。
- **禁止**给列表/网格每个小项加 `backgroundBlurStyle`（逐帧模糊 = 严重掉帧）。
- 小图标/卡片要"高级感"用**布局态**手段：`linearGradient` 微渐变 + 0.5vp 细描边 + 容器级 `shadow`（仅少量大卡）。

---

## 5. 二级页骨架 · A 类（工具页，默认首选）

最省事：用 `ToolPageBody` 封装好的滚动骨架。

```typescript
/**
 * XXX 工具页
 */
import { HdsNavDestination, HdsNavDestinationTitleMode, ScrollEffectType, hdsMaterial } from '@kit.UIDesignKit';
import { LengthMetrics } from '@kit.ArkUI';
import { ToolPageBody, ToolCard } from '<项目路径>/ToolPageScaffold';
import { StandardButton } from '<项目路径>/StandardButton';

@Component
@Entry
export default struct XxxPage {
  @Consume('pageStack') pageStack: NavPathStack;
  @State title: string = 'XXX 工具';

  build() {
    HdsNavDestination() {
      ToolPageBody({
        hasBottomBar: false,        // 有分段按钮底栏时 true
        contentPadding: 16,
        content: (): void => this.ContentBuilder()
      })
    }
    .titleBar({ /* 4 沉浸光感配方，mainTitle: this.title */ })
    .titleMode(HdsNavDestinationTitleMode.MINI)
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }

  @Builder
  ContentBuilder(): void {
    Column({ space: 16 }) {
      ToolCard({ content: (): void => this.CardInner() })
      StandardButton({ text: '开始', onClickAction: (): void => this.doAction() })
    }
    .width('100%')
    .constraintSize({ maxWidth: 600 })   // 大屏内容不撑满
  }

  @Builder CardInner(): void { /* ... */ }
  doAction(): void { /* ... */ }
}
```

> **按需替换**：`ToolPageBody`、`ToolCard`、`StandardButton` 为项目自有的封装组件路径。如项目无对应组件，需自行实现或替换。

**A 类禁止**：
-  自写 `Stack>Scroll>Column>TitleBarSpacer`（ToolPageBody 已封装）
-  在 ToolPageBody 内再套 Scroll
-  内容 Column 用 `justifyContent(FlexAlign.Center)`

---

## 6. 二级页骨架 · B 类（富页面：概览卡 + 入场动效 + 大屏宽度约束）

需要顶部大卡 / 分组 / 入场动效 / 严格宽度约束时用。

```typescript
import { HdsNavDestination, HdsNavDestinationTitleMode, ScrollEffectType, hdsMaterial } from '@kit.UIDesignKit';
import { LengthMetrics } from '@kit.ArkUI';
import { TitleBarSpacer } from '<项目路径>/TitleBarSpacer';

@Component
@Entry
export default struct XxxRichPage {
  @Consume('pageStack') pageStack: NavPathStack;
  @State appeared: boolean = false;          // 入场动效开关

  aboutToAppear(): void {
    this.loadAll();
    this.getUIContext()?.animateTo({ duration: 480, curve: Curve.Friction }, () => {
      this.appeared = true;
    });
  }

  async loadAll(): Promise<void> { /* 多接口并发 */ }

  build() {
    HdsNavDestination() {
      Stack({ alignContent: Alignment.Top }) {
        Scroll() {
          Column() {
            TitleBarSpacer()                 // 顶部标题栏占位

            Column() {
              // ====== 你的内容（卡片 / 分组 / 列表）======
              Blank().width('100%').height(60)   // 底部留白（防遮挡）
            }
            .width('100%')
            .constraintSize({ maxWidth: 520 })   // 富页面统一最大宽度 520
            .padding({ left: 16, right: 16 })
            .opacity(this.appeared ? 1 : 0)              // 入场：淡入
            .translate({ y: this.appeared ? 0 : 20 })    // 入场：上移
            .animation({ duration: 460, curve: Curve.Friction })
          }
          .width('100%')
          .alignItems(HorizontalAlign.Center)   // 让 maxWidth 内容在大屏居中
        }
        .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
        .scrollBar(BarState.Off)
        .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.bg_color'))     // 按需替换背景色 token
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    }
    .titleBar({ /* 4 沉浸光感配方 */ })
    .titleMode(HdsNavDestinationTitleMode.MINI)
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }
}
```

**标准卡片**（B 类内常用）：
```typescript
Column({ space: 16 }) { /* ... */ }
  .width('100%')
  .padding(18)
  .borderRadius(20)                                   // 大卡 20，普通卡 12/14
  .backgroundColor($r('app.color.card_bg'))           // 按需替换卡片背景 token
  .shadow({ radius: 20, color: 'rgba(0,0,0,0.06)', offsetX: 0, offsetY: 6 })  // 仅少量大卡用
```
> 左强调竖条为可选视觉母题，按项目设计决定是否采用。

---

## 7. 筛选/分类胶囊（沉浸光感的正确用法）

未选中=沉浸光感材质，选中=纯色品牌色。

```typescript
import { uiMaterial } from '@kit.ArkUI';

Button(this.selected ? '已选' : '未选')
  .height(36)
  .borderRadius(18)
  .backgroundColor(this.selected ? $r('app.color.brand_color') : Color.Transparent)  // 按需替换品牌色
  .fontColor(this.selected ? Color.White : $r('app.color.text_secondary'))
  .systemMaterial(this.selected ? undefined : new uiMaterial.ImmersiveMaterial({
    style: uiMaterial.ImmersiveStyle.ULTRA_THIN,
    interactive: true,                 // true=按压有点光源弹性反馈
    lightEffect: { color: undefined }
  }))
```

---

## 8. 宽度与响应式

| 场景 | 约束 | 说明 |
|---|---|---|
| 二级页富内容（B 类） | `.constraintSize({ maxWidth: 520 })` + 父 `alignItems(HorizontalAlign.Center)` | 手机满宽、平板/折叠屏居中不撑满 |
| 工具页内容（A 类） | `.constraintSize({ maxWidth: 600 })`（可选） | 表单类略宽 |
| 登录/注册/改资料 | `constraintSize(maxWidth)` + 居中 | 统一居中 |
| 左右内边距 | `padding({ left: 16, right: 16 })` | 统一 16vp |
| 主页面（Tab） | 响应式断点 sm/md/lg | 手机底部 Tab、平板/折叠侧栏 |

**断点参考**：`sm <600vp`（手机，底部 Tab）/ `md 600~840`（侧栏）/ `lg ≥840`（侧栏）。布局切换用 `if/else`，不用 `.visibility(None)`。

---

## 9. SVG 图标生成规则

图标统一用 SVG，放 `resources/base/media/<name>.svg`，代码用 `$r('app.media.<name>')` 引用。
**禁止用 emoji 当图标**。命名 snake_case。

### 9.1 品牌底板图标（快捷方式 / 入口图标）
特征：**48×48 viewBox · 圆角底板 · 白色前景主体 · 品牌色点缀**。模板：
```xml
<svg width="48" height="48" viewBox="0 0 48 48" fill="none" xmlns="http://www.w3.org/2000/svg">
  <rect width="48" height="48" rx="14" fill="#品牌色"/>           <!-- 按需替换品牌色 -->
  <!-- 白色前景：用 rect / path / circle 画工具的极简轮廓 -->
  <rect x="13" y="15" width="22" height="15" rx="5" fill="#FFFFFF"/>
  <path d="M18 29h6l-7 6z" fill="#FFFFFF"/>
  <!-- 点缀用品牌色 -->
  <circle cx="19" cy="22.5" r="1.9" fill="#品牌色"/>
</svg>
```
规则：①底板永远 `48x48 + rx=14 + 品牌色`；②前景纯白极简几何（2~5 个图元）；③点缀只用品牌色；④不用渐变/阴影/外部字体；⑤居中、留白 ~13px 边距。

### 9.2 功能图标（网格/列表）
特征：**1024×1024 viewBox · 单/双 path · 单色填充**（iconfont 风格）。
- 直接用图标库导出的 1024 viewBox SVG。
- 图标底色用品牌浅色纯填充，**不要**给每个图标加模糊/渐变/阴影。

### 9.3 系统图标
- 通用语义图标优先 `SymbolGlyph($r('sys.symbol.xxx'))`，自动深浅色适配。

---

## 10. 颜色 / 按钮 / 字体 / 间距速查

| 类别 | 规范 | 说明 |
|------|------|------|
| 颜色 | 只用 `$r('app.color.xxx')` token | 禁硬编码色值；深色靠 base/dark 覆盖 |
| 主按钮 | `height 48 / borderRadius 12 / 品牌色底 / 白字 / width 100%` | 禁用态=`品牌色 + .opacity(0.5)`，禁用灰色 |
| 字体 | 大标题 22 Bold / 区块 16 Medium / 正文 14 / 辅助 12 / 强调数字 34~56 Bold | 禁用非标准字号 (13/15) |
| 间距 | 8vp 网格系统 | 卡片内边距 16、卡片间距 16、圆角 卡片 12·大卡 20·胶囊 16 |
| 按钮禁止 | `borderRadius(25/22/20)`、`height(50)`、`width('90%')` | 统一用标准值 |

> **按需替换**：品牌色、背景色、文字色等 token 名称按项目 Design System 调整。

---

## 11. ArkTS 编译铁律（生成代码必守）

- 所有 `@Builder` 方法、普通方法**必须显式标注返回类型**（`@Builder Foo(): void`）——否则 10605090。
- 不要把 `.titleBar()` 等 UI 属性对象抽成独立 `export const`——否则 10605038。
- `Blank()` 只能在 `Column/Row/Flex` 内，不能在 `Scroll` 与 `.scrollBar()` 之间——否则 10905201。
- `@Entry` 的 `build()` 根节点必须是容器组件——否则 10905210。
- `$r(...)` 返回 `Resource`，不能赋给 `string` 字段；只在 `.backgroundColor()/.fontColor()` 等属性方法处用。
- 提取组件后检查文件头有无游离 `*/`；建议用工具验证括号平衡。

---

## 12. 标准执行流程

1. **定位**：确认页面类型（A 类工具页 / B 类富页面），确定放哪个模块目录。
2. **建文件**：写页面文件（含文件头中文注释）；显式标注所有方法返回类型。
3. **套骨架**：A 类用 5 模板；B 类用 6 模板（含入场动效）。
4. **贴 titleBar**：原样粘 4 沉浸光感配方，改 `mainTitle`。
5. **宽度统一**：B 类 `constraintSize({ maxWidth: 520 })` + 父 `alignItems(Center)`；padding 16。
6. **颜色/按钮/字体**：全走 10 的 Design Token 与标准。
7. **图标**（如需）：按 9 规则生成/引用 SVG（品牌入口图标必用 48×48+rx14 底板）。
8. **注册路由**：3 两步（import + 路由分发分支）。
9. **登录态**（如需）：`aboutToAppear` 校验登录状态。
10. **验证**：建议工具检查括号平衡 → 以 DevEco hvigor 构建为准（忽略 `@kit.UIDesignKit` 误报）。

---

## 13. 检查清单

- [ ] 用了正确骨架（A=ToolPageBody / B=Stack+Scroll+Column+TitleBarSpacer），没混用
- [ ] titleBar 用了 4 沉浸光感配方（GRADIENT_BLUR + ADAPTIVE 材质）
- [ ] B 类有 `maxWidth: 520` + 居中 + 入场动效；内容有底部 Blank/留白
- [ ] 颜色全 `$r()` Design Token；按钮符合标准；禁用态品牌色+opacity(0.5)
- [ ] 沉浸光感只在 titleBar/底栏/胶囊；列表项无逐项 blur
- [ ] 图标是 SVG（品牌入口图标 48×48+rx14 底板），无 emoji
- [ ] 路由已注册（import + 路由分发）；跳转 `pushPathByName`
- [ ] 所有方法显式返回类型
- [ ] `$r()` 未赋给 `string` 字段
- [ ] 无硬编码色值、无 `if(isDark)` 判断

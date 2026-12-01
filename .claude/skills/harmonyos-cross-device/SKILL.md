---
name: harmonyos-cross-device
description: >-
  HarmonyOS 一次开发多端部署（一多）技能，适用于任意需要手机/平板/折叠屏/2in1 适配的应用。
  覆盖：断点响应式布局（BreakpointSystem + GridRow/GridCol sm/md/lg）、SideBarContainer 平板侧边栏、
  Navigation 平板分栏（NavigationMode.Auto）、折叠屏检测与平行视界、设备自由流转（Ability 迁移）。
  触发：一多 / 一次开发多端 / 响应式布局 / 断点 / BreakpointSystem / GridRow / GridCol /
  折叠屏 / 平行视界 / 自由流转 / 多端适配 / 平板布局 / SideBarContainer / NavigationMode.Auto /
  mediaquery / matchMediaSync / sm md lg 断点 / 分栏 / 手机平板适配。
  场景：同一套代码适配手机/平板/折叠屏、手机单列→平板多列栅格、Navigation 平板左列表右详情分栏、折叠屏展开/折叠响应、跨设备自由流转。
---

# harmonyos-cross-device

> HarmonyOS 一次开发多端部署（一多）专项技能，适用于任意 Stage 模型应用。所有代码来自真实示例项目，标注来源。
> 与 `harmonyos-arkui-app-architecture` 的边界：多端断点/一多适配/流转 → 本技能；单端导航框架/Tabbar/模态弹窗 → `harmonyos-arkui-app-architecture`。

## 何时加载（When to load）

- 当任务涉及同一套代码适配手机（sm）、平板（md）、PC/折叠屏展开（lg）三种形态时加载。
- 当需要使用 `GridRow/GridCol` 的 `sm/md/lg` 断点属性时加载。
- 当需要在平板上实现 Navigation 左列表右详情分栏（`NavigationMode.Auto`）时加载。
- 当需要在平板/PC 实现 `SideBarContainer` 侧边栏时加载。
- 当需要响应折叠屏展开/折叠状态时加载。
- 当需要实现跨设备自由流转（Ability 迁移）时加载。

## 何时不加载 / 边界（Boundaries）

- 若任务是单端（手机）页面的 Navigation/Tabbar 路由结构 → 用 `harmonyos-arkui-app-architecture`。
- 若任务是特定 ArkUI 组件的使用（与多端无关）→ 用 `arkui-knowledge`。

---

## 核心概念：断点三级分治

| 断点 | 宽度范围 | 典型设备 | 推荐布局 |
|------|----------|----------|---------|
| `sm` | < 600vp | 手机竖屏 | 单列、底部 Tabs |
| `md` | 600~840vp | 折叠屏展开、平板竖屏 | 双列、Navigation 分栏 |
| `lg` | ≥ 840vp | 平板横屏、PC、2-in-1 | 多列、侧边栏导航 |

---

## 1. BreakpointSystem 工具类（完整实现）

```typescript
// BreakpointSystem.ets —— 在 EntryAbility 初始化，全局单例
import { mediaquery } from '@kit.ArkUI';

export class BreakpointSystem {
  private currentBreakpoint: string = 'sm';
  private smListener: mediaquery.MediaQueryListener = mediaquery.matchMediaSync('(width < 600vp)');
  private mdListener: mediaquery.MediaQueryListener = mediaquery.matchMediaSync('(600vp <= width < 840vp)');
  private lgListener: mediaquery.MediaQueryListener = mediaquery.matchMediaSync('(width >= 840vp)');

  private updateCurrentBreakpoint(breakpoint: string) {
    if (this.currentBreakpoint !== breakpoint) {
      this.currentBreakpoint = breakpoint;
      AppStorage.setOrCreate('currentBreakpoint', breakpoint);
    }
  }

  public register() {
    this.smListener.on('change', (result: mediaquery.MediaQueryResult) => {
      if (result.matches) this.updateCurrentBreakpoint('sm');
    });
    this.mdListener.on('change', (result: mediaquery.MediaQueryResult) => {
      if (result.matches) this.updateCurrentBreakpoint('md');
    });
    this.lgListener.on('change', (result: mediaquery.MediaQueryResult) => {
      if (result.matches) this.updateCurrentBreakpoint('lg');
    });
  }

  public unregister() {
    this.smListener.off('change');
    this.mdListener.off('change');
    this.lgListener.off('change');
  }
}

// EntryAbility.ts 使用
private breakpointSystem = new BreakpointSystem();

onWindowStageCreate(windowStage: window.WindowStage) {
  this.breakpointSystem.register();
  // ...
}

onDestroy() {
  this.breakpointSystem.unregister();
}
```

**页面中读取断点**：

```typescript
@StorageProp('currentBreakpoint') curBp: string = 'sm';

// 根据断点切换样式
Text('标题')
  .fontSize(this.curBp === 'lg' ? 28 : this.curBp === 'md' ? 24 : 20)
  .padding(this.curBp === 'sm' ? 16 : 24)
```

---

## 2. GridRow / GridCol — 响应式栅格布局

```typescript
// 来源：基于Navigation组件实现模拟登录和注销的场景 + 多设备界面系列

GridRow({
  columns: { sm: 4, md: 8, lg: 12 },
  gutter: {
    x: { sm: 12, md: 16, lg: 24 },
    y: { sm: 12, md: 16, lg: 24 }
  }
}) {
  // 手机全宽、平板半宽、PC 三分之一
  GridCol({ span: { sm: 4, md: 4, lg: 4 } }) {
    // 内容
  }

  // 手机全宽、平板/PC 全宽（跨所有列）
  GridCol({ span: { sm: 4, md: 8, lg: 12 } }) {
    // 横幅内容
  }
}
```

**常用 span 组合速查**：

| 意图 | sm | md | lg |
|------|----|----|-----|
| 全宽 | 4 | 8 | 12 |
| 半宽 | 4 | 4 | 6 |
| 三分之一 | 4 | 4 | 4 |
| 四分之一（平板以上） | 4 | 4 | 3 |

---

## 3. Navigation 平板分栏（推荐做法）

**`NavigationMode.Auto` 会在 md/lg 断点自动切换为左列表+右详情分栏**，是官方推荐的一多导航方案，无需手动判断断点：

```typescript
// 来源：平行视界/entry/src/main/ets/pages/Index.ets
@Provide('pageStack') pageStack: NavPathStack = new NavPathStack();

Navigation(this.pageStack) {
  // 主列表页内容（手机上显示为全页，平板上显示为左侧列表）
  List() {
    ForEach(dataList, (item) => {
      ListItem() {
        Row() { Text(item.title) }
          .onClick(() => {
            // 点击后推入详情页
            this.pageStack.pushPathByName('DetailPage', { id: item.id });
          })
      }
    })
  }
}
.mode(NavigationMode.Auto)   // 宽屏自动分栏，窄屏 Stack 模式
.navBarWidth('40%')          // 左侧列表宽度（分栏时生效）
.navDestination(this.PagesMap)

@Builder
PagesMap(name: string) {
  if (name === 'DetailPage') { DetailPage() }
  // ...
}
```

> **`NavigationMode.Auto` vs 手动断点**：`Auto` 模式下系统自动在宽屏展示分栏，无需写 `if(curBp === 'lg')` 判断，是平板适配的首选方案。

---

## 4. Tabs 手机底部 → 平板侧边自适应

```typescript
// 来源：基于Navigation组件实现模拟登录和注销的场景
@StorageProp('currentBreakpoint') curBp: string = 'sm';

// 便捷 getter（避免重复三目运算）
get isLargeScreen(): boolean { return this.curBp === 'lg' || this.curBp === 'md'; }

Tabs({
  barPosition: this.isLargeScreen ? BarPosition.Start : BarPosition.End
}) {
  TabContent() { /* 首页 */ }.tabBar(this.TabBarBuilder($r('app.media.home'), '首页', 0))
  TabContent() { /* 发现 */ }.tabBar(this.TabBarBuilder($r('app.media.explore'), '发现', 1))
  TabContent() { /* 我的 */ }.tabBar(this.TabBarBuilder($r('app.media.mine'), '我的', 2))
}
.vertical(this.isLargeScreen)         // 平板时侧边竖向排列
.barWidth(this.isLargeScreen ? 80 : '100%')
.barHeight(this.isLargeScreen ? '100%' : 60)
```

---

## 5. SideBarContainer — 平板侧边栏（独立侧边导航）

适用于平板/PC 上显示固定侧边栏 + 主内容区分栏的场景：

```typescript
@StorageProp('currentBreakpoint') curBp: string = 'sm';
@State currentIndex: number = 0;

// sm 时隐藏侧边栏，md/lg 时显示
SideBarContainer(SideBarContainerType.Embed) {
  // 第一个子组件 = 侧边栏内容
  Column() {
    ForEach(navItems, (item: NavItem, index: number) => {
      Row({ space: 12 }) {
        Image(item.icon).width(20).height(20)
          .fillColor(index === this.currentIndex ? $r('sys.color.ohos_id_color_activated') : Color.Gray)
        Text(item.name)
          .fontSize(14)
          .fontColor(index === this.currentIndex ? $r('sys.color.ohos_id_color_activated') : Color.Gray)
      }
      .padding({ left: 16, top: 12, bottom: 12 })
      .width('100%')
      .backgroundColor(index === this.currentIndex ? $r('sys.color.ohos_id_color_list_alert') : Color.Transparent)
      .borderRadius(8)
      .onClick(() => { this.currentIndex = index; })
    })
  }
  .padding(8)

  // 第二个子组件 = 主内容区
  Column() {
    // 根据 currentIndex 展示对应内容页
    if (this.currentIndex === 0) { HomePage() }
    else if (this.currentIndex === 1) { ExplorePage() }
    else { ProfilePage() }
  }
  .layoutWeight(1)  // 必须设 layoutWeight，否则主内容区不填充剩余空间
}
.showSideBar(this.curBp !== 'sm')  // sm 断点隐藏侧边栏
.sideBarWidth(200)
.minSideBarWidth(160)
.maxSideBarWidth(280)
```

---

## 6. 折叠屏检测与适配

```typescript
// 来源：实现Grid网格元素拖拽交换排序能力
import { display } from '@kit.ArkUI';

@State isFoldable: boolean = false;
@State foldStatus: display.FoldStatus = display.FoldStatus.FOLD_STATUS_UNKNOWN;

aboutToAppear() {
  // 初始化折叠状态
  this.isFoldable = display.isFoldable();
  if (this.isFoldable) {
    this.foldStatus = display.getFoldStatus();
    // 监听折叠/展开变化
    display.on('foldStatusChange', (status: display.FoldStatus) => {
      this.foldStatus = status;
      // 根据状态刷新布局参数
      this.updateLayoutForFoldStatus(status);
    });
  }
}

aboutToDisappear() {
  if (this.isFoldable) {
    display.off('foldStatusChange');  // 必须注销，防内存泄漏
  }
}

private updateLayoutForFoldStatus(status: display.FoldStatus) {
  switch (status) {
    case display.FoldStatus.FOLD_STATUS_EXPANDED:
      // 展开态：按 md 断点布局（双列）
      this.columnsTemplate = '1fr 1fr';
      break;
    case display.FoldStatus.FOLD_STATUS_FOLDED:
      // 折叠态：按 sm 断点布局（单列）
      this.columnsTemplate = '1fr';
      break;
    case display.FoldStatus.FOLD_STATUS_HALF_FOLDED:
      // 半折态（悬停模式）：上半屏内容 + 下半屏控制区
      break;
  }
}
```

---

## 7. 平行视界（折叠屏双窗口并行）

平行视界无需特殊代码，只需确保 `Navigation` 使用 `NavigationMode.Stack` 或 `Auto`，系统在折叠屏展开态会自动在右侧窗口渲染新页面：

```typescript
// 来源：平行视界/entry/src/main/ets/pages/Index.ets
Navigation(this.pageStack)
  .mode(NavigationMode.Stack)   // Stack 模式 + 折叠屏展开 = 系统自动平行视界
  .navDestination(this.PagesMap)

// 推入页面时，折叠屏展开态下系统自动在右侧窗口渲染
this.pageStack.pushPathByName('GoodsDetailPage', { id: item.id });
```

---

## 8. 自由流转（跨设备 Ability 迁移）

```typescript
// 发起端：序列化当前状态到 wantParam
class EntryAbility extends UIAbility {
  onContinue(wantParam: Record<string, Object>): AbilityConstant.OnContinueResult {
    // 序列化当前页面状态（只传基本类型或 JSON 字符串）
    wantParam['currentPage'] = 'DetailPage';
    wantParam['itemId'] = this.currentItemId;
    wantParam['scrollY'] = this.currentScrollY.toString();
    return AbilityConstant.OnContinueResult.AGREE;
  }
}

// 接收端：从 want 恢复状态
class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam) {
    if (launchParam.launchReason === AbilityConstant.LaunchReason.CONTINUATION) {
      const page = want.parameters?.['currentPage'] as string;
      const itemId = want.parameters?.['itemId'] as number;
      // 恢复到对应页面和状态
      AppStorage.setOrCreate('continuationPage', page);
      AppStorage.setOrCreate('continuationItemId', itemId);
    }
  }
}
```

---

## 常见陷阱

| 陷阱 | 说明 |
|------|------|
| 断点监听未注销 | `smListener.off('change')` 必须在 `onDestroy` 中调用，否则内存泄漏 |
| `currentBreakpoint` 初始值错误 | 监听器 `on` 注册时不会立即触发回调，需在 register 后主动查一次当前宽度 |
| `SideBarContainer` 主内容区不撑满 | 主内容区必须设 `.layoutWeight(1)` 否则宽度为 0 |
| 折叠屏监听事件名不同 | API 11 以前用 `display.on('change')`；API 11+ 推荐用 `display.on('foldStatusChange')` |
| 自由流转数据须可序列化 | `wantParam` 只支持基本类型（string/number/boolean）和 JSON 字符串，不支持类实例 |
| `NavigationMode.Auto` 分栏宽度 | 分栏最小触发宽度约 600vp，`.navBarWidth()` 只在分栏模式下生效 |
| GridRow 不支持 LazyForEach | `GridRow` 内只能用 `ForEach`，数量多时考虑虚拟化或分页 |

---

## 来源（Sources）

- `一次开发，多端部署-分级导航栏/`（Tabs 断点自适应）
- `基于Navigation组件实现模拟登录和注销的场景/entry/src/main/ets/pages/Index.ets`（GridRow + SideBarContainer）
- `实现Grid网格元素拖拽交换排序能力/entry/src/main/ets/pages/SameItemDrag.ets`（折叠屏检测）
- `平行视界/entry/src/main/ets/pages/Index.ets`（Navigation.Stack + 平行视界）
- `基于自由流转实现社交通讯协同/`（Ability 迁移流转）
- `多设备即时通讯界面/` 等 32-41 多设备界面系列（GridRow/GridCol 布局模式）

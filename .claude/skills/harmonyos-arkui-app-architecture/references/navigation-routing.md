# Navigation + NavDestination 二级路由

> 本篇结合 `docs/develop-doc` 官方文档校准：`Navigation.md`、`ArkUI/Navigation/{页面路由,子页面,分栏开发,跨包路由}.md`。

每个一级 Tab 页内部各挂一棵 `Navigation` 路由树，统一用 `NavPathStack` 做可回退的二级/三级跳转，平板上自动呈现"左列表 / 右详情"分栏。

> 官方要点：API 10 起推荐 `NavPathStack` + `navDestination`（取代 `NavRouter`）；**NavPathStack 与 Navigation 一一对应不可复用**；不要在 `aboutToAppear` 里做栈操作（页面未构建完成会白屏/跳转失败）。

## 1. 路由栈在根组件 Provide、子页 Consume

根 `Index` 为每个一级页声明独立的 `NavPathStack`：

```ts
// Index.ets （根组件）
@Provide('NavPathStack')          pageInfos: NavPathStack = new NavPathStack()          // 更多页
@Provide('NavSettingsPathStack')  SettingsPageInfos: NavPathStack = new NavPathStack()  // 设置页
@Provide('configAddPageInfos')    configAddPageInfos: NavPathStack = new NavPathStack() // 配置编辑（模态内）
@Provide('WelcomeNavPathStack')   welcomePageInfos: NavPathStack = new NavPathStack()   // 欢迎页
```

子页消费同一个栈：

```ts
// MorePage.ets
@Consume('NavPathStack') pageInfos: NavPathStack
```

## 2. 一级页内的 Navigation + 路由表

以 MorePage 为例：`Navigation(this.pageInfos)` + `navDestination(具名 @Builder 路由表)`：

```ts
@Component
struct MorePage {
  @Consume('NavPathStack') pageInfos: NavPathStack
  @Consume isSecondary: boolean
  @StorageLink('isLandscapePhone') isLandscapePhone: boolean = false

  build() {
    Navigation(this.pageInfos) {
      Stack() {
        // …一级内容（标题栏 + 列表）
        List({ space: 10 }) {
          ForEach(this.moreList, (item: moreData, index: number) => {
            ListItem() { skipRowList({ icons: item.icons, title: item.title, isPrimaryIcons: true }) }
              .onClick(() => { this.handleCheck(index) })
          })
        }
      }
    }
    .hideToolBar(true)
    .mode(this.isLandscapePhone ? NavigationMode.Stack : NavigationMode.Auto)  // 手机栈式 / 平板分栏
    .navBarWidth(330)
    .navDestination(this.PagesMap)        // 路由表 @Builder（具名引用，不能内联）
    .width('100%').height('100%')
  }

  // 列表项跳转
  handleCheck(index: number) {
    let itemData = this.moreList[index]
    this.pageInfos.replacePathByName(itemData.name, false)  // replace：保持分栏右侧单页
    this.isSecondary = this.istabletLandscape || this.windowMode ? false : true  // 联动禁用 Tabs 滑动
  }

  //  路由表：name → 目标 NavDestination 组件
  @Builder
  PagesMap(name: string, params: string | ConfigItemData) {
    if (name == 'Log')            { Log() }
    else if (name == 'Resources') { Resources() }
    else if (name == 'Request')   { RequestPage() }
    else if (name == 'Connect')   { Connect() }
    else if (name == 'Overwrite') { Overwrite() }
    else if (name == 'Basic')     { Basic() }
    else if (name == 'DNS')       { DNS() }
    else if (name == 'Network')   { Network() }
    else if (name == 'EditArrayConfig') { ArrayConfigEditor({ params: params as ConfigItemData }) }
    else if (name == 'AccessControl')   { AccessControl() }
    // …其余分支
  }
}
```

跳转 API 速查：

| 操作 | 调用 |
|---|---|
| 入栈（保留历史） | `pageInfos.pushPathByName('Page', param, animated)` |
| 替换栈顶（分栏右侧换页） | `pageInfos.replacePathByName('Page', param, false)` |
| 带类型参数入栈 | `pageInfos.pushDestinationByName('Page', param, animated)` |
| 返回 | `pageInfos.pop(true)` |
| 清空 | `pageInfos.clear()` |
| 栈深 | `pageInfos.size()` |

### NavPathStack 完整 API（官方）

| 类别 | 接口 |
|---|---|
| 跳转 Push | `pushPath` / `pushPathByName` / `pushDestination`(Promise+错误码) / `pushDestinationByName` |
| 带返回回调 | `pushPathByName('p', param, (popInfo) => { popInfo.info.name; popInfo.result })` |
| 返回 Pop | `pop()` / `popToName('p')` / `popToIndex(0)` / `clear()`（清空回根/导航页） |
| 替换 Replace | `replacePath` / `replacePathByName` / `replaceDestination`(Promise+错误码) |
| 删除 Remove | `removeByName('p')` / `removeByIndexes([1])` / `removeByNavDestinationId('1')` |
| 移动 Move | `moveToTop('p')` / `moveIndexToTop(1)` |
| 查询 | `getAllPathName()` / `getParamByIndex(i)` / `getParamByName('p')` / `getIndexByName('p')` / `getPathStack()` |
| 拦截 | `setInterception({ willShow, didShow })` |

> `clear()` 是唯一能"跳回 NavBar 导航页"的方式（NavPathStack 只管 NavDestination，不直接操作 NavBar）。应用在后台时调用栈操作，会在回前台时才刷新。

### 单例跳转（LaunchMode）

```ts
pageInfos.pushPathByName('Detail', param, { launchMode: LaunchMode.MOVE_TO_TOP_SINGLETON })
// MOVE_TO_TOP_SINGLETON：栈中已有则移到栈顶；POP_TO_SINGLETON：移到栈顶并移除其上所有页
// 命中已有页时触发该页的 onNewParam 回调
```

### 路由拦截（鉴权 / 重定向 / 埋点）

```ts
this.pageInfos.setInterception({
  // willShow 比 NavDestination 的 onWillShow 更早，且拦截重定向时不会创建被拦截页
  willShow: (from: NavDestinationContext | 'navBar', to: NavDestinationContext | 'navBar',
             operation: NavigationOperation, animated: boolean) => {
    if (typeof to === 'string') return                  // 目标是导航首页
    const target = to as NavDestinationContext
    if (target.pathInfo.name === 'NeedLogin' && !isLogged()) {
      target.pathStack.pop()
      target.pathStack.pushPathByName('Login', null)    // 重定向
    }
  },
  didShow: (from, to, operation, animated) => { /* 埋点 */ }
})
```

## 3. NavDestination 页面写法

二级页面是 `NavDestination`，自定义返回逻辑用 `onBackPressed` 返回 `true`：

```ts
@Component
struct OfflineDetail {
  @Consume('NavSettingsPathStack') SettingsPageInfos: NavPathStack

  build() {
    NavDestination() {
      TopBuilder({ title: $r('app.string.offline') })   // 自绘标题栏
      // …页面内容
    }
    .hideTitleBar(true)                                  // 隐藏系统标题栏，用自绘的
    .backgroundColor($r('app.color.background'))
    .onBackPressed(() => {
      this.SettingsPageInfos.clear()                     // 自定义返回：清空栈
      return true
    })
  }
}
```

### NavDestination 生命周期（官方完整时序）

```
aboutToAppear（自定义组件，build 前，可改状态）
  → onWillAppear（挂载前，改状态当前帧生效）
  → onAppear（通用，挂载到组件树）
  → onWillShow（布局显示前，页面不可见；切前台不触发）
  → onShown（布局完成显示后）
  → onActive（处于栈顶可操作、无遮挡）
  …运行中…
  → onWillHide（隐藏前；切后台不触发）/ onInactive（非栈顶或被遮挡）
  → onHidden（隐藏后：入栈被压、出栈、或切后台）
  → onWillDisappear（销毁前，转场动画前）
  → onDisAppear（通用，从组件树卸载）
  → aboutToDisappear（自定义组件析构前，不可改状态）
特殊：onResult（被 pop/侧滑返回时收到返回参数）、onNewParam（单例移到栈顶时）
```

### 子页内获取 NavPathStack 的两种官方方式

```ts
// 方式一：onReady 回调拿当前页的导航控制器（推荐）
NavDestination() { /* ... */ }
  .onReady((ctx: NavDestinationContext) => {
    this.navPathStack = ctx.pathStack
    this.pageParam = ctx.pathInfo.param as string      // 同时拿入参
  })

// 方式二：AppStorage 共享（根页 aboutToAppear 存，子页 get）
// 根：AppStorage.setOrCreate<NavPathStack>('navStack', this.navStack)
// 子：stack: NavPathStack = AppStorage.get<NavPathStack>('navStack')!
```

> 本项目用的是"根组件 `@Provide` / 子页 `@Consume`"——同一组件树内最省事，等价于上述方式但无需 onReady。

### 弹窗类型 NavDestination（DIALOG mode）

整页透明、不影响下层标准页生命周期，可叠加显示：

```ts
@Component
struct DialogPage {
  @Consume('NavPathStack') pageStack: NavPathStack
  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.Center }) { /* 居中卡片 */ }
    }
    .backgroundColor('rgba(0,0,0,0.5)')      // 半透明遮罩
    .hideTitleBar(true)
    .mode(NavDestinationMode.DIALOG)         // 弹窗模式
  }
}
```

## 4. 模态内嵌 Navigation（设置页 / 配置编辑）

`Settings` 本身在 `bindSheet` 半模态里，内部又是一棵 `Navigation`，实现"模态内多级页面"：

```ts
// Settings.ets
build() {
  Navigation(this.SettingsPageInfos) {
    TopBuilder({ showBackButton: false, title: $r('app.string.Settings') })
    List({ space: 10 }) {
      ForEach(this.settingsList, (item: settingsData, index: number) => {
        ListItem() {
          settingsListItem({ index, itemObj: item, onCheck: (i) => { this.handleCheck(i) } })
        }
      })
    }
  }
  .hideToolBar(true)
  .mode(this.isLandscapePhone ? NavigationMode.Stack : NavigationMode.Auto)
  .navDestination(this.SettingsPagesMap)
  .onNavBarStateChange((isVisible: boolean) => { /* 分栏切换时刷新列表提示 */ })
}

handleCheck(index: number) {
  this.SettingsPageInfos.pushPathByName(this.settingsList[index].name, false)
}
```

## 5. route_map.json 系统路由表（声明式跨包路由）

`bindSheet` 内的配置导入页用系统路由表，`module.json5` 指定 `"routerMap": "$profile:route_map"`：

```json
// resources/base/profile/route_map.json
{
  "routerMap": [
    {
      "name": "ImportConfigFromURL",
      "pageSourceFile": "src/main/ets/components/Configuration/ImportConfigFromURL.ets",
      "buildFunction": "ImportConfigFromURLBuilder"
    },
    {
      "name": "ImportConfigFromFile",
      "pageSourceFile": "src/main/ets/components/Configuration/ImportConfigFromFile.ets",
      "buildFunction": "ImportConfigFromFileBuilder"
    }
  ]
}
```

目标文件导出对应的 `@Builder` 顶层函数（名字与 `buildFunction` 一致），即可用 `pushPathByName('ImportConfigFromURL', data)` 声明式跳转，无需手写 `if/else` 路由表。

## 注意事项

> - **`navDestination` 必须传具名 `@Builder` 方法引用**（`.navDestination(this.PagesMap)`），ArkTS 严格模式不允许内联 lambda。
> - `mode(NavigationMode.Auto)`：宽度 ≥ 600vp 自动分栏（左 navBar + 右 NavDestination），手机用 `Stack` 单列。`navBarWidth(330)` 设左列宽。分栏拖拽范围用 `navBarWidthRange([min,max])` + `minContentWidth(360)` 控制；`enableDragBar(true)` 显示拖拽条（PC/2in1 不生效）；`splitPlaceholder` 设空栈占位页。
> - 用 `replacePathByName` 而非 `pushPathByName`：在平板分栏下让右侧详情区"换页"而不是堆栈，体验更顺。
> - 进入二级页设 `isSecondary=true`，根 `Tabs` 据此 `scrollable(false)` 禁用滑动切页签，避免手势冲突。
> - 模态关闭时记得 `pageInfos.clear()` 清栈，否则下次打开仍停在上次的二级页。
> - `hideToolBar(true)` + `NavDestination.hideTitleBar(true)`：统一关掉系统工具栏/标题栏，全程用自绘 `TopBar`/`TopBuilder`，多设备对齐一致。
> - Navigation/NavDestination 默认开启安全区避让（API 11+），沉浸式下通常无需额外 `expandSafeArea`；要内容延伸到非安全区需隐藏或 STACK 化标题/工具栏。
> - 单双栏切换默认有动画，可用 `enableModeChangeAnimation(false)` 关闭。

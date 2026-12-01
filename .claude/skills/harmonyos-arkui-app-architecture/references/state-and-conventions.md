# 全局状态、事件通信、沉浸式避让与 ArkTS 规范

## 1. 状态分层策略

| 场景 | 机制 | 说明 |
|---|---|---|
| 跨页面共享的 UI 状态 / 路由栈 | 根组件 `@Provide` → 子页 `@Consume` | 避免逐层透传，一处声明全树可用 |
| 应用级持久化配置 | `PersistentStorage.persistProp` + `@StorageLink` | 重启保留（AppConfig/UIConfig/收藏等） |
| 运行时全局态（非持久） | `AppStorage.setOrCreate` + `@StorageProp/@StorageLink` | 断点、窗口尺寸、避让高度、崩溃标志 |
| 跨组件/跨 Ability 一次性事件 | `EventHub`（封装 `emitter`） | 启停代理、刷新数据、导出日志、卡片切换 |

### 根组件集中 Provide（节选）

```ts
// Index.ets —— 全局状态中枢
@Provide('icon_emphasize') icon_emphasize: ResourceColor = $r('app.color.theme_color_main_yellow')
@Provide('isEnableIndexForegroundBlur') isEnableIndexForegroundBlur: boolean = false
@Provide IndexCurrentindex: number = 0
@Provide @Watch('isSecondaryChange') isSecondary: boolean = false
@Provide isHomePage: boolean = false
@Provide('NavPathStack')         pageInfos: NavPathStack = new NavPathStack()
@Provide('NavSettingsPathStack') SettingsPageInfos: NavPathStack = new NavPathStack()
@Provide('configAddPageInfos')   configAddPageInfos: NavPathStack = new NavPathStack()
@Provide proxyGroups: ProxyGroupItemDataSource = new ProxyGroupItemDataSource()
@Provide configList: Array<ConfigData> = []
@Provide('currentProfile') currentProfile: Profile | null = null
```

子页消费：

```ts
@Consume('isEnableIndexForegroundBlur') isEnableIndexForegroundBlur: boolean
@Consume('NavPathStack') pageInfos: NavPathStack
@Consume isSecondary: boolean
```

### 持久化配置（AppState.ets）

```ts
@Observed
export class AppState {
  static async init() {
    PersistentStorage.persistProp("appConfig", new AppConfig())
    PersistentStorage.persistProp("uiConfig", new UIConfig())
    PersistentStorage.persistProp("favoriteProfiles", new Map<string, string>([]))
    PersistentStorage.persistProp("clashConfig", new ClashConfig(AppState.globalUA))
    AppStorage.setOrCreate<AppFlowingState>("appFlowingState", new AppFlowingState())
  }
}
// 组件内：@StorageLink('uiConfig') uiConfig: UIConfig = new UIConfig()

//  PersistentStorage 不支持嵌套对象，改嵌套属性需整体深拷贝重赋值触发持久化
export function copy<T>(obj: T): T { return JSON.parse(JSON.stringify(obj)) }
// 用法：obj[key] = copy(innerObj)
```

`UIConfig` 是 UI 行为的总开关集合，直接驱动全局表现：`isAnimation`/`animationSpeed`（动画）、`isBlurr`（模糊）、`themeColor`/`darkMode`（主题）、`isVibrate`/`isSound`（反馈）、`isShowHomeCard`（主页布局）、`Enablednotice`（通知）等。

## 2. EventHub 事件总线

```ts
// EventHub.ts
import { emitter } from "@kit.BasicServicesKit";

export enum EventKey {
  FetchProxyGroup = 10000, FetchProfile = 10001, StartLog = 10005,
  SwitchModeCard = 10006, ClearLog = 10007, ExportLog = 10008,
  StartedClash = 10010, StopedClash = 10011, checkIpInfo = 10012,
  LoadClashConfig = 10013, CardChangeProxy = 10014,
}

export class EventHub {
  static sendEvent(key: EventKey, data: any = null) { emitter.emit({ eventId: key }, { data }) }
  static on(key: EventKey, callback: (data: any) => void, once: boolean = true) {
    if (once) emitter.off(key)          // 默认先 off 再 on，避免重复注册
    emitter.on({ eventId: key }, (d) => callback(d.data))
  }
  static off(key: EventKey) { emitter.off(key) }
}
```

使用 + 清理（务必成对）：

```ts
aboutToAppear() {
  EventHub.on(EventKey.StartedClash, () => { this.trafficJob = setInterval(job, 1000) })
  EventHub.on(EventKey.FetchProxyGroup, async () => { /* 拉取分组 */ })
}
aboutToDisappear() {
  EventHub.off(EventKey.FetchProxyGroup)
  clearInterval(this.trafficJob)
}
```

UIAbility ↔ 卡片/服务进程通信用 `callee.on/off`（RPC）：

```ts
// EntryAbility.registerCardEvent
this.callee.on('cardChangeProxy', (indata: rpc.MessageSequence) => {
  EventHub.sendEvent(EventKey.CardChangeProxy)
  return new Params()
})
// onDestroy: this.callee.off('cardChangeProxy')
```

## 3. 沉浸式窗口与系统避让

```ts
// EntryAbility.onWindowStageCreate
let windowClass = windowStage.getMainWindowSync()
windowClass.setWindowLayoutFullScreen(true)              // 全屏沉浸
AppStorage.setOrCreate('WindowClass', windowClass)

// 初始避让高度（px → vp）
let sys = windowClass.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM)
AppStorage.setOrCreate('topRectHeight', px2vp(sys.topRect.height))
let nav = windowClass.getWindowAvoidArea(window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR)
AppStorage.setOrCreate('bottomRectHeight', px2vp(nav.bottomRect.height))

// 动态监听避让变化（折叠/分屏/旋转）
windowClass.on('avoidAreaChange', (data) => {
  if (data.type === window.AvoidAreaType.TYPE_SYSTEM) {
    AppStorage.setOrCreate('topRectHeight', px2vp(data.area.topRect.height))
  } else if (data.type === window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR) {
    AppStorage.setOrCreate('bottomRectHeight', px2vp(data.area.bottomRect.height))
  }
})
```

页面侧消费：根 `Tabs` `.padding({ top: this.topRectHeight })`；`barHeight` 用 `bottomRectHeight` 决定是否避让（见 `tabbar-navigation.md`）。

## 4. UIAbility 生命周期要点

```ts
export default class EntryAbility extends UIAbility {
  onCreate(want, launchParam) {
    // 崩溃监听
    hiAppEvent.addWatcher({ name: "watcher",
      appEventFilters: [{ domain: hiAppEvent.domain.OS, names: [hiAppEvent.event.APP_CRASH] }],
      onReceive: (domain, groups) => { AppStorage.setOrCreate('crash', true) } })
    AppStorage.setOrCreate('currentColorMode', this.context.config.colorMode)
    // 深链接：want.uri 解析配置 url
    if (want?.uri) {
      let u = url.URL.parseURL(want.uri)
      AppStorage.setOrCreate('openLinkConfigUrl', u.params.get('url'))
    }
    cardIdManager.init(this.context); this.registerCardEvent()
  }

  async onWindowStageCreate(windowStage) {
    await windowStage.setWindowRectAutoSave(true)        // 2in1 记忆窗口大小
    await ClashViewModel.init(this.context)              // 业务初始化
    windowStage.loadContent('pages/Index', async (err) => {
      await AppState.init()                              // 持久化初始化（首帧后）
      // …启动核心、监听事件
    })
    // 全屏 + 避让 + 断点 + 窗口模式监听（见上）
  }
}
```

## 5. ArkTS 代码规范（本工程约定）

- **命名**：组件/类 UpperCamelCase；变量/方法 lowerCamelCase；常量集中 `Constants.ets`（`BORDER_RADIUS_20`、`TAB_CONTENT_TITLE_HEIGHT`、`BIND_SHEET_CONTAINER_HEIGHT` 等），不写魔法数。
- **接口/实体**：跨组件传输的数据用 `interface`（`ConfigData`/`HomeCardInfo`/`TabBuild`）或 `@Observed class`（`ConfigItemData` 链式 `bindXxx` 配置），不用对象字面量当类型。
- **链式配置类**：`ConfigItemData` 用 `.bindClashConfig()/.bindOption()/.bindType()` 链式声明列表项，配置即数据，UI 由数据驱动渲染。
- **资源引用**：颜色/字符串/尺寸只用 `$r('app.color.*')`/`$r('app.string.*')`/`$r('app.integer.*')`，禁止写死。
- **回调 `this`**：ArkUI 回调一律箭头函数保 `this`。
- **组件销毁清理**：`aboutToDisappear` 里 `EventHub.off` + `clearInterval` + 置空 `CustomDialogController = null` + 复位模糊。
- **日志**：`hilog.info(domain, TAG, '%{public}s', ...)`，敏感信息用 `%{private}s`。
- **样式抽取**：公共样式用 `@Extend(Component) function xxx()` 或 `@Styles`；公共片段用 `@Builder`。

## 注意事项

> - `@Provide/@Consume` 跨 `Navigation/NavDestination` 子树有效（同一组件树），是本架构跨页通信的主力。
> - 避免对高频变化数据用 `@StorageLink`（全局广播给所有订阅者）；高频局部态用 `@State`。
> - `PersistentStorage` 改嵌套对象属性必须 `copy()` 整体重赋值，否则不触发落盘。
> - 避让高度全部 `px2vp` 后再用；`windowSizeChange` 回调里同时更新窗口宽高、断点、窗口模式三类状态。
> - 深链接（`clash://`、`clashbox://`）在 `module.json5` 的 `skills.uris` 声明，`onCreate`/`onNewWant` 解析。

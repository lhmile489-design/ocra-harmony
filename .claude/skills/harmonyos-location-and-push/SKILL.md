---
name: harmonyos-location-and-push
description: HarmonyOS NEXT（ArkTS/ArkUI，@kit.* 导入）应用接入定位与推送的落地规范：Location Kit 定位（权限组合、定位开关检查、单次/持续定位、后台长时任务、超时与精度参数）、Map Kit 地图（AGC 开通与签名顺序、MapComponent 与我的位置、GCJ02 纠偏）、Push Kit 推送（getToken、前台收消息、点击跳转、通知授权与自分类权益、账号级校验）、接入顺序与错误码排查。当用户要做「鸿蒙定位」「鸿蒙地图不显示」「鸿蒙推送/通知收不到」「ohos.permission.LOCATION」「LOCATION_IN_BACKGROUND」「Map Kit 1002600003」「Push Token 1000900010」时使用。
---

# 鸿蒙定位与推送（Location Kit / Map Kit / Push Kit）

面向 HarmonyOS NEXT 原生应用（ArkTS + ArkUI，`@kit.*` 导入风格，文档版本号如 26.0.0 为真实存在的版本线）。适用于配送骑手端、出行、巡检等「持续定位 + 地图展示 + 服务端触达」的应用。

## 何时加载

- 在 HarmonyOS NEXT 上实现定位、地图展示、我的位置、坐标纠偏
- 集成 Push Kit：Token 获取与上报、前台接收消息、点击通知跳转、账号级推送校验
- 需要后台持续定位或长时任务（`backgroundModes`、`KEEP_BACKGROUND_RUNNING`）
- 排查定位超时/闪退、地图白屏、通知收不到、Token 获取失败等错误码
- 在 AGC 侧决策「开通服务、生成 Profile、签名」的顺序与配置

## 何时不加载

- HarmonyOS 3.x/4.x 或 HMS Core 旧版存量改造（用 `@ohos.*` 与 V2 REST，写法差异大）
- 纯元服务/服务卡片、实况窗、应用内通话、语音播报等场景化消息专项
- 服务端推送网关、JWT 生成、消息回执服务的实现
- Flutter / UniApp 等跨端框架的鸿蒙定位与推送封装（见 `uniapp-harmony-map-location`）
- 与定位/地图/推送无关的通用权限与签名问题

## 一、Location Kit：定位

### 权限组合（`module.json5` 声明，运行时动态申请）

| 权限 | 用途 | 关键约束 |
| --- | --- | --- |
| `ohos.permission.APPROXIMATELY_LOCATION` | 模糊定位 | 必选基础项 |
| `ohos.permission.LOCATION` | 精确定位 | **必须与模糊定位同时申请**，单独申请会报错 |
| `ohos.permission.LOCATION_IN_BACKGROUND` | 后台定位 | 系统不允许弹窗授予，需引导用户到「设置 > 隐私与安全 > 权限类型 > 具体应用」改为「始终允许」 |
| `ohos.permission.KEEP_BACKGROUND_RUNNING` | 长时任务 | 后台持续定位所需，LOCATION 类型长时任务无需 AGC 审批 |

- `reason` 建议用 `$string:` 资源引用并做多语种；`usedScene` 填 `abilities` 与 `when: inuse / always`。
- 授权判断与申请：`createAtManager()` → `checkAccessToken()` → `requestPermissionsFromUser()`；用户拒绝后不再弹窗，改用 `requestPermissionOnSetting()` 或在设置页引导。

### 核心 API

| 能力 | API | 说明 |
| --- | --- | --- |
| 单次定位 | `geoLocationManager.getCurrentLocation(SingleLocationRequest)` | 返回 WGS-84 坐标；`locatingTimeoutMs` 建议 10000 |
| 缓存位置 | `geoLocationManager.getLastLocation()` | 优先取缓存可显著降低等待与耗电 |
| 持续定位 | `geoLocationManager.on('locationChange', ContinuousLocationRequest, cb)` / `off(...)` | `interval` 单位为秒（默认 1）；`locationScenario` 按场景选；不用时必须 `off` |
| 定位开关 | `isLocationEnabled()`、`on('locationEnabledChange')` | 关闭时接口报 **3301100**，未捕获会闪退 |
| 开关引导 | `requestGlobalSwitch(ctx, SwitchType.LOCATION)` | 位置总开关或超级隐私模式关闭时拉起系统弹窗 |

- **精度与超时**：`maxAccuracy` 设得过小会直接失败（报 **3301200**）。经验值：导航/高精度场景 > 10，低功耗/首次定位 > 100。同时确认设备系统时间已开启自动校准（时间偏差也会导致定位失败）。
- **坐标系统**：Location Kit 返回 **WGS-84**，而中国大陆地图底图（Map Kit / 高德）是 **GCJ-02**，叠加前必须纠偏，否则整体偏移数百米。

### 后台持续定位

1. 在 entry 模块 `module.json5` 的 `abilities[].backgroundModes` 声明 `["location"]`。
2. 申请长时任务：`backgroundTaskManager.startBackgroundRunning(ctx, ['location'], wantAgent)`，结束时 `stopBackgroundRunning`。
3. 申请 `LOCATION_IN_BACKGROUND`（引导用户设为「始终允许」）。
4. 规范要求：不得超范围使用、不得非用户主动触发申请、禁止恶意保活；只有计算任务与特殊场景类型才需申请受限权限并提交承诺书。

### 模拟器与验证

- 模拟器需在右侧设置面板配置虚拟定位（手动坐标 / 导入 GPX / 场景模拟）；未配置时表现为「拿不到位置」。
- API 26.0.0+ 可在真机上用 DevEco Studio 的位置模拟能力验证。

## 二、Map Kit：地图

1. **开通与签名顺序（最容易踩的坑）**：AGC 建项目与应用 → **先在 AGC 开通「地图服务」** → 再重新生成 Profile 并重新签名。若先签名后开通，必须重签，否则报 **1002600003**。
2. **客户端不需要 API Key**：从 HarmonyOS 5.0.2(14) 起无需配置公钥指纹与 Client ID；仅 5.0.2(14) 及更早版本才需要 client_id + 公钥指纹 SHA256。
3. **权限**：`ohos.permission.INTERNET` + `ohos.permission.GET_NETWORK_INFO`，缺一不可（缺网络权限也表现为地图不显示）。
4. **组件接入**：`MapComponent(mapOptions, mapCallback)` 配合 `map.MapComponentController`；用 `mapEventManager.on('mapLoad')` 确认地图真的加载完成，不要只靠"没报错"判断。
5. **我的位置**：`setMyLocationEnabled()`、`setMyLocation()`、`setMyLocationControlsEnabled()`，需定位权限（精确定位 + 模糊定位）。
6. **底图坐标**：中国大陆底图为 GCJ-02，接入 WGS-84 定位结果前先纠偏。
7. **替代路线**：若地图服务开通受阻，可用 ArkWeb 内嵌 H5 地图（复用 Web 端地图 Key）先跑通展示与打点，但要在架构阶段就定下来，避免中途返工。

## 三、Push Kit：推送

### 客户端

| 能力 | API | 要点 |
| --- | --- | --- |
| 获取 Token | `pushService.getToken()` / `deleteToken()` / `on('tokenUpdate')` | 建议在 UIAbility 的 `onCreate` 获取并上报服务端；**AGC 未开通推送时调用不返回 Token**；Token 会变化，需支持更新与失效清理 |
| 前台收消息 | `pushService.receiveMessage('DEFAULT'/'BACKGROUND'/'IM'/'VoIP', this, cb)` | 必须在 `onCreate` 中**同步注册**；ability 的 `skills` 需配置 `action.ohos.push.listener`（全局唯一） |
| 通知授权 | `requestEnableNotification()`、`isNotificationEnabled()` | 用户拒绝后报 **1600004** 且无法再次弹窗，需 `openNotificationSettingsWithResult()` 引导到设置 |
| 点击跳转 | `clickAction.actionType`（0=首页，1=内页）+ `wantAgent` | 目标 ability 的 `skills` 需加独立 skill 对象；action 与 uri 至少填一个，都填时 action 优先，均未命中则进首页 |

### 消息类型与投递行为

- **通知消息**：由系统通道展示；`foregroundShow` 默认 `true`，此时前台**不会**触发 `receiveMessage`；设为 `false` 则不展示通知但可在前台取到数据。
- **后台消息**（NEXT 术语，对应旧版"透传消息"，push-type 6）：不显示通知；应用不在前台时只缓存最新一条、最多 7 天；`proxyData=ENABLE` 时写入应用数据库。
- 重要触达建议"通知消息 + 后台消息刷新状态"组合。

### 账号级推送（可选）

Push 与华为账号**不强制绑定**。Push Kit 提供 `bindAppProfileId` 账号校验（华为账号或应用自有账号两种 profileId），绑定后服务端带 profileId 可只推送给指定账号；Token 变更后绑定自动解除，最多绑 10 个。

### 服务端与错误码

- NEXT 的服务端 REST 走 **V3**（V2 仅支持 3.x/4.x）；鉴权**只支持服务账号 JWT**，不支持 Access Token。
- 常见服务端错误：`80200001`（鉴权头错误）、`80300002`（无推送权益/未开通）、`80300007`（Token 无效）。`projectId` 需在服务账号、请求 URL、应用所属项目三处一致。
- 客户端 Token 失败 `1000900010`：未开通推送服务、Profile 生成早于服务开通、签名不符、网络异常；`1000900009` 为内部错误，可重试或重启应用。

## 四、接入顺序（顺序错会直接报错）

1. 注册开发者并实名认证 → AGC 建项目与应用 → DevEco Studio 建工程。
2. **签名**：真机调试需手动签名（自动签名会导致地图/推送失败）。
3. **AGC 开通服务**：「项目设置 > 开放能力管理」开地图服务；「增长 > 推送服务」开通推送并按需申请通知消息自分类权益。
4. **重新生成 Profile 并重新签名**（第 3 步之后必做）。
5. `module.json5` 声明权限（reason 用 `$string:`，usedScene 写清 abilities 与 when）。
6. 代码：定位走「`isLocationEnabled()` → 动态申请权限 → 单次定位 → 持续定位」；推送走「`getToken()` 上报服务端 + `requestEnableNotification()` + `onCreate` 注册 `receiveMessage`」。
7. 验证：真机看 hilog；地图用 `on('mapLoad')` 确认；推送用 `testMessage:true` 从 AGC 控制台下发（V3 Beta 页签）。

## 五、典型坑与解决

| 现象 | 根因 | 解决 |
| --- | --- | --- |
| 不弹权限框 / 申请失败 | 未声明权限，或未调用运行时申请 | 声明 + 在用户操作时 `requestPermissionsFromUser`；日志确认权限名与 flag |
| 精确定位申请报错 | 只申请了 `LOCATION` | 与 `APPROXIMATELY_LOCATION` 同时申请 |
| 拒绝后再无弹窗 | 系统不允许重复弹窗 | `requestPermissionOnSetting()` 或引导到设置页 |
| 定位超时 3301200 | `maxAccuracy` 过小、GNSS 信号弱、系统时间未自动校准 | 按场景放宽阈值（>10 / >100）；移动到开阔地；开启自动时间 |
| 已授权仍提示未开启 | 设备位置总开关或超级隐私模式关闭 | `isLocationEnabled()` 判定后 `requestGlobalSwitch`；`try/catch` 兜 3301100 防闪退 |
| 后台定位申请失败 | 后台位置权限不允许弹窗授予 | entry 模块声明 `LOCATION_IN_BACKGROUND`，提示后跳应用设置改为「始终允许」 |
| 模拟器拿不到位置 | 未配置虚拟定位 | 模拟器设置 > GPS 手动/导入 GPX/场景模拟；或用真机 + DevEco 位置模拟 |
| 地图不显示 / 白屏 1002600003 | 自动签名、未开通地图服务、开通与签名顺序颠倒、`signingConfigs` 名称不匹配、旧版本 client_id/指纹错误、缺网络权限 | 开通后重新生成 Profile 手动签名；核对 signingConfig；补 INTERNET 与 GET_NETWORK_INFO |
| 模拟器地图空白 | DevEco 版本过低、未签名、未开通、内网受限 | 升级 DevEco、完成签名与开通、改用外网或配置代理 |
| Push Token 失败 1000900010 | 未开通推送、Profile 早于开通、签名不符、网络异常 | 开通后重新申请 Profile 并重签；用真机（不支持云真机） |
| 通知收不到 | 通知开关未开、未申请自分类权益被频控、Token 失效、skills 配置错、静默通知、设备离线 | 引导 `requestEnableNotification`；申请自分类权益；启动即上报 Token；每个 skill 对象只放一种能力；用消息回执定位 |
| 服务端 80200001/80300002/80300007 | projectId 三处不一致、未开通推送、缺对应 push-type 权益 | 统一 projectId；开通并申请权益；NEXT 用服务账号 JWT |
| 编译/打包缺依赖 | HAR/HSP 未在 `oh-package.json5` 声明，或未开启 Auto Dependencies / Deploy Multi Hap | 补 `dependencies` 并勾选 Auto Dependencies；HSP 需重签名 |

## 六、落地检查清单

- [ ] 权限组合正确（模糊 + 精确 + 如需后台 + KEEP_BACKGROUND_RUNNING），reason 与 usedScene 已写清
- [ ] 定位前先做 `isLocationEnabled()` 检查，并对 3301100/3301200 做异常兜底
- [ ] 单次定位优先用缓存位置，`maxAccuracy` 与场景匹配
- [ ] 持续定位在页面/服务销毁时 `off`，后台定位已申请长时任务
- [ ] 坐标系统一（定位 WGS-84 → 地图 GCJ-02 已纠偏）
- [ ] AGC 开通服务在先、生成 Profile 与签名在后，签名方式为手动签名
- [ ] 地图用 `on('mapLoad')` 验证加载成功，网络权限齐备
- [ ] 推送 Token 上报、更新、失效清理链路完整，`receiveMessage` 在 `onCreate` 同步注册
- [ ] 通知授权被拒后的设置页引导路径已实现
- [ ] 全部在真机上验证（前台/后台/拒绝授权/关定位/无网）

## 七、参考来源（官方文档）

- 定位：[获取设备的位置信息开发指导](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/location-guidelines)、[申请位置权限开发指导](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/location-permission-guidelines)、[@ohos.geoLocationManager](https://developer.huawei.com/consumer/cn/doc/harmonyos-references/js-apis-geolocationmanager)、[位置服务错误码](https://developer.huawei.com/consumer/cn/doc/harmonyos-references/errorcode-geolocationmanager)
- 权限与后台任务：[声明权限](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/declare-permissions)、[向用户申请授权](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/request-user-authorization)、[长时任务](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/continuous-task)、[Background Tasks Kit 接入规范](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/bgtask-design-formula)
- 地图：[Map Kit 开发准备](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/map-config-agc)、[显示地图](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/map-presenting)、[显示我的位置](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/map-location)、[Map Kit 简介](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/map-introduction)
- 推送：[开通推送服务](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/push-config-setting)、[获取 Push Token](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/push-get-token)、[发送通知消息](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/push-send-alert)、[推送后台消息](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/push-background)、[为通知添加行为意图](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/notification-with-wantagent)、[请求通知授权](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/notification-enable)
- 常见问题：[Map Kit 1002600003](https://developer.huawei.com/consumer/cn/doc/harmonyos-faqs/faqs-map-52)、[地图无法加载显示](https://developer.huawei.com/consumer/cn/doc/harmonyos-faqs/faqs-map-26)、[模拟器地图空白](https://developer.huawei.com/consumer/cn/doc/harmonyos-faqs/faqs-map-35)、[后台位置权限申请失败](https://developer.huawei.com/consumer/cn/doc/harmonyos-faqs/faqs-location-12)、[配置后台持续定位长时任务](https://developer.huawei.com/consumer/cn/doc/harmonyos-faqs/faqs-location-28)、[maxAccuracy 过小导致定位失败](https://developer.huawei.com/consumer/cn/doc/harmonyos-faqs/faqs-location-18)、[关闭定位时获取位置闪退](https://developer.huawei.com/consumer/cn/doc/harmonyos-faqs/faq-stability-27)、[精准定位权限申请注意事项](https://developer.huawei.com/consumer/cn/doc/harmonyos-faqs/faqs-access-control-3)、[超级隐私模式权限异常](https://developer.huawei.com/consumer/cn/doc/harmonyos-faqs/faqs-access-control-21)、[推送常见错误码](https://developer.huawei.com/consumer/cn/doc/harmonyos-faqs/faqs-push-10)、[推送后未收到消息](https://developer.huawei.com/consumer/cn/doc/harmonyos-faqs/faqs-push-3)、[3.x/4.x 推送升级 NEXT](https://developer.huawei.com/consumer/cn/doc/harmonyos-faqs/faqs-push-11)、[通知点击跳转异常](https://developer.huawei.com/consumer/cn/doc/harmonyos-faqs/faqs-notification-10)

## 八、待确认项

- `@kit.*` 为 SDK 内置、无需在 `oh-package.json5` 声明的说法，未见官方明文（HAR/HSP 依赖必须声明）
- 各 Kit 在最新 API 版本中的导入路径与 API 命名是否调整（以文档中心当前版本为准）
- 自分类权益的申请门槛与频控细则（默认 MARKETING 类每日 2 或 5 条，需按业务申请对应权益）

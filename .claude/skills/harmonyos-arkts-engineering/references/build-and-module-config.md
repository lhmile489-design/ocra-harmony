# build-profile.json5 / module.json5 / hvigor / 混淆 配置

## 1. 配置文件全景

| 文件 | 层级 | 管什么 |
|---|---|---|
| 根 `build-profile.json5` | 应用级 | 签名、products、SDK 版本、ABI、buildModeSet、modules 清单 |
| `<module>/build-profile.json5` | 模块级 | apiType、buildOptionSet（混淆）、targets、Native(CMake) |
| `<module>/src/main/module.json5` | 模块级 | ability、权限、扩展能力、设备类型、路由表 |
| `AppScope/app.json5` | 应用级 | bundleName、versionCode/Name、icon、label |
| `hvigorfile.ts` + `hvigor/hvigor-config.json5` | 构建链 | hvigor 插件入口与版本 |
| `<module>/obfuscation-rules.txt` | 模块级 | 混淆规则 |
| `code-linter.json5` | 应用级 | lint 规则集 |

## 2. AppScope/app.json5（应用全局标识）

```json5
{
  "app": {
    "bundleName": "org.xbgroup.clashboxb",   // 应用唯一包名（测试/正式可切换）
    "vendor": "example",
    "versionCode": 1005002,                   // 整数，每次发布递增
    "versionName": "1.5.3",                   // 展示版本号
    "icon": "$media:layered_image",           // 分层图标
    "label": "$string:app_name"
  }
}
```

## 3. 根 build-profile.json5（签名 + products + SDK）

```json5
{
  "app": {
    "signingConfigs": [{
      "name": "default", "type": "HarmonyOS",
      "material": {                            //  本机绝对路径，勿提交私钥到公共仓库
        "certpath": "C:\\Users\\xxx\\.ohos\\config\\xxx.cer",
        "keyAlias": "debugKey", "keyPassword": "....",
        "profile":  "C:\\Users\\xxx\\.ohos\\config\\xxx.p7b",
        "signAlg": "SHA256withECDSA",
        "storeFile": "C:\\Users\\xxx\\.ohos\\config\\xxx.p12",
        "storePassword": "...."
      }
    }],
    "products": [{
      "name": "default",
      "signingConfig": "default",
      "compatibleSdkVersion": "5.0.2(14)",     //  SDK 版本单点声明（别和 app 顶层混写）
      "targetSdkVersion": "5.0.2(14)",
      "runtimeOS": "HarmonyOS",
      "buildOption": {
        "strictMode": { "caseSensitiveCheck": true, "useNormalizedOHMUrl": true },  // 多 HAR 推荐 true
        "externalNativeOptions": { "abiFilters": ["arm64-v8a", "x86_64"] }           // Native ABI
      }
    }],
    "buildModeSet": [{ "name": "debug" }, { "name": "release" }]
  },
  "modules": [
    { "name": "entry", "srcPath": "./entry", "targets": [{ "name": "default", "applyToProducts": ["default"] }] },
    { "name": "proxy_core",   "srcPath": "./proxy_core" },
    { "name": "xb_components", "srcPath": "./xb_components" }
  ]
}
```

> `useNormalizedOHMUrl: true`：多 HAR 工程统一模块解析路径，避免重复打包/解析歧义，强烈建议开启。

## 4. 模块 build-profile.json5

普通 HAP/HAR：

```json5
{
  "apiType": "stageMode",
  "buildOption": {},
  "buildOptionSet": [{
    "name": "release",
    "arkOptions": {
      "obfuscation": { "ruleOptions": { "enable": false, "files": ["./obfuscation-rules.txt"] } }
    }
  }],
  "targets": [{ "name": "default" }, { "name": "ohosTest" }]
}
```

Native 模块（proxy_core）额外配 CMake 与 strip：

```json5
{
  "apiType": "stageMode",
  "buildOption": {
    "externalNativeOptions": {
      "path": "./src/main/cpp/CMakeLists.txt",
      "abiFilters": ["arm64-v8a", "x86_64"],
      "cppFlags": ""
    }
  },
  "buildOptionSet": [{
    "name": "release",
    "arkOptions": { "obfuscation": { "ruleOptions": { "enable": false, "files": ["./obfuscation-rules.txt"] },
                                      "consumerFiles": ["./consumer-rules.txt"] } },
    "nativeLib": { "debugSymbol": { "strip": true, "exclude": [] } }   // release strip 符号减体积
  }],
  "targets": [{ "name": "default" }, { "name": "ohosTest" }]
}
```

## 5. module.json5（模块清单）

HAP 主模块（entry）—— ability / 权限 / 扩展能力 / 路由 / 后台模式 / 深链接：

```json5
{
  "module": {
    "name": "entry", "type": "entry", "mainElement": "EntryAbility",
    "deviceTypes": ["phone", "tablet", "2in1"],
    "deliveryWithInstall": true, "installationFree": false,
    "pages": "$profile:main_pages",
    "abilities": [{
      "name": "EntryAbility", "srcEntry": "./ets/entryability/EntryAbility.ets",
      "icon": "$media:layered_image", "label": "$string:EntryAbility_label",
      "startWindowIcon": "$media:foreground_box_cat_large", "startWindowBackground": "$color:start_window_background",
      "orientation": "auto_rotation_restricted",
      "supportWindowMode": ["floating", "split", "fullscreen"], "minWindowWidth": 332,
      "exported": true,
      "backgroundModes": ["dataTransfer", "location"],          // 长时任务类型
      "skills": [
        { "entities": ["entity.system.home"], "actions": ["action.system.home"] },   // 桌面入口
        { "actions": ["ohos.want.action.viewData"],                                   // 深链接
          "uris": [{ "scheme": "clash", "host": "install-config" }, { "scheme": "clashbox", "host": "install-config" }] }
      ]
    }],
    "requestPermissions": [
      { "name": "ohos.permission.INTERNET" },                  // system_grant：无需 reason
      { "name": "ohos.permission.VIBRATE" },
      { "name": "ohos.permission.KEEP_BACKGROUND_RUNNING" },
      { "name": "ohos.permission.LOCATION",                    // user_grant：必须 reason + usedScene
        "reason": "$string:permission_reason_xxx",
        "usedScene": { "abilities": ["EntryAbility"], "when": "inuse" } }
    ],
    "extensionAbilities": [
      { "name": "ClashVpnAbility", "srcEntry": "./ets/entryability/ClashVpnAbility.ets", "type": "vpn" },
      { "name": "EntryBackupAbility", "type": "backup", "exported": false,
        "metadata": [{ "name": "ohos.extension.backup", "resource": "$profile:backup_config" }] },
      { "name": "EntryFormAbility", "type": "form",
        "metadata": [{ "name": "ohos.extension.form", "resource": "$profile:form_config" }] }
    ],
    "routerMap": "$profile:route_map"                          // 系统路由表
  }
}
```

HAR 模块（proxy_core）—— 极简，关键是 `type:"har"`：

```json5
{ "module": { "name": "proxy_core", "type": "har", "deviceTypes": ["default", "tablet", "2in1"] } }
```

## 6. VPN ExtensionAbility 范式

扩展能力是独立进程，与 UI 进程经本地 socket 通信（见 networking-and-ipc.md）：

```ts
import { VpnExtensionAbility } from '@kit.NetworkKit'
import { Want } from '@kit.AbilityKit'

export default class ClashVpnAbility extends VpnExtensionAbility {
  clashStubService: SocketStubService | undefined
  async onCreate(want: Want) {
    let core = want.parameters?.["ClashCore"] as ClashCore ?? ClashCore.mihomo
    let requestId = want.parameters?.["requestId"] as number
    if (core == ClashCore.mihomo) {
      this.clashStubService = new SocketStubService(this.context)
      await this.clashStubService.startService()
    }
    await this.lockVpn(requestId)              // 写锁文件供 UI 进程校验是否启动成功
  }
  onDestroy() {
    this.clashStubService?.stopVpn()
    fs.unlinkSync(this.context.filesDir + '/vpn_ipc.lock')
  }
}
```

UI 进程启动它：`vpnExtension.startVpnExtensionAbility(want)` / `stopVpnExtensionAbility(want)`。

## 7. hvigor 构建链

```ts
// 根 hvigorfile.ts —— appTasks
import { appTasks } from '@ohos/hvigor-ohos-plugin'
export default { system: appTasks, plugins: [] }
```
```ts
// entry/hvigorfile.ts —— hapTasks（HAR 模块用 harTasks）
import { hapTasks } from '@ohos/hvigor-ohos-plugin'
export default { system: hapTasks, plugins: [] }
```
```json5
// hvigor/hvigor-config.json5 —— 版本与构建行为
{ "modelVersion": "5.0.2", "dependencies": {},
  "execution": { /* daemon/incremental/parallel/typeCheck 可选 */ },
  "nodeOptions": { /* maxOldSpaceSize 大工程可调 */ } }
```

## 8. 混淆（obfuscation-rules.txt）

```text
# 开关型
-enable-property-obfuscation       # 混淆属性名
-enable-toplevel-obfuscation       # 混淆顶层作用域名
-enable-filename-obfuscation       # 混淆文件名
-enable-export-obfuscation         # 混淆导入导出名
# 可选：-compact / -remove-log / -print-namecache

# 白名单（按需补，避免运行期反射/JSON/Native 名被改）
# -keep-property-name <反射/JSON序列化字段/DB列名/NAPI导出名>
# -keep-file-name <Worker/Ability入口/动态import路径>
```

HAR 用 `consumer-rules.txt` 把混淆约束传递给消费方。

## 注意事项

> - **SDK 版本只写一处**（products 内），与 `app` 顶层混写会导致 Sync 失败。
> - 签名 `material` 是本机绝对路径，私钥/口令**不要提交到公共仓库**。
> - `INTERNET` 是 system_grant 无需 `reason`；user_grant（LOCATION/相机等）必须 `reason`+`usedScene`，否则编译报错。
> - 扩展能力默认且建议 `exported:false`。
> - 开 `-enable-property-obfuscation` 后，所有经反射/JSON/DB/NAPI 访问的字段名都要进 `-keep-property-name` 白名单，否则运行期取不到值。
> - 改任意配置文件后需 Sync（hvigor 重建依赖图）。

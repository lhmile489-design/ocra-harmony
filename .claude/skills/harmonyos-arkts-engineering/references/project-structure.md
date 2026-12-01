# 项目文件管理与模块拆分

## 1. 三层模块模型

一个 App 工程 = 1 个 HAP（可运行入口）+ N 个 HAR（静态库）+ Native（.so）。

| 模块 | 类型 | 职责 | 依赖关系 |
|---|---|---|---|
| `entry` | HAP (`type:"entry"`) | UI 页面、Ability、应用编排 | 依赖 `proxy_core`、`xb_components` |
| `proxy_core` | HAR (`type:"har"`) + Native | 代理内核、RPC、数据模型、Profile 仓库、NAPI 绑定 | 依赖 `libproxy_core.so` 等 |
| `xb_components` | HAR (`type:"har"`) | 跨项目复用的 UI 组件 + 工具（git submodule） | 独立仓库 |
| `libproxy_core.so` 等 | Native | C/C++/Go 内核、tun fd 处理 | 由 CMake 构建 |

> HAP 只能有一个（应用入口）；可复用逻辑尽量下沉到 HAR；HAR 在构建期被打进 HAP，不单独分发。

## 2. 依赖接入：oh-package.json5 的 file: 引用

```json5
// entry/oh-package.json5 —— HAP 依赖本地 HAR
{
  "name": "entry",
  "version": "1.0.0",
  "dependencies": {
    "proxy_core": "file:../proxy_core",
    "xb_components": "file:./../xb_components"
  }
}
```

```json5
// proxy_core/oh-package.json5 —— HAR 依赖本地 Native 类型包（.so）
{
  "name": "proxy_core",
  "main": "Index.ets",                       // 桶导出入口
  "license": "Apache-2.0",
  "dependencies": {
    "libproxy_core.so": "file:./src/main/cpp/types/libproxy_core",
    "libflclash.so":    "file:./src/main/cpp/types/libflclash",
    "libclashmeta.so":  "file:./src/main/cpp/types/libclashmeta"
  }
}
```

```json5
// 应用级 oh-package.json5（项目根）—— 测试框架 + 三方库
{
  "modelVersion": "5.0.2",
  "devDependencies": { "@ohos/hypium": "1.0.19", "@ohos/hamock": "1.0.0" },
  "dependencies": { "@mcui/mccharts": "^2.8.5" }   // ohpm 远程依赖
}
```

依赖来源三种：`file:` 本地路径（HAR/Native）、ohpm 远程包（`@scope/name`）、`.so`（NAPI 类型包目录）。

## 3. 根 build-profile.json5 的模块清单

所有模块必须在根 `build-profile.json5` 的 `modules` 段登记 `srcPath`：

```json5
{
  "app": { /* 签名、products、SDK 见 build-and-module-config.md */ },
  "modules": [
    { "name": "entry", "srcPath": "./entry",
      "targets": [{ "name": "default", "applyToProducts": ["default"] }] },
    { "name": "proxy_core",   "srcPath": "./proxy_core" },
    { "name": "xb_components", "srcPath": "./xb_components" }
  ]
}
```

## 4. HAR 桶导出（Index.ets）

HAR 对外 API 全部经 `Index.ets` 用 `export { } from` 集中导出，调用方按模块名导入：

```ts
// proxy_core/Index.ets
export { SocketProxyService } from './src/main/ets/rpc/SocketProxyService'
export { Profile, ProfileType } from './src/main/ets/Profile'
export { ProxyGroup, ProxySort, ProxyType, LogLevel, Traffic, IpInfo, ProxyMode } from "./src/main/ets/models/Common"
export { ClashConfig, Dns, TunStack, RouteMode } from "./src/main/ets/models/ClashConfig"
export { getHome } from "./src/main/ets/appPath"
```

```ts
// 调用方（entry）：直接按模块名导入
import { SocketProxyService, Profile, ProxyMode } from 'proxy_core'
// 也可深路径导入未在 Index 暴露的内部文件（项目里有此用法，但不推荐对外）
import { AccessControl, VpnRawOptions } from "proxy_core/src/main/ets/rpc/IClashManager"
```

> 跨项目复用库 `xb_components` 用统一前缀（`Xb_*`）避免命名冲突，并在 `Index.ets` 大量桶导出组件/工具/断点/依赖注入。

## 5. git submodule 复用外部仓库

```properties
# .gitmodules
[submodule "proxy_core/src/flclash/core"]
  path = proxy_core/src/flclash/core
  url = https://github.com/xfz347/Clash.Meta.git
[submodule "xb_components"]
  path = xb_components
  url = https://gitee.com/xiaobai-studio/xb_components.git
```

克隆后需 `git submodule update --init --recursive` 拉取子模块源码（含 Go 内核源码、共享组件库）。

## 5.1 跨包路由（系统路由表，官方推荐）

多模块（HAP/HAR/HSP）页面互跳用**系统路由表**最省事：各模块独立配 `router_map.json`，跳转时只传页面名，系统自动动态加载目标模块、构建页面、完成跳转，实现模块解耦、按需加载。

```json5
// 每个模块 module.json5 各自配置
{ "module": { "routerMap": "$profile:router_map" } }
```
```json
// 各模块 src/main/resources/base/profile/router_map.json
{ "routerMap": [
  { "name": "HapPageA", "pageSourceFile": "src/main/ets/pages/HapPageA.ets", "buildFunction": "HapPageABuilder" }
]}
```
```ts
// 目标页导出与 buildFunction 同名的 @Builder
@Builder export function HapPageABuilder() { HapPageA() }
// 跳转（无需 import 目标页）：
this.stack.pushPathByName('HarPageB', param)
```

- 系统路由表支持模拟器、不支持预览器；API 23 起支持跳到按需加载的 HSP 页面。
- 对比自定义路由表（`navDestination` + `@Builder` + `import`）：系统路由表免 import、按需加载、系统维护，可扩展性一般；自定义路由表需 import、耦合高但可定制。二者可混用。

> 本项目 `entry` 用 `route_map.json` 给 bindSheet 内的配置导入页做声明式跳转（见 ArkUI skill 的 `navigation-routing.md`）。

## 6. `.ts` 与 `.ets` 的选择

| 扩展名 | 用途 | 能否用 ArkUI 语法 |
|---|---|---|
| `.ets` | UI 组件、Ability、含 `@Component`/`@Entry`/`@Builder`/`$r`/装饰器 |  |
| `.ts` | 纯数据模型、工具函数、网络、RPC、枚举、接口 | （无 ArkUI/装饰器） |

项目实证分布：
- `.ets`：`pages/*`、`components/*`、`EntryAbility.ets`、`ClashViewModel.ets`、`Profile.ets`、`ProfileRepo.ets`、`SocketProxyService.ets`（含 promptAction 等 UI Kit）。
- `.ts`：`models/Common.ts`、`models/ClashConfig.ts`、`Request.ts`（http/rcp）、`appPath.ts`、`fileUtils.ts`、`IClashManager.ts`（接口/枚举）、`EventHub.ts`。

> 经验：一个模块文件只要不碰 ArkUI 组件/装饰器/资源字面量，就用 `.ts` —— 更轻、复用面更广、与纯 TS 工具链更兼容。

## 7. 模块内标准目录

```
<module>/
 Index.ets               # HAR 桶导出（HAP 无此文件，入口是 module.json5 的 ability）
 build-profile.json5     # 模块构建选项
 oh-package.json5        # 模块依赖
 obfuscation-rules.txt   # 混淆规则
 consumer-rules.txt      # HAR 给消费方的混淆规则（仅 HAR）
 src/main/
    ets/                 # ArkTS 源码（按功能再分 models/rpc/utils/components…）
    cpp/                 # Native（仅含 .so 的模块）
    resources/           # 模块资源
    module.json5         # 模块清单（type: entry|har|feature）
```

## 注意事项

> - HAP 与 HAR 的区别：HAP 可运行有 ability、HAR 是静态库被打进 HAP；HAR 的 `module.json5` 必须 `"type":"har"` 且通常不含 ability。
> - `file:` 路径相对于该 `oh-package.json5` 所在目录，注意 `../` 层级。
> - 改了 `oh-package.json5`/`build-profile.json5` 后需 Sync（hvigor 重新解析依赖图）。
> - 桶导出可重命名导出（`export { CrashPage as Xb_CrashPage }`）规避跨库重名。
> - Native 类型包目录（`types/libxxx`）内含 `Index.d.ts` + `oh-package.json5`，是 `.so` 的 TS 声明侧。

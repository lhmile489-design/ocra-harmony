---
name: harmonyos-arkts-engineering
description: >-
  HarmonyOS ArkTS 语言与工程化开发范式，适用于任意 Stage 模型应用。覆盖多模块工程结构（HAP + HAR + HSP + Native）、
  ArkTS 严格语法规范、module.json5/build-profile.json5 配置、hvigor 构建链、resources 资源目录管理、
  网络请求（http/rcp）、NAPI 原生互操作（.d.ts/CMakeLists）、数据持久化（relationalStore/preferences）、
  网络状态查询、ZIP 归档/解压（zlib + Worker）、缓存清除、统计落盘等。
  触发：工程化 / 模块拆分 / HAP / HAR / HSP / oh-package.json5 / module.json5 / build-profile.json5 /
  hvigor / ArkTS严格模式 / 网络请求 / http / 持久化 / relationalStore / preferences / ZIP / 归档 / 解压 /
  网络状态 / 缓存清除 / Worker线程 / NAPI / native / CMakeLists。
  场景：搭建鸿蒙工程结构、拆分 HAR/HSP 模块、配置 module.json5/build-profile.json5、做网络请求、
  接入 C++ 原生库、ZIP 压缩解压、查询网络状态、数据持久化、缓存管理。
keywords: >-
  HarmonyOS, 鸿蒙, ArkTS, 工程化, HAP, HAR, HSP, oh-package.json5, ohpm, module.json5,
  build-profile.json5, hvigor, 签名, ArkTS严格模式, interface, enum, Record, null安全,
  resources, rawfile, $r, 网络请求, http, rcp, 网络状态, connection, NetBearType,
  NAPI, native, CMakeLists, d.ts, relationalStore, preferences, PersistentStorage,
  zlib, 归档, 解压, Worker, 缓存清除
---

# HarmonyOS ArkTS 语言与工程化范式

一份聚焦 **ArkTS 语法规范 + 多模块工程化** 的开发技能，适用于**任意 Stage 模型应用**。解决"鸿蒙工程怎么分模块、ArkTS 严格语法怎么写、各类配置文件怎么配、资源目录怎么组织、网络/持久化/原生库怎么接"的问题。

> 适用：HarmonyOS Stage 模型、ArkTS、**API 12+**。代码示例中的模块名（如 `business_core`、`ui_components`）均为占位符，按实际业务替换。

---

## 何时加载（When to load）

- 当任务涉及鸿蒙工程结构搭建、HAP/HAR/HSP 模块拆分时加载。
- 当需要配置 `module.json5`、`build-profile.json5`、`oh-package.json5` 时加载。
- 当需要做网络请求（http/rcp）、网络状态查询时加载。
- 当需要数据持久化（preferences/relationalStore）时加载。
- 当需要 ZIP 归档/解压、Worker 线程耗时操作、缓存清除时加载。
- 当需要接入 C++ 原生库（NAPI）时加载。

## 何时不加载 / 边界（Boundaries）

- 若任务是 ArkUI 组件/布局/动效 → 用 `arkui-knowledge`。
- 若任务是 ArkTS 语言语法问题（不含工程配置）→ 用 `arkts-grammar-standards`。
- 若任务是 ArkTS 编译报错 → 用 `arkts-compilation-pitfalls` 或 `arkts-error-fixes`。
- 若任务是 Navigation/Tabs 应用架构 → 用 `harmonyos-arkui-app-architecture`。

---

## 核心原则

1. **按职责分模块，HAP 薄、HAR/HSP 厚**：UI/页面放 `entry`（HAP）；可复用的业务内核（数据层、工具库、Native 绑定）下沉到 HAR；跨项目的 UI 组件或公共能力做成 HSP（动态共享包），运行时按需加载。
2. **`.ets` 管 UI/装饰器，`.ts` 管纯逻辑**：含 `@Component`/`@Entry`/`$r` 等 ArkUI 语法的文件用 `.ets`；纯数据模型、工具、网络、持久化等无 UI 依赖的用 `.ts`，可被更广泛复用且编译更轻。
3. **ArkTS 严格类型，杜绝 any/动态形状**：一切跨边界数据先声明 `interface`/`class`，`JSON.parse(x) as T` 立即断言；用 `Record<K,V>` 表字典；可选属性 `?`、空值合并 `??`、可选链 `?.` 处理 null 安全。
4. **配置集中、SDK 版本单点声明**：签名/产物/SDK 版本在根 `build-profile.json5`，模块构建选项在各模块 `build-profile.json5`，依赖在 `oh-package.json5`，不重复不分散。
5. **资源全 token 化、按限定目录分流**：全局资源进 `AppScope/resources`，模块资源进 `<module>/src/main/resources`；`base` 兜底，`dark`/`en_US`/`zh_TW` 等限定目录同名覆盖；二进制大文件进 `rawfile`（按名读）或 `resfile`（沙箱只读）。
6. **网络/文件/Native 分层封装**：HTTP 用 `@kit.NetworkKit` 的 `http`/`rcp`；跨进程通信（如后台服务 ↔ UI）用 `LocalSocket` 自封装 RPC；CPU 密集型任务用 NAPI（`.d.ts` 声明 + `CMakeLists` + `napi_init.cpp`）或 TaskPool/Worker 线程。

---

## 工程结构速览

## 工程结构速览

```
MyApp/                                # 项目根（App 工程）
 AppScope/                            # 全局：app.json5(bundleName/版本/图标) + 全局 resources
 build-profile.json5                  # 应用级：签名 / products / SDK 版本 / 模块清单
 oh-package.json5                     # 应用级依赖（@ohos/hypium 测试、三方库等）
 hvigorfile.ts / hvigor/              # 构建插件入口 + hvigor 版本配置
 code-linter.json5                    # ArkTS/性能 lint 规则集

 entry/                               # 【HAP】主模块：UI + Ability
   build-profile.json5                # 模块构建选项（stageMode / 混淆 / targets）
   oh-package.json5                   # 模块依赖：file: 引用本地 HAR/HSP
   obfuscation-rules.txt              # 混淆规则
   src/main/
      ets/ (entryability / pages / components / common …)
      resources/ (base / dark / en_US / zh_CN / rawfile / resfile)
      module.json5                    # 模块配置：abilities / 权限 / extensionAbilities / routerMap

 business_core/                       # 【HAR】业务内核（可复用逻辑层，不含 UI）
   Index.ets                          # 桶导出（export { ... }）
   build-profile.json5
   src/main/
      ets/ (models/*.ts, services/*.ts, utils/*.ts …)
      module.json5                    # "type": "har"

 native_bridge/                       # 【HAR + Native】含 C++ 原生层时才需要
   Index.ets
   build-profile.json5                # externalNativeOptions(CMake) / nativeLib
   src/main/
      ets/ (types/Index.d.ts …)
      cpp/ (CMakeLists.txt, napi_init.cpp)
      module.json5                    # "type": "har"
```

要点：**一个 App 工程 = 1 个 HAP（entry）+ N 个 HAR**。HAR 通过 `oh-package.json5` 的 `file:` 本地引用接入；HAR 用 `Index.ets` 做桶导出对外暴露 API；Native 库以 `.so` + `.d.ts` 形式被 HAR 依赖。

---

## 分主题方法论

每个主题给"问题 → 落地 → 关键代码/配置 → 注意事项"，长内容下沉到 `references/`。

### 1. 项目文件管理与模块拆分

- **问题**：功能多、要跨项目复用、还要接 Go/C 内核，单 HAP 塞不下也不利于复用。
- **落地**：三层模块 —— `entry`(HAP) 依赖 `proxy_core`(HAR) 与 `xb_components`(HAR)；Native `.so` 被 `proxy_core` 依赖；外部仓库经 git submodule 引入。
- **关键配置**：
  ```json5
  // entry/oh-package.json5 —— HAP 用 file: 引用本地 HAR
  { "dependencies": { "proxy_core": "file:../proxy_core", "xb_components": "file:./../xb_components" } }
  ```
  ```json5
  // proxy_core/oh-package.json5 —— HAR 依赖本地 .so（NAPI 类型包）
  { "main": "Index.ets",
    "dependencies": { "libproxy_core.so": "file:./src/main/cpp/types/libproxy_core" } }
  ```
  ```properties
  # .gitmodules —— 子模块复用
  [submodule "xb_components"]
    path = xb_components
    url = https://gitee.com/xiaobai-studio/xb_components.git
  ```
- **注意**：根 `build-profile.json5` 的 `modules` 段登记所有模块及其 `srcPath`；HAR 的 `module.json5` 必须 `"type": "har"`；HAR 用 `Index.ets` 桶导出，调用方 `import { X } from 'proxy_core'`。
- 详见 `references/project-structure.md`。

### 2. ArkTS 语法规范（严格类型）

- **问题**：ArkTS 是 TS 的严格子集，禁用 `any`/动态属性/结构化逃逸，写法不对编译直接报错。
- **落地**：跨边界数据声明 `interface`（纯数据）或 `class`（带方法/默认值）；`JSON.parse` 结果立即 `as T`；字典用 `Record<K,V>`；枚举用 `enum`（可带字符串值）；泛型类/基类抽公共逻辑；null 安全用 `?`/`??`/`?.`/`!`。
- **关键代码**：
  ```ts
  // interface 描述数据形状（HTTP/JSON/DB 出入参）
  interface IpInfo { status: string; country: string; lat: number; query: string }
  const info = JSON.parse(data.result as string) as IpInfo      // 立即断言

  // class 带默认值 + 静态工厂 + 方法
  export class SubscriptionInfo {
    upload = 0; download = 0; total = 0; expire = 0
    static formHString(info: string | undefined): SubscriptionInfo { /* 解析 */ }
  }

  // enum 带字符串值（与后端协议对齐）
  export enum ProxyMode { Global = "GLOBAL", Rule = "RULE", Direct = "DIRECT" }

  // 泛型基类（数据源复用，见数据源主题）
  export class BaseDataSource<T> implements IDataSource { /* ... */ }

  // Record 当字典
  getSelectedMap(): Record<string, string> { const o: Record<string,string> = {}; /*...*/ return o }
  ```
- **注意**：不要用对象字面量当类型（要 `interface`）；不要给无类型对象动态加属性；类属性必须显式初始化或在构造器赋值；遍历 `Map`/`Object.keys` 转 `Record` 要显式类型；`as` 断言代替 `any`。lint 会提示"Function may throw exceptions"（建议 try/catch）、deprecated API、未用变量等。
- 详见 `references/arkts-language.md`。

### 3. module.json5 模块配置

- **问题**：声明 Ability、权限、扩展能力（VPN/备份/卡片）、设备类型、路由表、深链接。
- **落地**：`abilities` 配主 UIAbility（含 `skills` 入口与深链接 `uris`）；`requestPermissions` 声明权限（user_grant 需 `reason`+`usedScene`）；`extensionAbilities` 配 VPN/backup/form；`routerMap` 指向系统路由表；`backgroundModes` 配长时任务。
- **关键配置**：
  ```json5
  {
    "module": {
      "name": "entry", "type": "entry", "mainElement": "EntryAbility",
      "deviceTypes": ["phone", "tablet", "2in1"],
      "abilities": [{
        "name": "EntryAbility", "srcEntry": "./ets/entryability/EntryAbility.ets",
        "exported": true,
        "backgroundModes": ["dataTransfer", "location"],
        "skills": [
          { "entities": ["entity.system.home"], "actions": ["action.system.home"] },
          { "actions": ["ohos.want.action.viewData"], "uris": [{ "scheme": "clash", "host": "install-config" }] }
        ]
      }],
      "requestPermissions": [
        { "name": "ohos.permission.INTERNET" },
        { "name": "ohos.permission.LOCATION", "reason": "$string:permission_reason_xxx",
          "usedScene": { "abilities": ["EntryAbility"], "when": "inuse" } }
      ],
      "extensionAbilities": [
        { "name": "ClashVpnAbility", "srcEntry": "./ets/entryability/ClashVpnAbility.ets", "type": "vpn" },
        { "name": "EntryFormAbility", "type": "form", "metadata": [{ "name": "ohos.extension.form", "resource": "$profile:form_config" }] }
      ],
      "routerMap": "$profile:route_map"
    }
  }
  ```
- **注意**：`INTERNET` 是 system_grant 不需要 `reason`；扩展能力默认 `exported:false`；深链接 scheme 在 `skills.uris` 声明后 `onCreate`/`onNewWant` 解析 `want.uri`。
- 详见 `references/build-and-module-config.md`。

### 4. build-profile.json5 构建配置

- **问题**：签名、产物（product）、SDK 版本、ABI 过滤、构建模式、混淆，分应用级与模块级两层。
- **落地**：根 `build-profile.json5` 配 `signingConfigs` + `products`(含 `compatibleSdkVersion`/`targetSdkVersion`/`runtimeOS`/`abiFilters`) + `buildModeSet` + `modules` 清单；模块 `build-profile.json5` 配 `apiType:stageMode` + `buildOptionSet`(release 混淆) + `targets`(default/ohosTest)；Native 模块额外配 `externalNativeOptions`(CMake) + `nativeLib`(strip)。
- **关键配置**：
  ```json5
  // 根 build-profile.json5（节选）
  { "app": {
      "signingConfigs": [{ "name": "default", "type": "HarmonyOS", "material": { /* cer/p7b/p12 */ } }],
      "products": [{ "name": "default", "signingConfig": "default",
        "compatibleSdkVersion": "5.0.2(14)", "targetSdkVersion": "5.0.2(14)", "runtimeOS": "HarmonyOS",
        "buildOption": { "strictMode": { "useNormalizedOHMUrl": true },
          "externalNativeOptions": { "abiFilters": ["arm64-v8a", "x86_64"] } } }],
      "buildModeSet": [{ "name": "debug" }, { "name": "release" }] },
    "modules": [
      { "name": "entry", "srcPath": "./entry", "targets": [{ "name": "default", "applyToProducts": ["default"] }] },
      { "name": "proxy_core", "srcPath": "./proxy_core" },
      { "name": "xb_components", "srcPath": "./xb_components" } ] }
  ```
- **注意**：SDK 版本只在 `products` 里写一处，别和 `app` 顶层混写；`useNormalizedOHMUrl:true` 是多 HAR 工程的推荐；release 混淆见混淆主题；签名材料路径是本机绝对路径（别提交私钥到公共仓库）。
- 详见 `references/build-and-module-config.md`。

### 5. resources 资源目录管理

- **问题**：全局资源 vs 模块资源、多语言、深浅色、二进制大文件、资源引用方式。
- **落地**：
  - **全局**：`AppScope/resources`（app 级 string/media，如 `app_name`、`layered_image`）。
  - **模块**：`entry/src/main/resources/`，`base/element`(color/string/float/string_array/自定义)、`base/media`、`base/profile`(main_pages/route_map/form_config/backup_config)。
  - **限定目录**：`dark/`(深色)、`en_US`/`zh_TW`/`zh_HK`(多语言)，同名键覆盖 `base`。
  - **大文件**：`rawfile/`(原样打包，路径读，如 html/音频/图片) + `resfile/`(安装到沙箱只读，如 `.mmdb`/`.dat` 数据库)。
- **关键代码**：
  ```ts
  // 引用：$r('app.<type>.<name>') / $rawfile('path')
  Text($r('app.string.Home'));  Image($r('app.media.clash_box_blue'))
  // 代码取值
  getContext(this).resourceManager.getStringSync($r('app.string.Home').id)
  // resfile 读到沙箱（geoip 数据库初始化）
  let geoIp = await readFile(this.context?.resourceDir + "/geoip.metadb")
  ```
- **注意**：`profile` 目录放 JSON 配置（页面表/路由表/卡片表），`module.json5` 用 `$profile:xxx` 引用；`main_pages.json` 登记 `@Entry` 页面路径；颜色深浅色靠 `base` + `dark` 同名覆盖（见 UI 那份 skill）。
- 详见 `references/resources-management.md`。

### 6. 网络请求（http / rcp / 本地 Socket RPC）

- **问题**：普通 REST 请求、带容错的多源探测、与本地 VPN 核心进程的跨进程通信。
- **落地**：
  - **http**：`http.createHttp().request(url, opts)`，回调或 Promise 风格，`JSON.parse(result as string) as T`，用完 `destroy()`。
  - **rcp**：`@kit.RemoteCommunicationKit`，更现代的请求方式（项目里用于 IP 探测）。
  - **多源容错**：定义 `IpResolver[]` 数组，逐个 `try` 直到成功。
  - **本地 Socket RPC**：UI 进程经 `socket.constructLocalSocketInstance()` 连接 `filesDir/*.sock`，自封装 `sendMessageRequest(method, params)` / `callbackRequest`（带防抖、超时、EOF 分包），与 VPN 扩展进程通信。
- **关键代码**：
  ```ts
  // http Promise 封装
  export function getIpInfo(ip: string): Promise<IpInfo> {
    return new Promise((resolve, reject) => {
      let req = http.createHttp()
      req.request(`http://ip-api.com/json/${ip}`, (err, data) => {
        if (!err && typeof data.result === 'string') resolve(JSON.parse(data.result) as IpInfo)
        else reject(new Error('...'))
        req.destroy()
      })
    })
  }
  // 本地 Socket RPC（跨进程调用 VPN 核心）
  let client = socket.constructLocalSocketInstance()
  await client.connect({ address: { address: this.context?.filesDir + '/clash_go.sock' }, timeout: 1000 })
  client.send({ data: JSON.stringify({ method, params }) })
  ```
- **注意**：`http` 需 `ohos.permission.INTERNET`；请求务必设 `connectTimeout`/`readTimeout` 并在 finally `destroy()`；本地 socket 通信要处理 EOF 分包、超时 reject、`Connection refused`（服务被系统回收）等场景；RPC 方法用 `enum ClashRpcType` 统一编号。
- 详见 `references/networking-and-ipc.md`。

### 7. NAPI 原生互操作（C++ / .so）

- **问题**：接入 Go 编译的 Clash 内核、需要 C/C++ 处理 tun fd、线程回调。
- **落地**：`cpp/CMakeLists.txt` 定义 `add_library(xxx SHARED napi_init.cpp)` + 链接 `libace_napi.z.so`；`napi_init.cpp` 用 `napi_define_properties` 注册函数、`napi_module_register` 注册模块；`cpp/types/libxxx/Index.d.ts` 声明 TS 签名；HAR 经 `oh-package.json5` `file:` 依赖该类型包，ArkTS 侧 `import { fn } from 'libxxx.so'`。
- **关键代码**：
  ```cpp
  // napi_init.cpp
  static napi_value Init(napi_env env, napi_value exports) {
    napi_property_descriptor desc[] = {
      { "add", nullptr, Add, nullptr, nullptr, nullptr, napi_default, nullptr },
      { "startFlClash", nullptr, nativeStartTun, ... }
    };
    napi_define_properties(env, exports, sizeof(desc)/sizeof(desc[0]), desc);
    return exports;
  }
  static napi_module demoModule = { .nm_register_func = Init, .nm_modname = "proxy_core", ... };
  extern "C" __attribute__((constructor)) void RegisterProxy_coreModule(void) { napi_module_register(&demoModule); }
  ```
  ```ts
  // types/libproxy_core/Index.d.ts —— TS 侧签名
  export const startFlClash: (fd: number, callback: (id: number, fd: number) => void) => number;
  ```
- **注意**：跨线程回调用 `napi_threadsafe_function`；`build-profile.json5` 配 `externalNativeOptions.abiFilters` 与 release `nativeLib.debugSymbol.strip`；`.d.ts` 的 `nm_modname` 要和 `oh-package.json5`/导入名一致；lint 会提示"module for 'libxxx.so' is not verified"（确保 .d.ts 正确即可）。
- 详见 `references/networking-and-ipc.md`。

### 8. 数据持久化（relationalStore / preferences / PersistentStorage）

- **问题**：结构化数据（配置档案）入库、轻量 KV、UI 状态跨重启保留。
- **落地**：
  - **relationalStore**：`getRdbStore` + 建表 + `RdbPredicates` 增删改查 + `ResultSet` 游标读取，封装成 Repo 类（`ProfileRepo`）。
  - **preferences**：卡片 ID 等轻量列表（`getPreferencesSync` + `getSync/putSync/flushSync`）。
  - **PersistentStorage / AppStorage**：UI 配置类持久化（见另一份 skill 的状态主题）。
- **关键代码**：
  ```ts
  // ProfileRepo —— relationalStore 封装
  this.store = await relationalStore.getRdbStore(context, { name: 'fsclash.db', securityLevel: relationalStore.SecurityLevel.S1 })
  this.store?.executeSql("CREATE TABLE IF NOT EXISTS Profiles(id TEXT PRIMARY KEY, name TEXT, ...)")
  const predicates = new relationalStore.RdbPredicates('Profiles'); predicates.equalTo('id', uuid)
  const cursor = await this.store!.query(predicates)
  if (cursor.rowCount > 0) { cursor.goToNextRow(); /* cursor.getString(0) ... */ }
  const input: ValuesBucket = { id, name, type, /* ... */ }
  old.rowCount > 0 ? await this.store!.update(input, predicates) : await this.store!.insert("Profiles", input)
  ```
- **注意**：`ValuesBucket` 字段类型受限（用 `boolean ? 1 : 0` 存布尔）；游标读完按列索引取值并兜底 try/catch；复杂对象 `JSON.stringify` 存 TEXT 列、读时 `JSON.parse as T`；Repo 模式把 SQL 与 UI 隔离。
- 详见 `references/data-persistence.md`。

---

### 9. 编程规范与高性能编程（官方规范校准）

- **问题**：ArkTS 不仅有"编译能不能过"的硬约束，还有一套官方编码规范与高性能写法，直接影响可读性、可维护性与运行时性能（尤其是动画/长列表/计算热点）。
- **落地**：
  - **命名**：类/枚举/命名空间 `UpperCamelCase`；变量/方法/参数 `lowerCamelCase`；常量/枚举值 `UPPER_SNAKE_CASE`；布尔名加 `is`/`has`/`can`，避免否定式（`isError` 而非 `isNoError`）。
  - **格式**：2 空格缩进禁 Tab；行宽 ≤120；控制语句必带 `{}`；单引号；一行一变量声明；运算符放行末。
  - **实践**：显式 `private`/`public` 修饰符（含 private 属性的类不能用对象字面量初始化）；`Number.isNaN()` 判 NaN；数组遍历优先 `forEach`/`map`/`filter`；`finally` 不写 return/break/throw；数组类型用 `T[]`。
  - **高性能**：不变量用 `const`；`number` 变量不混整型/浮点；循环提取不变量；用参数传值替代闭包；避免可选参数；纯数值计算用 `TypedArray`；避免稀疏数组、联合类型数组；热点循环不频繁 `throw`。
- **关键代码**：
  ```ts
  // 高性能：循环不变量提取 + const + TypedArray
  const info = TimeBetter.info[num - TimeBetter.start];        // 提到循环外
  for (let i = 0x8000; i > 0x8; i >>= 1) { if ((info & i) != 0) total++; }

  const a = Int32Array.from([1, 2, 3]);                        // 纯数值用 TypedArray
  function addWithParams(left: number = 0, right: number = 0): number { return left + right; } // 默认参数替代可选参数
  ```
- **注意**：性能建议是"建议级"，常规业务代码以可读性优先；但在 `@Component` 的 `build`/帧回调、`LazyForEach` 数据源、密集计算等路径上应严格遵从。规范与避坑（编译错误）相互独立，二者都要过。
- 详见 `references/coding-standards-and-performance.md`。

---

## 标准执行流程（新建/扩展这套工程）

1. **定模块边界**：UI→HAP(`entry`)，可复用内核→HAR，跨项目组件→HAR(submodule)，CPU/C 逻辑→Native(.so)。
2. **建依赖关系**：HAP 的 `oh-package.json5` `file:` 引 HAR；HAR `Index.ets` 桶导出；Native 经 `.so` + `.d.ts` 被 HAR 依赖；根 `build-profile.json5` 登记 `modules`。
3. **配工程文件**：根 `build-profile.json5`（签名/products/SDK）；各模块 `build-profile.json5`（stageMode/混淆/targets）；`module.json5`（ability/权限/扩展/路由）。
4. **建资源体系**：`AppScope/resources` 全局；模块 `resources/base` 兜底 + `dark`/语言限定目录；大文件进 `rawfile`/`resfile`；`profile` 放 JSON 配置表。
5. **写 ArkTS 代码**：模型用 `.ts`(interface/class/enum)，UI 用 `.ets`；网络/RPC/持久化各自封装成类或函数模块。
6. **接原生（按需）**：`CMakeLists` + `napi_init.cpp` + `types/.d.ts`，`build-profile` 配 ABI/strip。
7. **校验**：开 `code-linter.json5` 规则；逐项排查 ArkTS 严格模式报错（无 any、显式类型、null 安全）；release 前确认混淆白名单与签名。

---

## 交付自检 Checklist

- [ ] 模块按职责拆分：HAP 只放 UI/Ability，可复用内核/模型下沉 HAR，跨项目组件用 submodule
- [ ] HAR 用 `Index.ets` 桶导出，HAP 经 `oh-package.json5` `file:` 引用；HAR `module.json5` 为 `"type":"har"`
- [ ] 根 `build-profile.json5` 的 `modules` 段登记了所有模块及 `srcPath`
- [ ] SDK 版本只在 `products` 单点声明，未与 `app` 顶层混写；多 HAR 工程开 `useNormalizedOHMUrl`
- [ ] 纯逻辑/模型用 `.ts`，含 ArkUI 装饰器/`$r` 的用 `.ets`
- [ ] 无 `any`/无动态属性；跨边界数据有 `interface`/`class`；`JSON.parse(x) as T` 立即断言
- [ ] 字典用 `Record<K,V>`；枚举用 `enum`（协议值用字符串枚举）；类属性显式初始化
- [ ] null 安全用 `?`/`??`/`?.`，`!` 仅在确知非空处使用
- [ ] `module.json5`：user_grant 权限带 `reason`+`usedScene`；扩展能力 `exported:false`；深链接在 `skills.uris`
- [ ] 资源：全局进 `AppScope`，模块进 `resources/base` + 限定目录同名覆盖；大文件进 `rawfile`/`resfile`
- [ ] `profile` JSON 配置（main_pages/route_map/form_config）用 `$profile:` 引用；代码只用 `$r`/`$rawfile`
- [ ] HTTP 请求设超时 + finally `destroy()`，需 `INTERNET` 权限；多源探测有容错
- [ ] 跨进程 RPC 处理 EOF 分包/超时/连接拒绝；方法用 enum 统一编号
- [ ] NAPI：`.d.ts` 签名与 `nm_modname`/导入名一致；`build-profile` 配 `abiFilters` 与 release `strip`
- [ ] 持久化：relationalStore 用 Repo 封装，`ValuesBucket` 布尔存 0/1，游标读取有兜底；复杂对象 JSON 存取
- [ ] release 混淆白名单覆盖了反射/JSON 字段/Native 导出名；签名材料不入公共仓库
- [ ] 命名/格式遵循官方规范（UpperCamelCase 类型、lowerCamelCase 变量、UPPER_SNAKE 常量、2 空格缩进、单引号、控制语句带 `{}`）
- [ ] 性能敏感路径（build/帧回调/数据源/热点循环）：const 不变量、number 不混整浮、循环提取不变量、避免闭包/可选参数、纯数值用 TypedArray、不频繁 throw

---

## 文件索引

| 文件 | 用途 |
|---|---|
| `SKILL.md` | 本文件：工程结构、核心原则、8 大主题方法论、执行流程、自检清单 |
| `references/project-structure.md` | 模块拆分（HAP/HAR/Native/submodule）、依赖关系、桶导出、`.ts` vs `.ets`、oh-package 详解 |
| `references/arkts-language.md` | ArkTS 严格语法全量范式：interface/class/enum/泛型/Record/类型断言/null 安全/单例/数据源/lint 规避 |
| `references/build-and-module-config.md` | build-profile.json5（应用级/模块级/Native）、module.json5（ability/权限/扩展/路由）、hvigor、混淆配置 |
| `references/resources-management.md` | 资源目录全景：AppScope vs 模块、element/media/profile、rawfile/resfile、多语言/深色限定目录、$r/$rawfile/资源管理器 |
| `references/networking-and-ipc.md` | http/rcp 网络请求、多源容错、本地 Socket RPC 自封装、NAPI 原生互操作（CMake/napi_init/.d.ts） |
| `references/data-persistence.md` | relationalStore（Repo 模式/建表/谓词/游标/ValuesBucket）、preferences、PersistentStorage/AppStorage、文件读写 |
| `references/coding-standards-and-performance.md` | 官方 ArkTS 编程规范（命名/格式/编程实践）+ 高性能编程实践（const/整浮分离/循环不变量/闭包/TypedArray/稀疏数组/异常），含自检清单 |

---

> 网络状态查询、ZIP 归档/解压、Worker 线程、缓存清除、持久化统计等系统工程 API 详见 → `references/system-apis.md`
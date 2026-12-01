# 网络请求 / 跨进程 RPC / NAPI 原生互操作

## 1. http 请求（@kit.NetworkKit）

回调式 → Promise 封装是项目主范式：创建 → 请求 → 断言解析 → `destroy()`。

```ts
import { http } from '@kit.NetworkKit'

interface IpInfo { status: string; country: string; query: string /* ... */ }

export function getIpInfo(ip: string): Promise<IpInfo> {
  return new Promise<IpInfo>((resolve, reject) => {
    let httpRequest = http.createHttp()
    httpRequest.request(`http://ip-api.com/json/${ip}`, (err: Error, data: http.HttpResponse) => {
      if (!err) {
        if (typeof data.result === 'string') {
          try { resolve(JSON.parse(data.result) as IpInfo) }
          catch (e) { reject(new Error('无法解析响应: ' + e.message)) }
        } else { reject(new Error('返回值不是 string')) }
      } else { reject(new Error(JSON.stringify(err))) }
      httpRequest.destroy()           //  务必释放
    })
  })
}
```

带 header / 超时（订阅更新、下载配置）：

```ts
const resp = await httpRequest.request(this.url, {
  header: { "User-Agent": this.globalUa ?? "clash.meta/1.18.7" },
  connectTimeout: 20000, readTimeout: 20000
})
const disposition = resp.header["content-disposition"] as string   // 取响应头
if (resp.result) await this.save(resp.result as string | ArrayBuffer, vailConfig)  // 结果可能是 string 或 ArrayBuffer
```

> 需 `ohos.permission.INTERNET`。务必设 `connectTimeout`/`readTimeout`，并在回调/finally `destroy()`。

## 2. rcp（Remote Communication Kit）+ 多源容错

`@kit.RemoteCommunicationKit` 是更现代的请求方式；项目用"解析器数组逐个 try"的容错模式探测公网 IP。

```ts
import { http } from "@kit.NetworkKit"
import { JSON } from "@kit.ArkTS"

export interface IpResolver { url: string; resolve: (json: object, text: string) => string }

const ipInfoSources: IpResolver[] = [
  { url: "https://ipwho.is/?fields=ip&output=csv", resolve: (j) => j["ip"] as string },
  { url: "https://ipinfo.io/ip",                   resolve: (j, text) => text },
  { url: "https://ifconfig.me/ip/",                resolve: (j) => j["ip"] as string },
]

export async function CallIpResolver(ip: string | undefined, resolver: IpResolver | string): Promise<string | null> {
  let req = http.createHttp()
  const url = typeof resolver == "string" ? resolver : resolver.url
  try {
    const resp = await req.request((url + (ip ?? "")), { connectTimeout: 5000, readTimeout: 2000 })
    if (resp.responseCode !== 200) return null
    if (typeof resolver == "string") return resp.result.toString()
    const result = resolver.resolve(JSON.parse(resp.result as string), resp.result.toString())
    return result
  } catch (e) {
    console.error("CallIpResolver error", url, e.message); return null
  } finally { req.destroy() }
}

export async function checkIp(): Promise<string> {
  for (let source of ipInfoSources) {        // 逐源尝试，第一个成功即返回
    const r = await CallIpResolver(undefined, source)
    if (r && r != "") return r
  }
  return "Unknown"
}
```

## 3. 本地 Socket RPC（UI 进程 ↔ VPN 核心进程）

UI 进程与独立的 VPN ExtensionAbility 进程通过 `filesDir` 下的 `.sock` 文件通信。自封装 `sendMessageRequest`（请求-响应，带防抖/超时/EOF 分包）与 `callbackRequest`（流式订阅）。

```ts
import { socket } from '@kit.NetworkKit'
import { JSON, util } from '@kit.ArkTS'

// 请求-响应式
async sendMessageRequest(method: number, params: (string | number | boolean)[] = [])
  : Promise<string | number | boolean | undefined> {
  return new Promise(async (resolve, reject) => {
    let client = socket.constructLocalSocketInstance()
    let text = new util.TextDecoder()
    let fullMessage = ''
    let timeout = true
    // 防抖聚合分包，遇 EOF 结束
    let parseMessage = debounce((message) => {
      timeout = false
      this.ParseMessage(message.replace("EOF", ""), resolve, reject)
      client.close()
    }, 200)
    client.on('message', (value: socket.LocalSocketMessageInfo) => {
      fullMessage += text.decodeToString(new Uint8Array(value.message), { stream: true })
      parseMessage(fullMessage)
    })
    setTimeout(() => { if (timeout) { reject("请求超时"); client.close() } }, 10000)  // 超时兜底
    client.on("error", () => reject("rpc client error"))

    let socketPath = this.context?.filesDir + '/clash_go.sock'
    if (method == ClashRpcType.startClash || method == ClashRpcType.stopClash)
      socketPath = this.context?.filesDir + '/ClashBox.sock'
    if (!await fileIo.access(socketPath, fs.AccessModeType.EXIST)) { reject(""); return }

    client.connect({ address: { address: socketPath }, timeout: 1000 }).then(() => {
      this.active = true
      client.send({ data: JSON.stringify({ method, params }) })
    }).catch((e: Error) => {
      this.active = false
      if (e.message == "Connection refused") promptAction.showToast({ message: "VPN服务被系统回收" })
      reject(e)
    })
  })
}

// 解析统一响应（含错误分流）
async ParseMessage(buf: string, resolve: Function, reject: Function) {
  try {
    let json = JSON.parse(buf) as RpcResult        // { result, error }
    if (!json.error || json.error == "") resolve(json.result)
    else { promptAction.showToast({ message: json.error }); resolve(json.error) }
  } catch (e) { reject("JSON解码失败: " + JSON.stringify(e)) }
}
```

流式订阅（日志/消息持续推送，返回"取消函数"）：

```ts
async callbackRequest(method: number, params: (string|number|boolean)[], callBack: (m: string) => void): Promise<() => void> {
  return new Promise((resolve, reject) => {
    let tcp = socket.constructLocalSocketInstance()
    tcp.on('message', (value) => {
      let dd = new util.TextDecoder().decodeToString(new Uint8Array(value.message))
      for (const element of dd.split("EOF")) {        // EOF 分包
        if (element != "") { try { callBack((JSON.parse(element) as RpcResult).result as string) } catch {} }
      }
    })
    tcp.connect({ address: { address: this.context?.filesDir + '/clash_go.sock' }, timeout: 3000 })
      .then(() => { tcp.send({ data: JSON.stringify({ method, params }) }); resolve(() => tcp.close()) })
      .catch((e: Error) => reject(e))
  })
}
```

RPC 方法用枚举统一编号（请求端与服务端共享）：

```ts
export enum ClashRpcType {
  queryTrafficNow, queryProxyGroup, queryProviders, changeProxy, healthCheck,
  load, startClash, stopClash, validConfig, setLogObserver, vpnOptions, setOptionState /* ... */
}
```

## 4. 启动/停止 VPN 扩展进程

```ts
import { vpnExtension } from "@kit.NetworkKit"
const vpnWant = {
  bundleName: this.context?.applicationInfo.name, abilityName: "ClashVpnAbility",
  parameters: { "ClashCore": coreType, requestId }
} as Want
await vpnExtension.stopVpnExtensionAbility(vpnWant)     // 先停
await vpnExtension.startVpnExtensionAbility(vpnWant)    // 再起
// 启动后读锁文件校验是否成功（扩展进程在 onCreate 写入 vpn_ipc.lock）
```

## 5. NAPI 原生互操作（C++ / .so）

四件套：`CMakeLists.txt`（构建）+ `napi_init.cpp`（注册）+ `types/libxxx/Index.d.ts`（TS 声明）+ `oh-package.json5`（依赖）。

```cmake
# cpp/CMakeLists.txt
cmake_minimum_required(VERSION 3.5.0)
project(myNpmLib)
set(NATIVERENDER_ROOT_PATH ${CMAKE_CURRENT_SOURCE_DIR})
include_directories(${NATIVERENDER_ROOT_PATH} ${NATIVERENDER_ROOT_PATH}/include)
add_library(proxy_core SHARED napi_init.cpp)
target_link_libraries(proxy_core PUBLIC libace_napi.z.so hilog_ndk.z)
```

```cpp
// cpp/napi_init.cpp —— 注册函数 + 注册模块
static napi_value Add(napi_env env, napi_callback_info info) { /* napi_get_cb_info / napi_create_double ... */ }

EXTERN_C_START
static napi_value Init(napi_env env, napi_value exports) {
  napi_property_descriptor desc[] = {
    { "add", nullptr, Add, nullptr, nullptr, nullptr, napi_default, nullptr },
    { "startFlClash", nullptr, nativeStartTun, nullptr, nullptr, nullptr, napi_default, nullptr }
  };
  napi_define_properties(env, exports, sizeof(desc) / sizeof(desc[0]), desc);
  return exports;
}
EXTERN_C_END

static napi_module demoModule = { .nm_version = 1, .nm_register_func = Init, .nm_modname = "proxy_core", ... };
extern "C" __attribute__((constructor)) void RegisterProxy_coreModule(void) { napi_module_register(&demoModule); }
```

跨线程回调（C 线程 → JS 回调）用线程安全函数：

```cpp
napi_create_threadsafe_function(env, args[1], NULL, resourceName, 0, 1, NULL, NULL, NULL,
  [](napi_env env, napi_value js_cb, void* ctx, void* data) {
    CallbackData* cd = (CallbackData*)data;
    napi_value id, fd; napi_create_int32(env, cd->id, &id); napi_create_int32(env, cd->fd, &fd);
    napi_value params[2] = { id, fd };
    napi_call_function(env, nullptr, js_cb, 2, params, nullptr);
  }, &tsfn);
// 工作线程里：napi_call_threadsafe_function(tsfn, &callbackData, napi_tsfn_blocking);
```

TS 侧声明 + 导入：

```ts
// cpp/types/libproxy_core/Index.d.ts —— 与 napi 导出名一致
export const add: (a: number, b: number) => number;
export const startFlClash: (fd: number, callback: (id: number, fd: number) => void) => number;
```
```ts
// ArkTS 侧（HAR 内）
import { startFlClash } from 'libproxy_core.so'
```

## 注意事项

> - `http` 需 `INTERNET` 权限；请求设超时 + `destroy()`；响应 `result` 可能是 string 或 ArrayBuffer，按需断言。
> - 多源探测用"解析器数组逐个 try"，单源失败不中断。
> - 本地 socket RPC 必须处理三件事：**EOF 分包聚合**、**超时 reject**、**`Connection refused`（服务被系统回收）**。
> - RPC 请求/响应两端共用 `enum ClashRpcType` 编号；响应统一 `{ result, error }` 结构。
> - NAPI：`nm_modname`、`.d.ts` 导入名、`oh-package.json5` 的 `.so` 名三者一致；`build-profile.json5` 配 `abiFilters` 与 release `nativeLib.strip`。
> - 开启属性混淆时，NAPI 导出名/被反射访问的字段要进混淆白名单。

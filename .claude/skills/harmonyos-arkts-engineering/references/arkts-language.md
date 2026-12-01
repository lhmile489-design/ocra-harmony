# ArkTS 严格语法规范

> 本篇结合 `docs/develop-doc/鸿蒙开发基础语法/ArkTS语法.md` 官方文档校准。

ArkTS = TypeScript 的**严格子集**（为 AOT 性能去掉动态特性）。核心心法：一切都要有明确静态类型，不用 `any`，不给对象动态加属性。

## 0. 从 TS 到 ArkTS 的四条根本约束（官方）

1. **强制静态类型**：变量类型编译期确定，便于编译器验证正确性、减少运行时类型检查、提升性能。
2. **禁止运行时改变对象布局**：不能在执行期给对象增删属性、改类型。
3. **限制运算符语义**：如一元 `+` 只能作用于 number，不能用于其他类型。
4. **不支持 Structural typing（结构化类型）**：用名义类型（class/interface），不靠"形状相同即兼容"。

> 兼容 TS/JS 生态，可复用已有 TS/JS 代码，但新代码须遵守上述约束。详见官方《从 TypeScript 到 ArkTS 的适配规则》。

## 1. interface vs class 的选择

- **interface**：纯数据形状（HTTP/JSON/DB 出入参、配置项），无方法、无默认值、无运行时存在。
- **class**：需要默认值、构造逻辑、方法、静态工厂、被 `@Observed` 观察时。

```ts
// interface：描述数据结构
interface IpInfo {
  status: string; country: string; countryCode: string;
  lat: number; lon: number; query: string;
}
interface LocationInfo { country: string; province: string; city: string }

// 可选属性用 ?，只读用 readonly
export interface ProxyItem {
  readonly name: string
  latency: number
  type: string
  id?: string
  g?: string
  isShowFavoriteProxy?: boolean
}

// class：带默认值 + 静态工厂 + 方法
export class SubscriptionInfo {
  upload = 0; download = 0; total = 0; expire = 0
  static formHString(info: string | undefined): SubscriptionInfo {
    const si = new SubscriptionInfo()
    if (!info) return si
    const map = {} as Record<string, number>
    for (let kv of info.split(";")) { const p = kv.trim().split("="); map[p[0]] = parseInt(p[1]) }
    si.upload = map["upload"] ?? 0; si.total = map["total"] ?? 0
    return si
  }
}

// class 带构造逻辑（流量值自动换算单位）
export class TrafficValue {
  value: number; show: number; unit: TrafficUnit
  constructor(value: number) {
    this.value = value ?? 0
    if (this.value > Math.pow(1024, 3)) { this.show = this.value / Math.pow(1024, 3); this.unit = TrafficUnit.GB }
    else { this.show = this.value; this.unit = TrafficUnit.B }
  }
  toString() { return this.show.toFixed(0) + " " + this.unit }
}
```

## 2. enum（普通 + 字符串值）

```ts
// 普通数值枚举（RPC 方法编号，顺序即值）
export enum ClashRpcType {
  queryTrafficNow, queryProxyGroup, changeProxy, healthCheck,
  load, startClash, stopClash, validConfig, setOptionState
}
// 字符串枚举（与后端/协议字面量对齐）
export enum ProxyMode { Global = "GLOBAL", Rule = "RULE", Direct = "DIRECT" }
export enum LogLevel { Debug = "debug", Info = "info", Warning = "warning", Error = "error" }
export enum ProfileType { File, Url, External }   // 数值枚举存数据库 type 列
```

## 3. 类型断言：用 as 取代 any

ArkTS 禁用 `any` 当逃逸口。外部数据（JSON/DB/Want 参数）解析后**立即断言**为已声明类型：

```ts
const info = JSON.parse(data.result as string) as IpInfo        // HTTP 响应
const list = JSON.parse(result as string) as ConnectionInfo[]   // 数组
let core = want.parameters?.["ClashCore"] as ClashCore ?? ClashCore.mihomo  // Want 参数
const config = AppStorage.get<ClashConfig>("clashConfig")       // 泛型取值
// 构造结构化对象用 as（避免对象字面量缺字段报错）
const vpnWant = { bundleName: x, abilityName: "ClashVpnAbility", parameters: { requestId } } as Want
```

## 4. Record<K,V> 当字典

ArkTS 不允许任意对象动态加属性，键值映射用 `Record`：

```ts
const map = {} as Record<string, number>
map[key] = value                                  // OK：Record 允许字符串索引

// Map ↔ Record 互转
getSelectedMap(): Record<string, string> {
  const o: Record<string, string> = {}
  this.proxySelected.forEach((v, k) => { o[k] = v })
  return o
}
// Record → Map（从 DB 读 JSON 后）
let json = JSON.parse(c.getString(10)) as Record<string, string>
const m = new Map<string, string>()
Object.keys(json).forEach((k) => m.set(k, json[k]))
```

## 5. 泛型类 / 基类抽象

```ts
// 泛型基类：LazyForEach 数据源复用（实现 IDataSource）
export class BaseDataSource<T> implements IDataSource {
  private readonly listeners: DataChangeListener[] = []
  protected dataset: T[]
  constructor(dataset?: T[]) { this.dataset = dataset ?? [] }
  totalCount(): number { return this.dataset.length }
  getData(index: number): T { return this.dataset[index] }
  registerDataChangeListener(l: DataChangeListener): void { if (this.listeners.indexOf(l) < 0) this.listeners.push(l) }
  unregisterDataChangeListener(l: DataChangeListener): void {
    const p = this.listeners.indexOf(l); if (p >= 0) this.listeners.splice(p, 1)
  }
  notifyDataReload(): void { this.listeners.forEach(l => l.onDataReloaded()) }
  notifyDataAdd(i: number): void { this.listeners.forEach(l => l.onDataAdd(i)) }
}

// 子类继承泛型基类
@Observed
export class ProxyGroupItemDataSource extends BaseDataSource<ProxyGroup> {
  private dataArray: ProxyGroup[] = []
  totalCount(): number { return this.dataArray.length }
  pushData(data: ProxyGroup[]): void { this.dataArray = data; this.notifyDataAdd(this.dataArray.length - 1) }
}
```

## 6. interface 实现 + 接口型契约

```ts
// 接口定义业务契约（RPC 管理器）
export interface IClashManager {
  queryProxyGroups(model: ProxyMode): Promise<ProxyGroup[]>
  changeProxy(group: string, name: string): Promise<string>
  loadConfig(path: UpdateConfigParams): Promise<string>
  setLogObserver(observer: (log: LogInfo) => void): Promise<() => void>   // 高阶函数类型
}
// 类实现接口
export class SocketProxyService implements IClashManager { /* 实现全部方法 */ }
```

## 7. 单例模式（模块默认导出实例）

```ts
// 文件末尾导出单例实例，使用方 import 即拿到同一个
export default new ClashViewModel()
export default new SocketProxyService()

// 静态成员单例（全局配置/状态）
@Observed
export class AppState {
  static externalController = "0.0.0.0:9090"
  static versionName = ""
  static async init() { PersistentStorage.persistProp("appConfig", new AppConfig()) /* ... */ }
}
```

## 8. null 安全四件套

```ts
profile.autoUpdateDuration = data.configAutoUpdateTimeGapValue ?? 10   // ?? 空值合并
let onlyProxy = AppStorage.get<ClashConfig>("clashConfig")?.['only-proxy'] as boolean ?? true  // ?. 可选链
this.job?.()                                                          // 可选调用
acceptList.push(this.context?.applicationInfo.name as string)        // ! / as 在确知非空处
const cursor = await this.store!.query(predicates)                   // ! 非空断言（store 已 init）
```

## 9. 高阶函数 / 回调 / Promise 封装

```ts
// 回调式 → Promise 封装
export function getUpdateInfo(): Promise<Release> {
  return new Promise<Release>((resolve, reject) => {
    let req = http.createHttp()
    req.request(url, (err: Error, data: http.HttpResponse) => {
      if (!err && typeof data.result === 'string') resolve(JSON.parse(data.result) as Release)
      else reject(new Error('...'))
      req.destroy()
    })
  })
}
// 返回"取消函数"的订阅式 API
async setLogObserver(observer: (m: LogInfo) => void): Promise<() => void> {
  return this.callbackRequest(ClashRpcType.setLogObserver, [], (msg) => { if (msg) observer(JSON.parse(msg) as LogInfo) })
}
// 工具：防抖（闭包计时器）
function debounce(func: (s: string) => void, delay = 100) {
  let timer = 0
  return (s: string) => { clearTimeout(timer); timer = setTimeout(() => func(s), delay) }
}
```

## 10. 模块级函数导出 vs 类方法

纯工具用导出函数（无需实例化）；有状态/需复用的用类。

```ts
// 工具函数模块（DataUnitConvertUtils / TimeConvertUtil / ResourceStringUtil）
export function convertDataNumberT(bNumber: number): string { /* 按 1024 进位返回 "X GB" */ }
export function compareVersions(a: string, b: string): boolean {
  const pa = a.split('.').map(Number), pb = b.split('.').map(Number)
  for (let i = 0; i < Math.max(pa.length, pb.length); i++) {
    const na = pa[i] ?? 0, nb = pb[i] ?? 0
    if (na > nb) return true; if (na < nb) return false
  }
  return false
}
// 取资源字符串（需传 this 拿 context）
export function getResourceString(resource: Resource | string, __this: object): string {
  if (!resource) return ""
  if (typeof resource == "string") return resource
  return getContext(__this).resourceManager.getStringSync(resource.id)
}
```

## 11. 常见 lint/编译提示与规避

`code-linter.json5` 启用 `@performance/recommended` + `@typescript-eslint/recommended`，常见提示：

| 提示 | 含义 | 规避 |
|---|---|---|
| `Function may throw exceptions` | 调用可能抛异常的 API（fs/store/cursor） | 包 `try/catch`，给出兜底返回 |
| `module for 'libxxx.so' is not verified` | NAPI 模块未校验 | 确保 `.d.ts` 正确声明即可，运行不受影响 |
| `'x' is declared but its value is never read` | 未用变量/导入 | 删除未用导入/变量 |
| `signature ... is deprecated` | 用了废弃 API（如旧 `promptAction.showToast`） | 迁移到 `getUIContext().getPromptAction()` |
| 对象字面量不能当类型 | `(): { a: string }` | 抽成 `interface` |
| 不能用 `any`/`unknown` | 逃逸类型 | 声明真实类型 + `as` 断言 |

## 12. 官方语法补充（联合类型/别名/抽象类/泛型约束）

本项目用得相对少，但属 ArkTS 标准能力，按需采用：

```ts
// 联合类型 + instanceof 收窄
type Animal = Cat | Dog | number | string | null | undefined
function foo(a: Animal) { if (a instanceof Cat) { a.meow() } }

// 类型别名（数组/函数/泛型函数/可空对象）
type Matrix = number[][]
type Handler = (s: string, n: number) => string
type Predicate<T> = (x: T) => boolean
type NullableObject = Object | null

// 抽象类（不能实例化，可含实现与静态成员，区别于接口）
abstract class Base { abstract area(): number; common(): void {} }

// 泛型约束 + 默认值
interface Hashable { hash(): number }
class MyMap<K extends Hashable, V = string> { set(k: K, v: V) { k.hash() } }

// 函数/方法/构造器重载签名
function fmt(x: number): string
function fmt(x: string): string
function fmt(x: number | string): string { return x + '' }
```

字段初始化（官方强约束，等同 TS strictPropertyInitialization）：

```ts
class Person {
  name: string = ''          //  声明即初始化
  age?: number               //  可选 → 类型实为 number | undefined
  // bad: name: string       //  未初始化报错
  getName(): string { return this.name }
  // 若值可能 undefined，返回类型须如实标 string | undefined，调用方用 ?. 访问
}
```

接口 vs 抽象类（官方对比）：

| 维度 | interface | abstract class |
|---|---|---|
| 继承/实现 | 一个类可实现多个 | 一个类只能继承一个 |
| 方法实现 | 不能有（完全抽象） | 可有具体实现 |
| 静态成员/代码块 | 不能有 | 可有 |
| 构造函数 | 不能有 | 可有 |

## 注意事项

> - 类属性必须**显式初始化**或在构造器赋值，否则严格模式报错（见 `upload = 0`）。
> - 不要 `Object.assign` 重塑任意对象、不要给无类型对象动态加属性。
> - 解析外部 JSON 后**立即 `as T`**，后续才有类型补全与检查。
> - `Map`/`Set` 可用，但与 `PersistentStorage` 配合时注意它不支持嵌套对象持久化（需 JSON 化或 `copy()`）。
> - 数值别混 int/float、数组别混类型（AOT 去优化），见平台高性能 ArkTS 规则。
> - 抛错用 `throw new Error(msg)`，捕获处 `e.message`/`e.stack` 记日志。

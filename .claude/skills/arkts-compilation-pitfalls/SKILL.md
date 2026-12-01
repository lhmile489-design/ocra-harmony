---
name: arkts-compilation-pitfalls
description: >
  ArkTS compilation error reference for HarmonyOS development. When editing .ets files, always
  reference this skill to avoid known compilation pitfalls. Covers: `any`/`unknown` type
  restrictions, Kit namespace imports, `.ts` vs `.ets` rules, throw restrictions, type
  assertion alternatives, common type-mismatch patterns, strict null-safety errors, the
  JSON.parse Record pattern, globalThis-to-singleton migration, instanceof+as type guards,
  for-in/destructuring/spread restrictions, and the full official TS->ArkTS adaptation rule
  catalog with error codes (references/arkts-adaptation-rules.md), aligned with Huawei's latest
  docs (API 20/23).

  Trigger: When editing .ets files, encountering ArkTS compilation errors, doing HarmonyOS
  development, or the user mentions compilation/build failures in an ArkTS project.
---

# ArkTS Compilation Pitfalls — 编译错误避坑指南

## 何时加载（When to load）

- 当编辑 `.ets` 文件时，遇到 ArkTS 编译报错（类型错误、语法限制、Kit 导入失败）时加载。
- 当 hvigor 构建失败、显示 ArkTS 相关错误码（arkts-xxxx）时加载。
- 当需要预防 ArkTS 严格模式常见坑点时加载。

## 何时不加载 / 边界（Boundaries）

- 运行时崩溃（jscrash / 白屏）而非编译期错误 → 用 `arkts-runtime-fix`。
- 需要新建项目 → 用 `deveco-create-project`。

---

基于实战编译错误总结，每次修改 `.ets` 文件时必须注意以下规则。

---

## 1. Kit namespace 导入问题

**症状**: `'XXX' is not exported from '@kit.YYY'`

**原因**: HarmonyOS API 23 存在多个 Kit namespace 路径，同一功能可能只在特定路径下导出。

| 错误路径 | 正确路径 | 说明 |
|----------|----------|------|
| `@kit.DeviceSecurityKit` → `huks` | `@kit.CryptoArchitectureKit` → `cryptoFramework` | HUKS 通用密钥库已整合到 CryptoArchitectureKit |
| `@kit.ArkData` → `preferences` | `@kit.ArkData` → `preferences` (正确) | preferences 路径不变 |

**黄金法则**: 修改涉及 HarmonyOS Kit API 的代码时，先确认目标 SDK 版本（本项目 `6.1.0(23)`）中该 API 的确切导入路径。不要在不确定时假设路径。

**安全方案**: 如果不需要真正的硬件级加密，使用 `util.Base64Helper` + `util.TextEncoder/TextDecoder` 实现简单的数据混淆，完全不依赖加密 Kit：
```typescript
import { util } from '@kit.ArkTS';

const encoder = new util.TextEncoder();
const data = encoder.encodeInto(text);
const base64 = new util.Base64Helper();
const encoded = base64.encodeToStringSync(data);
```

---

## 2. ArkTS `any`/`unknown` 类型限制 (arkts-no-any-unknown)

**规则**: ArkTS 严格禁止 `any` 和 `unknown` 类型出现在任何变量声明、参数、返回值中。

### 2.1 `AppStorage.get()` 返回类型推断

**错误写法**:
```typescript
const token = AppStorage.get('data')         //  推断为 any/unknown
const token = AppStorage.get('data') as string  //  as 断言同样触发错误
```

**正确写法**:
```typescript
const token: string | undefined = AppStorage.get<string>('data')  //
const token: string = AppStorage.get<string>('data') ?? ''        //
```

### 2.2 catch 块参数类型

**错误写法**:
```typescript
catch (error) {
  throw error  //  error 类型是 any/unknown，不能 throw
}
```

**正确写法**:
```typescript
catch (e) {
  console.error(`[Tag] 操作失败: ${JSON.stringify(e)}`)  //  JSON.stringify 接受任意类型
  // 不要 throw e; 如果需要传播错误，用 Error 包装：
  throw new Error(`操作失败: ${JSON.stringify(e)}`)  //
}
```

---

## 3. ArkTS throw 限制

**规则**: `throw` 语句只能抛出 `Error` 类实例，不能抛出任意类型（如 string、普通对象）。

**错误写法**:
```typescript
throw error           //  error 是 any/unknown
throw 'something wrong'  //  不能 throw 字符串
```

**正确写法**:
```typescript
throw new Error('something wrong')                    //
throw new Error(`包装: ${JSON.stringify(error)}`)     //  包装原有错误
// 最佳实践：不 throw，在函数内处理错误并返回安全值
return null  //  推荐（对于 load 类操作）
```

---

## 4. `.ts` 文件不能导入 `.ets` 文件

**规则**: ArkTS 编译器禁止 `.ts` 文件导入 `.ets` 文件。

**错误信息**: `"Importing ArkTS files in JS and TS files is forbidden"`

**解决方案**:
1. 将项目所有 `.ts` 文件重命名为 `.ets`
2. 特别注意：导入路径通常不带扩展名，所以只需重命名文件即可，无需修改 import 语句

```bash
# 重命名即可，import 路径自动适配
mv request.ts request.ets
```

**检查清单**: 创建新文件时，在 HarmonyOS 项目中始终使用 `.ets` 扩展名。不要创建 `.ts` 文件。

---

## 5. API 响应类型一致性

**问题**: 后端接口多次定义 `code` 字段，类型不一致导致编译错误。

**症状**: `"types 'number' and 'string' have no overlap"` 当对比 `res.code === '200'` 但接口定义为 `code: number`

**修复流程**:
1. 在 model/API 定义文件中将 `code: string` 统一改为 `code: number`
2. 将所有 `code === '200'` 和 `code == '200'` 改为 `code === 200`
3. 使用 grep 确认无遗漏：`\.code\s*[=!]==?\s*['"]200['"]`

**最佳实践**: 新接口定义时，`code` 字段统一使用 `number` 类型。

---

## 6. 重构时的属性引用检查

**问题**: 重构代码时删除了看似未使用的属性，但该属性仍在 `build()` / `@Builder` 方法中被引用。

**症状**: `'xxx' does not exist on type 'ComponentName'`

**预防措施**:
1. 删除属性前，全文搜索属性名（包括 `this.xxx` 引用）
2. 特别注意 `@Builder` 方法绑定 (`bindSheet`, `bindContentCover`) 中的 `this.xxx` 引用
3. 鸿蒙组件中，URL/配置常被多个 `@Builder` 共享，不适合过早提取到外部

**案例**: 重构时删除了 `huaweiAgreementUrl` 属性（因为认为 URL 可从 ApiConfig 获取），但 `build()` 中的 `bindSheet` 仍通过 `this.huaweiAgreementUrl` 引用它。

---

## 7. JSON.parse / 动态对象的标准范式 (arkts-no-any-unknown)

**症状**: `JSON.parse` 返回 `any`，直接取属性触发 `arkts-no-any-unknown`；或 `obj.field` 报 `arkts-no-props-by-index`。

**规则**: `JSON.parse` 结果统一声明为 `Record<string, Object>`，取值时逐个 `as` 到目标类型。

```typescript
//  错误
let data = JSON.parse(str);
this.v = data.v;              // any 传播

//  正确
let data: Record<string, Object> = JSON.parse(str);
this.v = data.v as number;
this.s = data.s as string;
```

**配套**: 不能用 `Object.assign` 做拷贝（`arkts-limited-stdlib`）。浅/深拷贝用 `Object.keys` 手写：
```typescript
function shallowCopy(obj: object): object {
  let n: Record<string, Object> = {};
  for (let key of Object.keys(obj)) { n[key] = obj[key]; }
  return n;
}
```

---

## 8. 严格空安全报错（strictNullChecks 高频）

ArkTS 强制开启严格空检查，以下是最常见的几类报错与改法：

| 报错 | 改法 |
|---|---|
| `Type 'A ｜ null' is not assignable to type 'A'` | 变量声明成 `A ｜ null`，用前判空 `if (a != null)`；确定非空用 `a!` |
| `Cannot invoke an object which is possibly 'undefined'` | 可选方法调用前 `if (a.foo) { a.foo() }` |
| `Variable 'a' is used before being assigned` | 声明 `let a: A ｜ null = null`，用前判空 |
| `Function lacks ending return statement` | 补 else 返回，或返回类型加 `｜ undefined` |

**可空属性初始化优先级**（对象/函数类型不确定如何初始化时）：
1. 推荐 `prop?: A`（即 `prop: A | undefined = undefined` 的语法糖）；
2. `prop: A | null = null`（`null` 仅编译期检查，**无运行时开销**，性能优于 undefined 联合类型）。

**易错点 — 函数类型联合需加括号**：
```typescript
//  被解析为 (action:string)=>(void|null)
handleClick: (action: string) => void | null = null;
//  用括号区分联合类型
handleClick: ((action: string) => void) | null = null;
```

---

## 9. 类型守卫：instanceof + as（arkts-no-is）

**规则**: ArkTS 不支持 `arg is Foo` 类型谓词，也不支持 `<Foo>x` 尖括号断言。用 `instanceof` 收窄后 `as` 转换。

```typescript
//  function isFoo(arg: any): arg is Foo { ... }
//
function doStuff(arg: Object): void {
  if (arg instanceof Foo) {
    let foo = arg as Foo;   // 收窄后必须显式 as
    console.info(foo.foo);
  }
}
```

注意：`instanceof` 左操作数必须是**引用类型对象实例**，`42 instanceof Number` 在 ArkTS 中编译报错（arkts-instanceof-ref-types）。

---

## 10. globalThis → 单例对象 (arkts-no-globalthis)

**规则**: 不支持 `globalThis` 和全局作用域。跨模块共享数据优先 `import`/`export`；必须全局态时用**单例**。

```typescript
// GlobalContext.ets —— 注意：单例不能定义在 HAR 中（HAR 会被多个 HAP 各打一份，无法单例）
export class GlobalContext {
  private constructor() {}
  private static instance: GlobalContext;
  private objects = new Map<string, Object>();
  public static getContext(): GlobalContext {
    if (!GlobalContext.instance) { GlobalContext.instance = new GlobalContext(); }
    return GlobalContext.instance;
  }
  getObject(key: string): Object | undefined { return this.objects.get(key); }
  setObject(key: string, value: Object): void { this.objects.set(key, value); }
}
```

---

## 11. 遍历 / 解构 / 展开的限制

| 禁止 | 规则名 | 改法 |
|---|---|---|
| `for (let k in obj)` | arkts-no-for-in | `Object.entries(obj)` + `for-of`；数组用下标 `for(i=0;i<a.length;i++)` |
| `let [a, b] = arr` | arkts-no-destruct-decls/assignment | 临时变量 / 索引：`let a = arr[0]` |
| `{ ...obj }` 对象展开 | arkts-no-spread | 逐属性赋值；数组展开仅限剩余参数和数组字面量 |
| `'k' in obj` | arkts-no-in | `instanceof`；判属性用 `Object.keys` 遍历 |
| `delete obj.p` | arkts-no-delete | 声明 `p: T ｜ null`，置 `null` |
| `Map` 解构 `for (let [k,v] of map)` | arkts-no-destruct-assignment | `for (let arr of map) { let k = arr[0]; let v = arr[1]; }` |

---

## 12. 类型转换与一元运算符

- **只用 `as T`**，不用 `<T>value`（arkts-as-casts）。基本类型转引用用 `new`：`new Number(5)`。
- **一元 `+`/`-`/`~` 仅作用于数值**（arkts-no-polymorphic-unops）：字符串转数字用 `Number.parseInt('5')` / `new Number('5')`，不要 `+'5'`。
- **`catch` 不标类型**（arkts-no-types-in-catch）：`catch (e)` 后 `let err = e as BusinessError`。
- **泛型 throw 用 as Error**（arkts-limited-throw）：`throw error as Error`。

---

## 13. 工厂函数替代构造签名 / 类当值

**症状**: `arkts-no-ctor-signatures-type` / `arkts-no-classes-as-obj`，常见于把"类本身"当配置值传递、或用 `new this.xxx()`。

```typescript
//  controller: ControllerConstructor = Controller; new this.controller('x')
//  用工厂函数类型
type ControllerConstructor = () => Controller;
class TestMenu {
  public controller: ControllerConstructor = () => new Controller('abc');
  createController(): Controller | null {
    return this.controller ? this.controller() : null;
  }
}
```

---

## 14. `@Builder` 方法体只能写 UI 组件语法（10905209）

**症状**: hvigor 报 `10905209 ArkTS Compiler Error`，错误信息为 `Only UI component syntax can be written here.`，通常定位到 `@Builder` 方法内部的 `const` / `let` / 普通赋值语句。

**根因**: `@Builder` 方法体不是普通 TypeScript 函数体，顶层只能写 ArkUI 组件、条件渲染、循环渲染、组件属性链等 UI 语法。不能在 `@Builder` 顶层声明局部变量。

**错误写法**:
```typescript
@Builder
PetCard(item: Pet): void {
  const selected = this.currentPet != null && this.currentPet.id === item.id;
  Row() {
    Text(selected ? '当前' : item.name)
  }
}
```

**正确写法**:
```typescript
private isSelectedPet(id: number): boolean {
  const pet = this.currentPet;
  return pet != null && pet.id === id;
}

@Builder
PetCard(item: Pet): void {
  Row() {
    Text(this.isSelectedPet(item.id) ? '当前' : item.name)
  }
}
```

**修复流程**:
1. 在报错文件中搜索 `@Builder` 后面的 `const` / `let` / 普通赋值语句。
2. 把计算逻辑移到普通 `private` helper 方法，`@Builder` 中只调用 helper。
3. 若只是列表项选中、标题、头像、展示文本等派生值，一律用 `private xxx(): string/boolean/number` 承接。
4. 修复后用 `rg -n "^\\s*(const|let)\\s+" <file>` 复核报错行；注意此命令会命中普通方法里的声明，需要人工确认是否在 `@Builder` 范围内。

---

> **完整官方适配规则目录（约 60 条规则名 + 错误码 + 改法）见 `references/arkts-adaptation-rules.md`。**
> 遇到 `arkts-xxx` 报错或十位错误码（如 `10605008`）时，先在该目录定位再重构。

---

## 编译前自检清单

修改 `.ets` 文件后、触发构建前：

- [ ] 所有 `catch (e)` 中没有 `throw e`，只用 `console.error` + `JSON.stringify(e)`；catch 不标类型，需要时 `e as BusinessError`
- [ ] 所有 `AppStorage.get()` 使用泛型形式 `<Type>` 并有显式类型标注
- [ ] 没有 `as Type` 之外的断言（不用 `<T>value`）；基本类型转引用用 `new Number()`
- [ ] 没有 `.ts` 文件导入 `.ets` 文件
- [ ] 所有 API `code` 比较使用数字类型（`=== 200` 而非 `=== '200'`）
- [ ] 删除/重命名属性前已全文搜索确认所有引用
- [ ] 导入的 Kit API 在目标 SDK 版本中确实存在
- [ ] `JSON.parse` 结果声明为 `Record<string, Object>`，取值逐个 `as`；拷贝用 `Object.keys` 而非 `Object.assign`
- [ ] 可空属性按优先级初始化：`prop?: A` ＞ `prop: A｜null = null`；函数类型联合加括号 `((..)=>void)｜null`
- [ ] 类型守卫用 `instanceof` + `as`，不用 `is`；`instanceof` 左值为引用类型实例
- [ ] 无 `globalThis`/全局变量，跨模块用 import/export 或单例（单例不放 HAR）
- [ ] 无 `for-in`（用 `Object.entries`+`for-of`）、无解构声明/赋值、无对象展开 `{...obj}`、无 `delete`/`in`
- [ ] 一元 `+`/`-`/`~` 只作用于数值，字符串转数字用 `Number.parseInt()`
- [ ] 构造签名/把类当值的场景改用工厂函数 `type Ctor = () => T`
- [ ] `@Builder` 方法体顶层只写 UI 组件语法；无 `const`/`let`/普通赋值，派生值移到普通 helper 方法
- [ ] 无 `any`/`unknown`、无 `@ts-ignore`/`@ts-nocheck`、无函数表达式（用箭头函数）、无 `var`（用 `let`）

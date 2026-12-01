# ArkTS 适配规则全量目录（官方规则名 + 错误码）

> 来源：华为官方《从TypeScript到ArkTS的适配规则》《适配指导案例》（HarmonyOS feature-20260402，对应 API 20/23）。
> 级别说明：**错误** = 不遵从会编译失败；**警告** = 当前不影响编译，将来可能编译失败，应尽快整改。
> 用法：编译报错时按错误码或规则名（如 `arkts-no-any-unknown`）在本表定位，按"改法"列重构。

---

## 1. 类型系统（强制静态类型）

| 规则名 | 错误码 | 级别 | 禁止 | 正确改法 |
|---|---|---|---|---|
| `arkts-no-any-unknown` | 10605008 | 错误 | `any` / `unknown` 类型 | 显式声明具体类型；不确定的对象用 `Object` 或 `Record<string, Object>` |
| `arkts-strict-typing-required` | 10605146 | 错误 | `@ts-ignore` / `@ts-nocheck` 注释关类型检查 | 删除注释，按报错修类型 |
| 强制严格类型检查 | 10605999 | 错误 | 关闭 noImplicitReturns / strictFunctionTypes / strictNullChecks / strictPropertyInitialization | 显式标注返回类型、可空类型、初始化属性 |
| `arkts-no-untyped-obj-literals` | 10605038 | 错误 | 无类型对象字面量（赋给 `any`/`Object`/带方法或有参构造或 `readonly` 的类） | 用 `class`/`interface` 显式标注类型；带参构造用 `new` |
| `arkts-no-noninferrable-arr-literals` | 10605043 | 错误 | 元素类型不可推断的数组字面量 | 元素 `as C` 或给数组 `: C[]` 标注 |
| `arkts-no-obj-literals-as-types` | 10605040 | 错误 | `let o: {x:number}` 对象字面量当类型 | 用 `class` / `interface` |
| `arkts-no-definite-assignment` | 10605134 | 警告 | `let v!: T` 确定赋值断言 | 声明时即赋值；属性优先 `prop?: T` 或 `prop: T｜null = null` |
| `arkts-no-inferred-generic-params` | 10605034 | 错误 | 仅靠返回值推断泛型参数 | 显式标注：`greet<string>()`、`new Map<string, C｜null>(...)`、`arr.map<[string, C]>(...)` |
| `arkts-no-structural-typing` | 10605030 | 错误 | 结构化类型（按形状等价） | 用继承 / 接口 / 类型别名建立显式关系 |
| `arkts-no-intersection-types` | 10605019 | 错误 | 交叉类型 `A & B` | `interface C extends A, B {}` |
| `arkts-no-conditional-types` | 10605022 | 错误 | 条件类型 `T extends U ? X : Y`、`infer` | 显式约束 `type X<T extends number> = T` 或用 `Object` |
| `arkts-no-mapped-types` | 10605083 | 错误 | 映射类型 `{ [P in keyof T]: ... }` | `Record<keyof T, V>` 或写具体类 |
| `arkts-no-utility-types` | 10605138 | 错误 | 除 `Partial`/`Required`/`Readonly`/`Record` 外的工具类型 | 改写为类/接口；`Partial<T>` 的 T 须为类或接口 |
| `arkts-no-typing-with-this` | 10605021 | 错误 | `this` 类型 | 用具体类名 |
| `arkts-no-aliases-by-index` | 10605028 | 错误 | 索引访问类型 `T[K]` | 用具体类型 |
| `arkts-no-type-query` | 10605060 | 错误 | `typeof x` 当类型用 | 直接写类型；跨文件用 `export { C }` 后 `import` |
| `arkts-no-as-const` | 10605142 | 错误 | `as const` / 字面量类型 | 写普通类型 `let x: string = 'hello'` |
| `arkts-as-casts` | 10605053 | 错误 | `<T>value` 尖括号断言 | 只用 `value as T`；基本类型转引用用 `new Number()` |
| `arkts-no-is` | 10605096 | 错误 | `arg is Foo` 类型谓词 | `instanceof` + `as` 收窄 |

## 2. 变量、运算符与表达式

| 规则名 | 错误码 | 级别 | 禁止 | 正确改法 |
|---|---|---|---|---|
| `arkts-no-var` | 10605005 | 错误 | `var` | `let` |
| `arkts-identifiers-as-prop-names` | 10605001 | 错误 | 数字/字符串属性名 `{2:'x'}` | 用合法标识符；任意 key 用 `Map<Object, V>` |
| `arkts-no-props-by-index` | 10605029 | 错误 | `obj['field']` 索引访问字段 | 点访问 `obj.field`；动态 key 用 `Record` 后可 `rec['k'] as T` |
| `arkts-no-indexed-signatures` | 10605017 | 错误 | `[index:number]: T` 索引签名 | 用数组或 `Record<K,V>` |
| `arkts-no-destruct-assignment` | 10605069 | 错误 | 解构赋值 `[a,b]=[b,a]` | 临时变量 / 索引访问 |
| `arkts-no-destruct-decls` | 10605074 | 错误 | 解构声明 `let {x,y}=p` | `let x = p.x; let y = p.y` |
| `arkts-no-destruct-params` | 10605091 | 错误 | 参数解构 `fn({a,b})` | 传整对象/独立参数，函数体内取值 |
| `arkts-no-polymorphic-unops` | 10605055 | 错误 | `+'5'` / `-'5'` / `~'5'`（一元运算符作用于非数值） | `Number.parseInt('5')` / `new Number('5')` |
| `arkts-no-delete` | 10605059 | 错误 | `delete obj.prop` | 声明可空 `prop: T｜null`，置 `null` |
| `arkts-no-in` | 10605066 | 错误 | `'k' in obj` | `instanceof`；判属性用 `Object.keys(obj)` 遍历 |
| `arkts-no-for-in` | 10605080 | 错误 | `for (let k in obj)` | `for (let i=0;i<a.length;i++)` / `Object.entries(obj)` + `for-of` |
| `arkts-no-with` | 10605084 | 错误 | `with(Math){}` | 显式 `Math.PI` |
| `arkts-no-comma-outside-loops` | 10605071 | 错误 | 逗号运算符（仅 for 中允许） | 拆成多条语句 |
| `arkts-instanceof-ref-types` | 10605065 | 错误 | `instanceof` 左值为基本类型 | 左值须为引用类型对象实例 |
| `arkts-limited-throw` | 10605087 | 错误 | `throw 4` / `throw ''`（抛非 Error） | 只 `throw new Error(...)`；泛型 Error 用 `throw e as Error` |
| `arkts-no-types-in-catch` | 10605079 | 错误 | `catch (e: BusinessError)` | `catch (e)` 后 `let err = e as BusinessError` |

## 3. 函数

| 规则名 | 错误码 | 级别 | 禁止 | 正确改法 |
|---|---|---|---|---|
| `arkts-no-func-expressions` | 10605046 | 错误 | 函数表达式 `let f = function(){}` | 箭头函数 `let f = () => {}` |
| `arkts-no-nested-funcs` | 10605092 | 错误 | 函数内声明函数 | 用 lambda 变量 |
| `arkts-no-standalone-this` | 10605093 | 错误 | 普通函数/静态方法内用 `this` | 用类实例方法 / 传参 / 静态方法内用类名 |
| `arkts-no-generators` | 10605094 | 错误 | 生成器 `function*` / `yield` | `async`/`await` |
| `arkts-no-implicit-return-types` | 10605090 | 错误 | return 调用未标注返回类型的函数 | 给被调函数标注返回类型 |
| `arkts-no-func-props` | 10605139 | 错误 | 给函数对象加属性 `foo.bar=...` | 用 `class` 组织相关函数（静态方法） |
| `arkts-no-func-apply-call` | 10605152 | 错误 | `Function.apply` / `Function.call` | 用标准库重载 / 封装方法 / `...` 展开 |
| `arkts-no-func-bind` | 10605140 | 警告 | `Function.bind` | 箭头函数包裹 `() => this.foo()` |
| `arkts-no-ctor-signatures-funcs` | 10605106 | 错误 | 构造函数类型 `new (..) => T` | 工厂函数 `type Ctor = () => T` |

## 4. 类与接口

| 规则名 | 错误码 | 级别 | 禁止 | 正确改法 |
|---|---|---|---|---|
| `arkts-no-private-identifiers` | 10605003 | 错误 | `#field` 私有字段 | `private field` |
| `arkts-no-ctor-prop-decls` | 10605025 | 错误 | 构造函数参数声明字段 `constructor(private x)` | class 作用域内显式声明 + 构造里赋值 |
| `arkts-no-multiple-static-blocks` | 10605016 | 错误 | 多个静态块 | 合并为一个 `static {}` |
| `arkts-no-class-literals` | 10605050 | 错误 | 类表达式 `const C = class{}` | 显式 `class C {}` |
| `arkts-implements-only-iface` | 10605051 | 错误 | `class A implements 类B` | 只能 implements 接口 |
| `arkts-extends-only-class` | 10605104 | 错误 | 接口 extends 类 | 接口只能 extends 接口 |
| `arkts-no-method-reassignment` | 10605052 | 错误 | `obj.foo = bar` 改方法 | 用函数类型字段 / 继承 override |
| `arkts-no-classes-as-obj` | 10605149 | 警告 | 把 class 当值用（赋给对象、按 key 取静态） | 用工厂函数 / 直接 `C.value` |
| `arkts-no-call-signatures` | 10605014 | 错误 | 对象类型含 call signature `{ (a):b }` | 用函数类型 `type I = (v:string)=>void` 或 class |
| `arkts-no-ctor-signatures-type` | 10605015 | 错误 | 对象类型含构造签名 `{ new(s):T }` | 用 class / 工厂函数 |
| `arkts-no-ctor-signatures-iface` | 10605027 | 错误 | 接口含构造签名 `new(s):I` | 改普通方法 `create(s):I` |
| `arkts-no-extend-same-prop` | 106050102 | 错误 | 接口继承两个含同名方法的接口 | 拆分方法名 |
| `arkts-no-decl-merging` | 10605103 | 错误 | 类/接口声明合并 | 合并到一个声明 |
| `arkts-no-prototype-assignment` | 10605136 | 错误 | `C.prototype = {...}` | 在 class 内声明方法 |
| `arkts-no-new-target` | 10605132 | 错误 | `new.target` | 无原型概念，重构 |
| `arkts-unique-names` | 10605004 | 错误 | 类型名与变量/函数名重复 | 改名保证唯一 |

## 5. 枚举、模块与标准库

| 规则名 | 错误码 | 级别 | 禁止 | 正确改法 |
|---|---|---|---|---|
| `arkts-no-enum-mixed-types` | 10605111 | 错误 | 枚举成员类型混用 / 运行期表达式初始化 | 所有显式初始化成员同类型、编译期常量 |
| `arkts-no-enum-merging` | 10605113 | 错误 | enum 声明合并 | 合并到一个 enum |
| `arkts-no-require` | 10605121 | 错误 | `require()` / `import x = require()` | `import * as m from '...'` |
| `arkts-no-export-assignment` | 10605126 | 错误 | `export = X` | 常规 `export` / `import` |
| `arkts-no-special-imports` | — | 错误 | `import type {A} from '...'` | 普通 `import {A} from '...'` |
| `arkts-no-side-effects-imports` | — | 错误 | `import 'module'` 副作用导入 | 动态 `import('module')` |
| `arkts-no-misplaced-imports` | 10605150 | 错误 | import 前有其他语句（动态 import 除外） | 所有 import 置顶 |
| `arkts-no-ts-deps` / `arkts-no-tsdeps` | 10605147 | 错误 | `.ts`/`.js` 文件 import `.ets` | 把 `.ts` 改名为 `.ets`，或抽公共代码到 `.ts` |
| `arkts-no-ambient-decls` | 10605128 | 错误 | `declare module 'x' {}` | 从模块直接 import |
| `arkts-no-module-wildcards` | 10605129 | 错误 | 模块名通配 `'*!text'` | 用 namespace 声明 |
| `arkts-no-umd` | 10605130 | 错误 | UMD 模块 | `export`/`import` |
| `arkts-no-import-assertions` | 10605143 | 错误 | `import ... assert {type:'json'}` | 常规 import |
| `arkts-no-ns-as-obj` | 10605114 | 错误 | 命名空间当对象 `let m = NS` | `NS.x` 直接访问 |
| `arkts-no-ns-statements` | 10605116 | 错误 | 命名空间内非声明语句 | 放进 `export function init()` |
| `arkts-no-globalthis` | 10605137 | 警告 | `globalThis` / 全局作用域 | `import`/`export`；或**单例对象**（不能定义在 HAR 中） |
| `arkts-limited-stdlib` | 10605144 | 错误 | `eval`、`Object.assign/create/defineProperty/getPrototypeOf/freeze/fromEntries/...`、`Reflect.*`、`Proxy.*`、`__proto__` | 用 `Object.keys`/`Object.entries`/`for-of` 等手动实现 |
| `arkts-no-symbol` | 10605002 | 错误 | `Symbol()` API（仅支持 `Symbol.iterator`） | 重构去除 |
| `arkts-no-spread` | 10605099 | 错误 | 任意展开 `{...obj}`（对象展开不支持） | 数组展开仅限剩余参数/数组字面量；对象逐属性赋值 |
| `arkts-no-regexp-literals` | — | 错误 | 正则字面量 `/\s*/g` | `new RegExp('\\s*', 'g')` |
| `arkts-limited-esobj` | 10605151 | 警告 | 滥用 `ESObject` | 仅跨语言（.ts/.js）调用场景用；非互操作用具体类型 |
| `arkts-no-jsx` | 10605054 | 错误 | JSX | 不支持 |

---

## 6. 严格模式高频报错速查（StrictModeError）

| 报错信息 | 原因 | 改法 |
|---|---|---|
| 属性未初始化（strictPropertyInitialization） | 类属性未初始化也未在构造里赋值 | 声明时初始化 / 构造里赋值；对象类型 `prop?: A` 或 `prop: A｜null = null` |
| `Type '... ｜ null' is not assignable to type '...'` | 把可能为 null 的值赋给非空类型 | 变量声明为 `A｜null` 并做非空判断；确定非空用 `!` |
| `Cannot invoke an object which is possibly 'undefined'` | 调用可选属性方法 | 改必选 / 调用前 `if (a.foo)` 判空 |
| `Variable '*' is used before being assigned` | try 内赋值，catch/后续直接用 | 声明 `A｜null = null`，用前判空 |
| `Function lacks ending return statement...` | 分支未覆盖返回 | 补 else 返回 / 返回类型加 `｜undefined` |
| 函数返回类型 `void｜null` 被错误解析 | `(...)=>void｜null` 缺括号 | `((...)=>void)｜null` 用括号区分联合类型 |
| 严格函数类型检查失败 | 可选参 `(v?:string)` 与 `(v:string)` 不兼容 | 实参函数也用 `(v?: string)` |

---

## 7. 高频适配代码范式

```typescript
// ① JSON.parse —— 禁止 any，用 Record<string, Object> 再断言
let obj: Record<string, Object> = JSON.parse(str);
this.v = obj.v as number;
this.s = obj.s as string;

// ② 浅拷贝（不能用 Object.assign）
function shallowCopy(obj: object): object {
  let newObj: Record<string, Object> = {};
  for (let key of Object.keys(obj)) {
    newObj[key] = obj[key];
  }
  return newObj;
}

// ③ instanceof + as 做类型守卫（不能用 is）
function doStuff(arg: Object): void {
  if (arg instanceof Foo) {
    let foo = arg as Foo;
    console.info(foo.foo);
  }
}

// ④ catch 无类型标注，再 as
try { /* ... */ } catch (e) {
  let err = e as BusinessError;
  console.error(`${err.code}: ${err.message}`);
}

// ⑤ for-in → Object.entries + for-of
let p: Record<string, string> = { 'name': 'tom', 'age': '18' };
for (let ele of Object.entries(p)) {
  console.info(ele[1]);
}

// ⑥ globalThis → 单例对象（放在 HAP，不能放 HAR）
export class GlobalContext {
  private constructor() {}
  private static instance: GlobalContext;
  private objects = new Map<string, Object>();
  public static getContext(): GlobalContext {
    if (!GlobalContext.instance) {
      GlobalContext.instance = new GlobalContext();
    }
    return GlobalContext.instance;
  }
  getObject(key: string): Object | undefined { return this.objects.get(key); }
  setObject(key: string, value: Object): void { this.objects.set(key, value); }
}

// ⑦ 构造签名/类当值 → 工厂函数
type ControllerConstructor = () => Controller;
class TestMenu {
  public controller: ControllerConstructor = () => new Controller('abc');
  createController(): Controller | null {
    return this.controller ? this.controller() : null;
  }
}

// ⑧ 可空属性初始化（推荐可选属性写法）
class Test {
  public a: number = 0;          // 基本类型给默认值
  public d: I = { name: 'abc' }; // 对象类型给字面量
  public e: A | null = null;     // 不确定如何初始化的对象类型
  public foo?: () => void;       // 可选函数属性（= prop: (()=>void)|undefined = undefined 的语法糖）
}
```

---

## 8. 兼容模式 vs 标准模式

- `compatibleSdkVersion >= 10`：**标准模式**，所有 `.ets` 违反 ArkTS 语法直接编译失败。
- `compatibleSdkVersion < 10`：**兼容模式**，违规以 warning 提示，仍可编译，但需完全适配后才能切到标准模式。
- 应用环境限制：强制 `use strict`；禁用 `eval()`、`with(){}`、字符串造函数、循环依赖。
- `.ets` 可 import `.ets`/`.ts`/`.js`；`.ts`/`.js` **不可** import `.ets`。

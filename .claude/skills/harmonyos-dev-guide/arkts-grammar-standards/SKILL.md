---
name: arkts-grammar-standards
description: Load this skill when writing or modifying .ets files. Use it for ArkTS syntax rules, ArkTS-specific restrictions, TypeScript-to-ArkTS syntax differences, syntax compliance review, and ArkTS syntax questions.
---

# arkts-grammar-standards

## 何时加载（When to load）

- 当写或修改 `.ets` / `.ts` 文件时，遇到 ArkTS 语法规则问题时加载。
- 当需要了解 ArkTS 与 TypeScript 的语法差异时加载（如不支持 template literals、`any`、解构参数等）。
- 当需要日期计算、时间格式化等纯 ArkTS 逻辑范式时加载。

## 何时不加载 / 边界（Boundaries）

- 编译构建报错 → 优先用 `arkts-compilation-pitfalls` 或 `arkts-error-fixes`（它们有具体错误码）。
- 运行时崩溃 → 用 `arkts-runtime-fix`。
- ArkUI 组件/布局问题 → 用 `arkui-knowledge`。
- 工程结构/配置文件 → 用 `harmonyos-arkts-engineering`。

---

Use this skill before authoring ArkTS code and to answer ArkTS syntax and restriction questions with grounded references.

## Core authoring checklist

Before writing or modifying `.ets` files:

- Treat the code as ArkTS, not generic TypeScript.
- Do not use `any` or `unknown` unless the user explicitly allows it.
- Do not use `as` type assertions; use explicit types, constructors, or typed helper functions.
- Do not rely on structural typing; prefer named classes, interfaces, and explicit `implements` relationships.
- Do not use dynamic property access such as `obj[key]` as a normal modeling pattern; prefer direct property access with known names.
- Give object literals explicit type context through typed variables, typed parameters, or class/interface construction.
- Do not use inline object literal types; define a named interface or class instead.
- Do not use template literals such as `` `${value}` ``; use string concatenation and explicit conversion.
- Do not use namespaces as runtime values; import or reference the concrete exported value/type that is needed.
- Avoid restricted TypeScript patterns such as destructuring declarations, destructuring parameters, function expressions, nested local function declarations, class expressions, `delete`, `in`, `for...in`, and type queries like `typeof Foo`.

Prefer the bundled reference files over model memory. Keep the answer focused on:

- whether a syntax form is allowed
- what ArkTS expects instead
- whether the rule comes from the language guide or from the linter-derived summary
- which topic best matches the user's code or question

## Reference order

Read these files as needed:

1. `references/topic-aliases.json`
2. `references/basic-syntax.md`
3. `references/restrictions.md`
4. `references/ts-diff.md`

Use `basic-syntax.md` for normal ArkTS writing patterns.
Use `restrictions.md` when the question is about forbidden syntax, restricted operators, object literal rules, `Sendable`, or review comments.
Use `ts-diff.md` when the user is porting TypeScript or asking why a familiar TypeScript pattern does not work in ArkTS.

## Source rules

- Treat `basic-syntax.md` and `ts-diff.md` as guide-oriented summaries backed by the bundled ArkTS language guide sections.
- Treat `restrictions.md` as implementation-derived guidance based on the linter summary. Say that clearly when citing it.
- Do not present linter-derived restrictions as if they were verbatim official spec text.
- If both a guide-oriented explanation and a linter restriction apply, mention both and explain the relationship in one or two sentences.

## Response shape

Use this format unless the user asks for something else:

```markdown
- Topic: <short topic>
- Source: <guide-summary | linter-summary | ts-diff-summary>
- Reference: <reference file and section>
- Why it matches: <one sentence>
- Guidance: <one or two sentences>
```

If the user shows code, add a short rewrite suggestion after the guidance.

## Working rules

- Prefer direct syntax guidance over broad language tutorials.
- Prefer named ArkTS alternatives such as class, interface, explicit field type, arrow function, or direct property access.
- Keep citations short and traceable.
- Do not expand the answer into build, run, debug, or tool workflows unless the user explicitly asks for that after the syntax answer.

---

## 来自示例项目的补充（日期计算器，纯 ArkTS 语言层）

### 日期差值计算

```typescript
// 来源：日期计算器/entry/src/main/ets/views/DateInterval.ets
function calculationInterval(dateOne: string, dateTwo: string): string {
  // 解析日期字符串（格式 'yyyy/MM/dd'）
  let dateArrayOne: number[] = dateOne.split('/').map(Number);  // ArkTS 支持 .map(Number)
  let dateArrayTwo: number[] = dateTwo.split('/').map(Number);

  // 注意：Date 构造函数的 month 参数从 0 开始（0=1月）
  let firstDate: Date = new Date(dateArrayOne[0], dateArrayOne[1] - 1, dateArrayOne[2], 8, 0, 0, 0);
  let lastDate: Date  = new Date(dateArrayTwo[0], dateArrayTwo[1] - 1, dateArrayTwo[2], 8, 0, 0, 0);

  // 差值计算（设置时间为 8:00 避免夏令时偏差）
  const MILLISECONDS_PER_DAY = 1000 * 60 * 60 * 24;
  let days = Math.floor(Math.abs(lastDate.getTime() - firstDate.getTime()) / MILLISECONDS_PER_DAY);
  return days.toString();
}
```

> **ArkTS 语言陷阱**：`new Date(year, month, day)` 的 `month` 从 0 开始，传入"用户看到的月份数"需要 -1。
> 来源：`日期计算器/entry/src/main/ets/views/DateInterval.ets`

### 时间格式化纯函数

```typescript
// 来源：自定义计时器/entry/src/main/ets/viewmodel/TextTimerModifier.ets
const TIME_CONVERSION = 60;

function timeFormat(time: number): string {
  let hoursStr = Math.floor(time / 3600).toString();
  let minutesStr = (Math.floor(time / TIME_CONVERSION) % TIME_CONVERSION).toString();
  let secondsStr = Math.floor(time % TIME_CONVERSION).toString();
  if (minutesStr.length === 1) minutesStr = '0' + minutesStr;
  if (secondsStr.length === 1) secondsStr = '0' + secondsStr;
  return `${hoursStr}:${minutesStr}:${secondsStr}`;  // 注意：ArkTS 不支持 template literals，此处应改为字符串拼接
}

// ArkTS 合规写法（不使用 template literal）：
function timeFormat(time: number): string {
  let h = Math.floor(time / 3600).toString();
  let m = (Math.floor(time / 60) % 60).toString().padStart(2, '0');
  let s = Math.floor(time % 60).toString().padStart(2, '0');
  return h + ':' + m + ':' + s;
}
```

> **ArkTS 语言约束**：不支持 `template literals`（反引号字符串），改用 `+` 字符串拼接。
> 来源：`自定义计时器/entry/src/main/ets/viewmodel/TextTimerModifier.ets`

### Date 对象注意事项汇总

| 场景 | 正确用法 | 错误 |
|------|----------|------|
| 创建带时区日期 | `new Date(y, m-1, d, 8, 0, 0, 0)` | `new Date(y, m, d)` (month偏移) |
| 获取毫秒时间戳 | `date.getTime()` | - |
| 精确差值计算 | 统一时间设为 `8:00:00` | 使用默认时间（夏令时影响±1天） |
| AppStorage 值可能 undefined | `AppStorage.get<T>() ?? defaultValue` | 直接参与运算 |

### 交叉引用

- `harmonyos-arkts-engineering`：网络状态、归档/解压、缓存清除等系统工程 API（与本技能不重叠）
- 纯语言语法限制（本技能范围）↔ UI 组件（`arkui-knowledge` 范围）

### 来源（Sources）

- `日期计算器/entry/src/main/ets/utils/SwitchDate.ets`（农历转换）
- `日期计算器/entry/src/main/ets/views/DateInterval.ets`（日期差值计算）
- `自定义计时器/entry/src/main/ets/viewmodel/TextTimerModifier.ets`（时间格式化）

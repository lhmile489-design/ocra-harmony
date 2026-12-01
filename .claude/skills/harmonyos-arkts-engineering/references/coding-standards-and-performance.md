# ArkTS 编程规范与高性能编程实践

> 来源：华为官方《ArkTS编程规范》《ArkTS高性能编程实践》（基础入门 · 学习ArkTS语言）。
> 规则级别：**要求**（原则上必须遵从）/ **建议**（最佳实践，结合场景采纳）。
> 与 `arkts-compilation-pitfalls` skill 互补：那份讲"不写会编译失败"，本份讲"怎么写更规范、更快"。

---

## 一、命名规范

| 元素 | 风格 | 示例 |
|---|---|---|
| 类名、枚举名、命名空间名 | UpperCamelCase（首字母大写驼峰，名词，避免 Data/Info 模糊词） | `class User`、`enum UserType`、`namespace Base64Utils` |
| 变量名、方法名、参数名 | lowerCamelCase（小驼峰；方法用动词/动词短语） | `let userName`、`findUser(userName)`、`loadXxx`/`putXxx`/`isXxx`/`hasXxx` |
| 常量名、枚举值名 | 全大写 + 下划线 | `const MAX_USER_SIZE = 10000`、`TEACHER = 0` |

- 用正确英文单词、符合英文语法，**不用中文拼音**、不用单字母/非标准缩写。
- **避免否定布尔名**：用 `isError`/`isFound`，不用 `isNoError`/`isNotFound`（双重否定 `!isNotError` 难读）。布尔局部变量/方法加 `is`/`has`/`can`/`should` 前缀。

## 二、格式规范

- **空格缩进，禁用 Tab**：常规 2 空格，换行续行 4 空格。
- **行宽 ≤ 120 字符**（URL/命令/预处理 error 行可例外）。
- **控制语句必须加大括号**：`if`/`for`/`while`/`do` 即使单语句也加 `{}`。
- `switch` 的 `case`/`default` 缩进一层，标签后语句再缩进一层。
- 表达式换行时**运算符放行末**（`||`、`&&`、`+` 等表示"未结束"）。
- **每条语句只声明一个变量**（要求级）：不写 `let a = 1, b = 2`。
- 字符串**用单引号**。
- 对象字面量属性 **超过 4 个时统一换行**（要么全换行要么全同行）。
- `else`/`catch` 与前一个 `}` **同一行**：`} else {`、`} catch (e) {`。
- 大括号 `{` 与控制/声明语句同行：`function foo() {`。
- 空格规则：关键字（`if`/`for`/`while`/`switch`）与 `(` 间加空格；函数名与 `(` 间不加；二元/三元运算符两侧加空格；逗号/分号后加、前不加；数组 `[]` 内侧不加空格。

## 三、编程实践（编程规范要求/建议）

| 规则 | 级别 | 要点 |
|---|---|---|
| 添加可访问修饰符 | 建议 | 显式 `private`/`protected`/`public`。**类含 private 属性时无法用对象字面量初始化** |
| 浮点数保留小数点前后 0 | 建议 | 写 `0.5`/`2.0`/`-0.7`，不写 `.5`/`2.`/`-.7` |
| 判断 NaN 用 `Number.isNaN()` | 要求 | `Number.NaN !== Number.NaN` 恒为 true，禁用 `== Number.NaN` |
| 数组遍历优先 Array 方法 | 要求 | `forEach`/`map`/`every`/`filter`/`find`/`findIndex`/`reduce`/`some`，少写裸 for |
| 不在条件表达式中赋值 | 要求 | 禁 `if (isFoo = false)`，先赋值再判断 |
| `finally` 中不写 return/break/continue/throw | 要求 | 避免 finally 非正常结束影响异常传播与返回值 |
| 非互操作场景避免 `ESObject` | 建议 | ESObject 仅用于 ArkTS↔TS/JS 跨语言标注，否则引入跨语言开销 |
| 数组类型用 `T[]` | 建议 | 优先 `number[]` 而非 `Array<number>`，可读性更好 |

```typescript
// 类含 private 属性 → 不能用对象字面量初始化，必须 new
class C2 {
  private count: number = 0;
  public getCount(): number { return this.count; }
}
```

---

## 四、高性能编程实践

性能敏感场景（动画帧回调、长列表、循环热点、计算密集）务必遵从。

### 声明与表达式
- **不变量用 `const`**：帮助运行时优化。
- **`number` 变量不要整型/浮点型混用**：运行时区分整型与浮点，`let n = 1; n = 1.1` 会触发去优化。声明为整型就一直整型。
- **避免数值溢出**：加减乘/指数运算避免越过 `INT32_MAX(2147483647)`/`INT32_MIN(-2147483648)`；`&`、`>>>` 避免大于 `INT32_MAX`。溢出会走慢速分支。

### 循环
- **循环中提取不变量**：循环内不变的属性访问（如 `Time.info[num - Time.start]`）提到循环外存入 `const`，减少属性查找次数。

```typescript
//  提取循环不变量
const info = TimeBetter.info[num - TimeBetter.start];
for (let index = 0x8000; index > 0x8; index >>= 1) {
  if ((info & index) != 0) { total++; }
}
```

### 函数
- **用参数传递外部变量，避免闭包**：闭包有额外开销，性能敏感处把外部变量作为参数传入。
- **避免可选参数**：可选参数意味着可能 `undefined`，函数内要判空，造成开销。改用必选参数或默认参数 `left: number = 0`。

### 数组
- **纯数值计算用 TypedArray**：`Int8Array`/`Int32Array`/`Float64Array` 等，优于普通 `number[]`。
- **避免稀疏数组**：分配超过 1024 或稀疏数组会退化为 hash 表存储，访问慢。不要 `arr[9999] = 0`（中间留空洞）。
- **避免联合类型数组 / 整浮点混存**：`(number｜string)[]`、`[1, 1.1, 2]` 都拖慢；同类型分开存。

### 异常
- **避免在循环中频繁抛异常**：创建异常会构造栈帧。热点循环里用条件判断提前拦截，而非 `throw`。

```typescript
//  循环内用条件拦截替代频繁 throw
function sumBetter(num: number): number {
  let sum = 0;
  for (let t = 1; t < 100; t++) {
    if (num <= 0) { console.info('Invalid numbers.'); }
    sum += divBetter(t, num);
  }
  return sum;
}
```

---

## 五、性能/规范自检清单

- [ ] 命名：类/枚举/命名空间 UpperCamelCase，变量/方法 lowerCamelCase，常量 UPPER_SNAKE_CASE，无中文拼音、无否定布尔名
- [ ] 格式：2 空格缩进无 Tab，行宽 ≤120，控制语句带 `{}`，单引号，一行一变量声明
- [ ] 实践：显式访问修饰符，`Number.isNaN()` 判 NaN，数组遍历用 Array 方法，条件中不赋值，finally 不中断
- [ ] 性能：不变量 `const`，number 不混整浮，循环提取不变量，避免闭包/可选参数，纯数值用 TypedArray，避免稀疏/联合类型数组，热点循环不频繁 throw
- [ ] 数组类型写 `T[]`；非跨语言场景不用 ESObject

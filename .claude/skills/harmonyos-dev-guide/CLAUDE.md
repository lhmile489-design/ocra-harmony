# CLAUDE.md

本目录包含鸿蒙（HarmonyOS / DevEco）开发的 AI 辅助 Skills。遇到问题时，根据场景加载对应的 Skill。

## 场景 → Skill 路由

| 你遇到了什么 | 加载哪个 Skill |
|-------------|---------------|
| 编译报错、ArkTS 类型错误、build 失败 | `arkts-error-fixes` |
| 写 .ets 文件时不确定某个语法是否允许 | `arkts-grammar-standards` |
| 应用闪退、白屏、jscrash、运行时异常 | `arkts-runtime-fix` |
| ArkUI 组件、布局、状态管理、导航、对话框、手势 | `arkui-knowledge` |
| 新建鸿蒙工程、从零创建项目 | `deveco-create-project` |

## Skills 目录结构

```
arkts-error-fixes/           # ArkTS 编译错误修复（23 种错误类型）
 SKILL.md                 #   入口：错误分类速查表 → 详细解决方案
 reference/               #   每种错误的详细修复文档
 assets/                  #   错误示例 .ets 代码

arkts-grammar-standards/     # ArkTS 语法规范
 SKILL.md                 #   入口：编写 .ets 前的检查清单
 references/              #   basic-syntax.md / restrictions.md / ts-diff.md

arkts-runtime-fix/           # 运行时崩溃诊断修复
 SKILL.md                 #   入口：crash 诊断工作流
 SKILL_CN.md              #   中文版
 scripts/                 #   Node.js 诊断脚本（解析 crash log、拉取设备日志）

arkui-knowledge/             # ArkUI 组件开发知识
 SKILL.md                 #   入口：组件护栏、常见错误、质量检查
 references/              #   component-cookbook / api-guardrails / common-mistakes

deveco-create-project/       # ArkTS 工程创建
 SKILL.md                 #   入口：参数说明、执行步骤
 scripts/                 #   copy-template.mjs（模板拷贝脚本）
 application/             #   鸿蒙工程模板文件
```

## 核心工作流约束

### 构建 → 启动

```
修改代码 → build_project → 成功 → start_app
                ↓ 失败
         加载 arkts-error-fixes → 修复 → build_project → 成功 → start_app
```

铁律：
- **必须** `build_project` 成功才能 `start_app`
- **必须** `build_project` 成功才能结束任务
- 编译失败时**必须**加载 `arkts-error-fixes`
- `start_app` 优先物理设备 > 已连接模拟器 > 未启动模拟器

### ArkTS 语法铁律

- 禁止 `any` / `unknown`（除非用户明确允许）
- 禁止 `as` 类型断言
- 禁止动态属性访问 `obj[key]`，使用 `obj.knownKey`
- 禁止模板字符串 `` `${x}` ``，使用 `'str' + String(x)`
- 禁止函数表达式，使用箭头函数 `() => {}`
- 对象字面量必须有显式类型上下文，禁止内联对象字面量类型
- 禁止结构解构、`for...in`、`delete`、`in`、`typeof` 类型查询
- V1 和 V2 状态装饰器不能在同一组件混用

### UI 校验工具（严格门控）

`verify_ui` / `save_ui_screenshot` 只在用户**明确说**以下触发词时才能调用：
"验证UI""UI意图校验""测一下UI""verify ui""看下截图效果""做UI走查""visual acceptance"
- "加一个页面""改样式""修bug"**不是**触发词
- 单次会话最多 3 次调用

### 编译错误诊断

```
只看 ERROR 行，忽略 WARN
错误分类：
  - Type errors     → ArkTS 严格类型，用 arkts-error-fixes
  - Import errors   → 检查 oh-package.json5
  - Resource errors → 检查 resources/ 目录
  - Permission errors → 检查 module.json5
  - SDK version errors → 检查 build-profile.json5 的 compileSdkVersion
增量 build 失败 → 删除 .hvigor 和 build 目录重新构建
```

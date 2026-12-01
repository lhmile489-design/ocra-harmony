---
name: arkts-runtime-fix
description: Load for ArkTS/JavaScript jscrash, runtime crash, uncaught exception, stack trace, faultlog, or hilog diagnosis. Also load when the app 闪退/崩溃/白屏, exits after 点击/启动/launch, or build succeeds but runtime fails (no compile error). Use before broad Read/Glob on crash-only tasks.
---

# Harmony JSCrash Fixes

Use this skill to diagnose and fix ArkTS or JavaScript runtime crashes with minimal edits.

Use this skill's private Node scripts under `skills/arkts-runtime-fix/scripts/` to parse crash evidence, inspect recent faultlogger entries, or collect hilog when no better evidence is available.

If `node` is unavailable, stop and explain that the private scripts cannot run.

## When To Load

Load this skill when the issue looks like one of these:

- Runtime logs show `TypeError`, `ReferenceError`, `RangeError`, `SyntaxError`, `BusinessError`, or similar exceptions.
- The app exits, flashes back, or white-screens during launch or after a tap.
- The user provides a `jscrash` log, stack trace, or a temporary log file with `@file`.
- Build succeeds, but runtime behavior fails immediately.

## Do NOT Load / Boundaries

- Build/compile errors (ArkTS type mismatches, syntax errors) → use `arkts-error-fixes` or `arkts-compilation-pitfalls`.
- ArkTS language syntax questions → use `arkts-grammar-standards`.
- New project creation → use `deveco-create-project`.

## Core Approach

Prefer a concrete crash anchor before broad code exploration. A good anchor can come from:

- a provided crash log
- a stack trace
- a clear page or module named by the user
- a recent device-side faultlog or hilog when no better evidence is available

Avoid broad `Read` / `Glob` / `Explore` across the whole project until you have at least one concrete anchor such as:

- `error_type`
- `error_message`
- `suspected_file`
- `top_stack`
- or a clearly named crash entry point from the user

Do not over-collect logs. If the user already gave enough crash evidence, parse that evidence first and move into focused reading and minimal fixes.

## Tool And Script Contract

### Private Node scripts

Run the private scripts through Shell like this:

```bash
node "{SKILL_DIR}/scripts/<script>.mjs" ...
```

`{SKILL_DIR}` is the absolute path of this skill directory at runtime.

Scripts print stable `key: value` text to stdout. A non-zero exit code means the current step could not continue and the agent should report the reason instead of guessing.

## Preferred Flows

### Case A: The user already provided raw crash text

```bash
node "{SKILL_DIR}/scripts/jscrash-report.mjs" --log-text "{crashLog}" --bundle-name "{bundleName}" --include-text
```

### Case B: The user provided `@file` or a local log path

```bash
node "{SKILL_DIR}/scripts/parse-jscrash-log.mjs" --log-file "{logFilePath}" --bundle-name "{bundleName}" --include-text
```

### Case C: The user only described symptoms and did not provide logs

Log collection is optional here. Use it when you still need a concrete runtime anchor.

Before collecting device evidence:

1. Read `AppScope/app.json5` and take the exact `app.bundleName` value (for example `com.example.hmos.sample`). Use that string as `{bundleName}` in every script below.
2. Do not guess `bundleName` from `vendor`, module folder names, or prefixes such as `com.example`.
3. Resolve the target device:
   - If the user provided a `deviceId`, use it for every device-side command.
   - If no `deviceId` is provided, call `hdc_log(action="list_devices")` first.
   - If exactly one device is connected, use that device.
   - If multiple devices are connected, ask the user which device to inspect. Do not probe faultlogger, fetch faultlog, or collect hilog until the user selects a device.
   - If no devices are connected, report that device-side evidence cannot be collected and ask for a connected device or a local crash log.

After the user reproduces the crash on the selected device, inspect recent faultlogger evidence:

```bash
node "{SKILL_DIR}/scripts/probe-faultlogger.mjs" --bundle-name "{bundleName}" --device-id "{deviceId}" --max-age-minutes "30" --limit "10"
```

If `status: found`, fetch and parse the latest faultlog:

```bash
node "{SKILL_DIR}/scripts/fetch-faultlog.mjs" --faultlog-name "{latestFaultlog}" --device-id "{deviceId}" --output-dir "{tempDir}"
node "{SKILL_DIR}/scripts/parse-jscrash-log.mjs" --log-file "{localFaultlogPath}" --bundle-name "{bundleName}" --source file --include-text
```

If `status: not_found`, do not broad-read the project or guess from symptoms alone. Ask the user to reproduce the crash on the selected device, then probe faultlogger again immediately.

If faultlogger is unavailable, the reproduced crash still does not create a matching faultlog, or the parsed faultlog is still not enough, fall back to hilog:

```bash
node "{SKILL_DIR}/scripts/collect-hilog.mjs" --device-id "{deviceId}" --lines "4000" --output-dir "{tempDir}"
node "{SKILL_DIR}/scripts/parse-jscrash-log.mjs" --log-file "{hilogPathFromCollect}" --bundle-name "{bundleName}" --source hilog --include-text
```

## Output Contract

The leading `key: value` block from `jscrash-report.mjs` and `parse-jscrash-log.mjs` includes:

- `status`: `detected` | `no_crash_signature` | `parse_failed`
- `source`: `file` | `text` | `hilog` and similar sources
- `error_type`
- `error_message`
- `suspected_file`
- `top_stack`: `|`-joined frames
- `keywords`: comma-separated
- `next_action`

`--include-text` appends a human-readable summary after the structured block.

If `status: no_crash_signature`, explain that the evidence is weak and ask for a better log, clearer repro, or an additional runtime clue before broad code reading.

## Common Crash Signatures

| Signature | Typical Cause | First Fix Direction |
|---|---|---|
| `TypeError` on property access | Null or undefined state during render or lifecycle | Guard null state, initialize earlier, or move logic to a safer lifecycle |
| `ReferenceError` | Wrong scope, stale import, missing symbol | Fix symbol ownership, import path, or callback capture |
| `RangeError` | Invalid index, recursion loop, oversized access | Add bounds checks, break loops, clamp indexes |
| `BusinessError` / `ParameterError` | Framework API preconditions not met | Validate args, permissions, or call timing |

## Interpretation Rules

- Prefer application frames over framework noise.
- Treat the first concrete `.ets`, `.ts`, or `.js` path as the starting point, not the final truth.
- If the user gave repro steps, trust them over a simplistic stack-only guess.
- If the stack points to a non-entry page, assume an interaction-triggered path unless evidence proves a cold-start crash.
- Do not refactor broadly. Fix the crash path first.

## Conversational Shape

1. Say what evidence you already have.
2. If logs are missing, say whether you are using faultlogger or hilog to get a better anchor.
3. Once you have an anchor, switch into focused code reading and minimal fixing.

## Constraints

- Never claim a crash fix from prompt reasoning alone.
- Never replace a root-cause fix with retries, arbitrary delays, or broad defensive rewrites.
- If unfamiliar `@ohos.*` or `@kit.*` APIs are involved, check their constraints before editing.
- This skill does not decide the final compile / run / verification order; the primary agent owns that.

---

## 实战踩坑记录（高频崩溃根因）

### Pitfall A：AppStorage 不跨进程持久化（重复展示新手引导）

**症状**：
- 引导页/弹窗/任何"只展示一次"的 UI，**第一次进入应用 OK**，第二次重新启动应用又出现一次。
- 代码逻辑用了 `AppStorage.setOrCreate('xxxShown', true)` 来标记"已展示"。

**根因**：
- `AppStorage` 是**内存键值存储**，仅在当前 ability 进程生命周期内有效。应用退出后全部清空。
- 重新启动时 `AppStorage.get<boolean>('xxxShown') ?? false` → 拿到 `undefined` 兜底为 `false` → 又当首次展示。

**修复套路（硬约束）**：
- 任何需要跨进程记住的标志位，**必须在 `EntryAbility.onCreate` 里注册 `PersistentStorage.persistProp(key, defaultValue)`**：

```ts
// entry/src/main/ets/entryability/EntryAbility.ets
onCreate(...) {
  PersistentStorage.persistProp('guideShown', false);  // 注册后 AppStorage 该 key 即落盘
  PersistentStorage.persistProp('isLoggedIn', false);
  PersistentStorage.persistProp('colorModeType', 0);
  ...
}
```

- 业务代码继续用 `AppStorage.get` / `AppStorage.setOrCreate`，无需改动，但写入会自动持久化到本地。
- 千万**不要**用异步 `preferences` 读后用同步 `AppStorage.get` 判断"是否首次"——会有竞态：preferences 还没加载完 AppStorage 已读到默认值。`PersistentStorage` 的语义是同步加载（在 `persistProp` 注册时同步读取已落盘的值并写回 AppStorage）。

**判断口诀**：
> "进程内一次性 → `@State`；跨页面/跨组件一次性 → `AppStorage`；**关闭应用还要记住 → `PersistentStorage.persistProp` + AppStorage**。"

---

### Pitfall B：@Builder 跨闭包引用 `this.OtherBuilder()` → "Cannot read property bind of undefined"

**症状**：
- 把本组件的 `@Builder` 引用 (`this.myIndicator`) 传给第三方库 / 工具类 / `bindContentCover` / `bindSheet` 的某些重载。
- 库后续调用该 builder 时崩溃：`TypeError: Cannot read property bind of undefined`，堆栈定位到 builder 内部 `this.SomeOtherBuilder(...)` 调用行。

**根因**：
- 库把 builder 当成裸 `Function` 引用存起来异步调用，**`this` 上下文丢失**。
- builder 内任何 `this.foo(...)` / `this.HelperBuilder(...)` 都会解析为 `undefined`，库尝试 `.bind()` 时崩溃。

**修复套路**：
- 传给第三方/库的 `@Builder` 必须**完全自包含**，内部只用本地 `Column/Row/Text/Image/SymbolGlyph` 等原生组件。
- **禁止**在这种 builder 里写 `this.OtherBuilder(...)`、`this.helperMethod(...)`、引用 `this.someState` 也要谨慎（部分场景 OK，部分会丢）。
- 如确需复用公共 UI 块，把公共部分提取为**模块顶层 `function` + `@Builder`**，用 `wrapBuilder(...)` 调用：

```ts
// 顶层 builder（不依赖 this）
@Builder
function GuideBubble(badge: string, title: string, desc: string) {
  Column() {
    Text(badge)...
    Text(title)...
    Text(desc)...
  }
}

// 组件内传给库的 indicator
@Builder
myIndicator(): void {
  GuideBubble('1/2', '标题', '说明')  // 顶层函数引用，无 this
}
```

**同源问题**：
- `openCustomDialog(opts)` 单参重载里 `opts.builder` 传 `this.xxBuilder()` 也会触发 `observeComponentCreation2 of undefined`。
- 三方引导库的 `setHighLightIndicator(this.xxIndicator)` 同理。
- 任何"延后调用我们的 builder"的 API 都要按这个规则处理。

---

### Pitfall C：`AppStorage.get<T>(key) ?? default` 比 `AppStorage.get(key) === undefined` 更可靠

- ArkTS 严格模式下，类型推导对 `undefined` 判断有时不稳。
- 统一用 `?? default` 兜底，避免类型转换/可选链报错。

```ts
// 推荐
const seen = AppStorage.get<boolean>('guideShown') ?? false;

// 不推荐（类型不明、容易报 10605xx）
const seen: boolean | undefined = AppStorage.get('guideShown');
if (seen === undefined) { ... }
```

---

### 自检清单：实现"只展示一次"类逻辑前的快速 review

- [ ] 标志位的 key 是否在 `EntryAbility.onCreate` 里 `PersistentStorage.persistProp` 注册？
- [ ] 注册的默认值是否合理（一般 `false` 表示"未展示过"）？
- [ ] 业务代码读写是否走 `AppStorage.get` / `AppStorage.setOrCreate`（而不是直接 `preferences`）？
- [ ] 真机验证：杀进程重启后，标志位是否仍为 `true`？
- [ ] 任何传给第三方库的 `@Builder` 是否内部完全自包含、零 `this.OtherBuilder(...)` 调用？

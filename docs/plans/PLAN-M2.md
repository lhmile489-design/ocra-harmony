# M2 实施计划：终端会话（HM-F04）

> 状态：v0.1，2026-12-05 建立；M1 已完成；用户确认计划并放行 M2-01（2026-12-05）；M2-01 至 M2-05 已全部验收（2026-12-05），M2 完成。
> 负责人：用户（审批与放行）；主会话 agent（编写提示词、复核交付）；外部执行 agent（按提示词执行）。
> 全项目路线：[PLAN-ROADMAP.md](../PLAN-ROADMAP.md)。本文件只细化 M2，不另抄总路线。
> 被迁移代码 `../../mobile/`、orca 主仓与 `../spikes/` 只读；本目录为 Git 仓库。

## 1. 目标、范围与授权

- 目标：从主机工作区进入终端会话，看到最近回放并持续接收输出；发送回复后 agent 继续；支持会话标签、快捷键行、Live 模式、长按复制、字号调整；浅/深系统主题下终端背景固定。
- 范围：HM-F04（终端查看与输入）；设计稿 B1-11（会话页）、B1-12（标签长按菜单）、B1-13（文字大小弹层）。
- 不包含：
  - Chat UI / 附件 / 斜杠命令 / 模型选择（HM-F06，后续里程碑）
  - Quick Commands 的完整 P1 交互（HM-F12）；批量关闭仅限 M2 的终端标签（B1-12 关闭当前/其他/左/右）
  - 新建工作区、文件、源码管理、通知、推送、设置页（M3/M5 及后续）
  - Relay 终端（M4；M2 仅直连）
- 已确认前置：M1 验收（A-M1-06）；RV-01 R-03 已验收（xterm.js 在 ArkWeb 中 16/256 色、中文双宽、WebGL、软键盘桥接、1 MB 输出 103 ms）。RV-01 遗留：长按选择/复制人工确认、深色主题背景截图，均放入 M2-02。

## 2. 前置资料与现状

| 资料 | 路径与版本 | 本里程碑用途 |
| --- | --- | --- |
| M1 计划与验收 | [PLAN-M1.md](PLAN-M1.md) | 主机连接、工作区路由、门禁与遗留 |
| 协议对照 | [API.md](../API.md) 第 2、3 节 | terminal.* RPC、订阅/取消、错误语义；M2-01 增补 |
| 端侧存储 | [数据库设计.md](../数据库设计.md) | 终端字号/偏好是否持久化；M2-01 明确 |
| 技术设计 | [技术设计.md](../技术设计.md) 第 2.2、7、9 节 | ArkWeb + xterm.js 方案、压缩决策、CAP-TERMINAL |
| 设计稿 | [docs/design/](../design/README.md) B1-11、B1-12、B1-13 | 布局、状态、令牌与文案 |
| Android 参照 | `../../mobile/src/terminal/`、`../../mobile/app/h/[hostId]/session/[worktreeId].tsx` | 输入/订阅/回放/标签/Live 行为事实来源 |
| RV-01 | `../spikes/risk-probe/REPORT.md` R-03 | ArkWeb/xterm 可行性、性能基线、遗留人工项 |

## 3. 任务清单

| 编号 | 目标与范围 | 前置 | 交付物 | 验收要点 | 状态 |
| --- | --- | --- | --- | --- | --- |
| M2-01 | 终端需求与契约细化：`terminal.*` RPC 与订阅、ArkTS ↔ xterm bridge 协议、输入/断线/标签规则、M2 设计问题确认 | M1 验收；RV-01 | PRD HM-F04、API.md 2.9、数据库设计字号键、本文件更新 | 只读文档即可确定进入/回放/订阅/输入/关闭/断线/字号的行为与错误；用户确认 | 已验收（2026-12-05） |
| M2-02 | 终端引擎打包与 ArkWeb 终端组件：xterm.js 资源进 rawfile、固定主题、WebGL/Unicode11、选择复制、中文输入；传输层订阅/流式/ack 扩展 | M2-01 | `rawfile` 终端资源、构建脚本、ArkWeb 终端组件与设备自检页；订阅/流式/ack 传输扩展与测试 | 浅/深系统主题下终端背景固定；中文输入；长按选择/复制可用（亲测）；订阅/ack/流式帧在设备自检通过 | 已验收（2026-12-05） |
| M2-03 | 会话页：回放与实时输出、会话标签条、空态新建、长按菜单/批量关闭/显示模式 | M2-02 | 会话页、标签条、B1-12 菜单/确认 | 从工作区进入看到最近输出；空态新建终端；标签切换/关闭（当前/其他/左/右）/重命名/清空/显示模式生效；与 B1-11、B1-12 各状态稿一致 | 已验收（2026-12-05，真实桌面动作遗留至 M2-04/05 复测） |
| M2-04 | 输入：回复输入区、快捷键行、输入法、断线时输入保留 | M2-03 | composer、快捷键行、输入发送与错误处理 | 回复送达且 agent 继续；断线不丢输入、不重复发送；IME/快捷键行可用 | 已验收（2026-12-05，真实桌面遗留至 M2-05 复测） |
| M2-05 | Live 模式、文字大小弹层、长时间与大输出稳定性 | M2-04 | Live 态、B1-13 弹层、性能证据 | 1 MB 输出与 30 分钟持续输出无明显卡顿/内存持续增长；未压缩路径实测；与 B1-11 live、B1-13 一致 | 已验收（2026-12-05；性能/真实桌面项由用户确认留作后续复测） |

## 4. 依赖与汇合点

- M2 只依赖 M1；M1 的 `HostConnectionManager`、`WorktreeStore`、`HostWorkspacesPage` 提供主机/工作区入口与在线客户端。
- M2-02 已为 `DirectRpcClient` 扩展 `subscribe/unsubscribe`（流式帧按请求 id 分发，普通 request 语义不变）；M2-03 直接使用，不修改已验收的 v2 握手与加密向量。
- 终端渲染固定为 ArkWeb + xterm.js（技术设计已采纳）；不使用 WebView 承载业务页面。
- 终端设置（字体/按键）完整页归 M3；M2 只做 B1-13 的字号弹层与本地生效，M3 接入设置持久化。
- B1-12 的“切换到聊天”依赖 HM-F06，M2 隐藏/禁用；“切换到桌面/手机模式”通过 `terminal.setDisplayMode` 在 M2 实现；批量关闭是 M2 范围（客户端逐项 `session.tabs.close`）。

## 5. 交付边界

- 只做直连终端；Relay 终端（M4）不实现。
- 不新增 ohpm 依赖；xterm.js 资源来自 `../../mobile/src/terminal/` 的已生成 bundle/字体，复制进 rawfile，不运行时联网。
- 不修改 `../../mobile/` 与共享协议；需要桌面端配合的改动先写入 PRD/API 并获准。
- 终端输出、输入、令牌、主机信息不得写入日志或测试数据；性能证据不包含真实用户内容。

## 6. 质量门禁

- 继承 [技术设计.md](../技术设计.md) 第 10 节：G-BUILD、G-LINT（仅 IDE）、G-TEST、G-PROTO。
- M2-01 文档审查；M2-02 设备 ArkWeb 自检（主题/中文/复制/输入）；M2-03 至 M2-05 逐状态截图与 B1-11/12/13 比对。
- 设备 hypium 仍需签名；签名落地前用设备自检页/真实运行取证，并在计划中标注“hypium 待签名”。
- 性能验收以设备实测记录（1 MB 回放、30 分钟持续输出、内存趋势），不以构建成功替代。

## 7. 风险与未决问题

| 风险 / 问题 | 影响 | 应对 |
| --- | --- | --- |
| `DirectRpcClient` 无订阅/流式 API | 无法接收终端实时输出 | M2-01 定义 `terminal.subscribe` 帧与取消；M2-02/03 扩展传输层并补测试 |
| ArkWeb/xterm 与 ArkTS 输入桥 | IME、组合键、粘贴、Live 模式可能丢字/重复 | 复用 RV-01 spike 的 bridge；M2-02 设备自检，M2-04 断线/重连测试 |
| 长按选择/复制与深色主题未人工确认 | 设计验收缺口 | M2-02 专项亲测与截图 |
| 1 MB/30 分钟稳定性 | 卡顿、内存增长 | M2-05 固定输出回放与持续输出基准；必要时评估压缩（技术设计已记录 M2 再评估） |
| 标签批量关闭语义（左/右/其他） | 与 Android 现有动作不一致 | **M2-01 结论：纳入 M2**；仅终端标签，客户端按顺序 `session.tabs.close`，确认后执行，不使用 `terminal.closeAll` |
| Live 模式输入与普通 composer 的边界 | 重复发送/输入顺序错乱 | M2-01 明确输入 owner/ack；M2-04 以输入会话与确认机制实现 |
| M3 终端设置依赖 | 字号/字体设置重复实现 | M2 只做本地字号弹层；M3 统一设置与持久化 |
| 设计稿 B1-12 含聊天切换/显示模式 | M2 范围膨胀 | **M2-01 结论：聊天切换隐藏（HM-F06）；显示模式在 M2 实现**；菜单其余项按终端标签实现 |
| Mock 不支持创建/关闭/重命名/清空/ack/输入租约 | 无法用 Mock 验收主流程 | Mock 只验 list/subscribe/send/unsubscribe；M2-03/04/05 的创建/关闭/改名/清空/ack/Live/视口必须在用户真实桌面验收，禁止用 Mock 假成功代替 |
| staged reply / 压缩 | 大列表或大输出可能超帧/带宽 | **M2 不声明** `rpc.staged-reply.v1` 与 `transport.compressed-frames.v1`；`reply_staged`/`reply_too_large` 显示错误；M2-05 先测 1 MB/30 分钟，必要时另行提案 |
| 字号持久化键 | 与 M3 设置重复 | 键 `orca:terminalTextScale`（字符串 decimal scale）；手机默认 13px/1.0、平板 15px；8–26px 整点；`orca:terminalFontStyle` 留 M3 |

## 8. 批准记录

| 批准标识 | 内容与范围 | 依据和时间 | 限制 | 影响任务 |
| --- | --- | --- | --- | --- |
| A-M2-PLAN | 确认 PLAN-M2；放行 M2-01（终端契约细化） | 用户 2026-12-05 回复“确认 PLAN-M2，放行 M2-01；M2-01 需另外覆盖：批量关闭、terminal.create/空态按钮、Mock 不支持的方法与真实桌面验证安排、staged reply/ackOutput/压缩、字号持久化键；并修正第 10 节状态与 A-M2-PLAN 的批准依据。M2-02 起不放行。” | 只放行 M2-01（文档/契约）；M2-02 起未放行；M2-01 只做文档，不写业务代码 | M2-01 |
| A-M2-02 | M2-01 验收；放行 M2-02（终端引擎与 ArkWeb 组件、传输订阅/ack） | 用户 2026-12-05 回复“按建议来，确认 M2-01，放行 M2-02” | 只放行 M2-02；M2-03 起未放行；不新增 ohpm 依赖 | M2-01、M2-02 |
| A-M2-03 | M2-02 验收；放行 M2-03（会话页/标签/菜单） | 用户 2026-12-05 回复“按建议来，验收 M2-02，放行 M2-03” | 只放行 M2-03；M2-04 起未放行；不新增 ohpm 依赖 | M2-02、M2-03 |
| A-M2-04 | M2-03 验收；放行 M2-04（输入/快捷键/IME） | 用户 2026-12-05 回复“按建议来，验收 M2-03，放行 M2-04” | 只放行 M2-04；M2-05 未放行；不新增 ohpm 依赖 | M2-03、M2-04 |
| A-M2-05 | M2-04 验收；放行 M2-05（Live/字号/性能） | 用户 2026-12-05 回复“按建议来，验收 M2-04，放行 M2-05” | 只放行 M2-05；不新增 ohpm 依赖；M2 完成后停 | M2-04、M2-05 |

## 9. M2-01 精确执行说明（放行后）

- 目标：让 M2-02 至 M2-05 可以按文档直接实施，不再临时决定协议、bridge、输入或标签行为。
- 产出：
  1. [PRD.md](../PRD.md) HM-F04：进入/回放/实时/输入/标签/断线/Live/字号的状态、异常与验收。
  2. [API.md](../API.md)：`terminal.list`、`terminal.subscribe`/`unsubscribe`、`terminal.send`、`terminal.openInputSession`、`terminal.ackOutput`、`terminal.rename`、`terminal.clearBuffer`、`terminal.closeTab`/`closeAll`、`terminal.updateViewport` 等 M2 所需方法的参数/结果/错误/流帧；明确二进制/文本与 ack 语义。
  3. ArkTS ↔ xterm bridge：消息类型、帧格式、输入/输出方向、尺寸/缩放、选择复制、Live 文本域；禁止把令牌/主机敏感信息放进页面。
  4. 数据库设计：字号/终端偏好是否持久化、键与默认值（与 M3 设置衔接）。
  5. 设计问题确认：B1-12 聊天切换、批量关闭左/右语义、Live 模式行为、字号范围/默认列数。
  6. 补充结论：批量关闭纳入 M2（仅终端标签，逐项 `session.tabs.close`）；空态“新建终端”走 `session.tabs.createTerminal`；ackOutput 在 M2 声明并实现；staged reply/压缩 M2 不声明；Mock 支持矩阵与真实桌面验证安排；字号键 `orca:terminalTextScale`。
  7. ArkTS ↔ xterm bridge（M2-01 固定，M2-02 实现）：
     - ArkTS → 页面：`init {cols, rows, initialData, fontScale}`、`write {data, parseToken?}`、`clear`、`fit {cols, rows}`；页面固定深色主题，不接收 host/token/凭据。
     - 页面 → ArkTS：`ready`、`input {data}`（xterm onData）、`parsed {token}`（写入完成，用于 ack 计数）、`selection {text}`（长按复制反馈）；所有消息只含终端内容，不含主机身份。
     - 输入方向：页面 `onData` 经 bridge 到 ArkTS，再由 `terminal.send` 发送；IME 组合只在提交后产生 `input`；Live 模式由原生文本域产生输入，页面不再接收该文本域的按键回显。
     - 尺寸：ArkTS 测量视口后 `fit`；页面回传实际 cols/rows 供 `terminal.updateViewport`；WebGL/Unicode11 加载失败时降级到 DOM 渲染并在自检中标记。
- 每条结论注明 Android 源码依据（文件路径与符号/行号）；无法核实明确标注。
- 验证：未参加讨论的实现者只读 PRD/API/数据库设计/bridge 文档即可确定输入输出、状态、异常与验收；自查写入本文件第 10 节。
- 完成条件：用户确认 M2-01 的文档更新。

## 10. 审查、质量门禁与异常记录

| 任务 | 产物与范围 | 自查 / 独立审查 | 发现与严重性 | 修复与证据 | 轮次 | 用户需确认 | 状态 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| M2-01 | PRD HM-F04、API.md 2.9、数据库设计字号键、PLAN-M2 | 自查（执行 agent，2026-12-05）：逐项对照 Android terminal/session-tabs 源码与 Mock 处理器；PRD/API/DB/计划交叉核对 | 无阻断。**结论**：批量关闭纳入 M2（终端标签、逐项 session.tabs.close、确认/停止确认）；空态“新建终端”用 session.tabs.createTerminal；`terminal.create` 非主路径；ackOutput 在 M2 实现；staged reply 与压缩 M2 不声明（错误处理/性能实测后再提案）；字号键 `orca:terminalTextScale`（默认/范围/整点）；Mock 仅支持基础 list/subscribe/send/unsubscribe，创建/关闭/改名/清空/ack/Live/视口需真实桌面；聊天切换隐藏，显示模式在 M2 实现 | 文档已写入 PRD HM-F04、API 2.9、数据库设计、本计划；无代码改动 | 1 | 审阅 PRD/API/数据库设计/PLAN-M2 并确认 M2-01 | 已验收（2026-12-05） |
| M2-02 | rawfile 终端页、`TerminalEngineView`、`TerminalProbePage`、RPC 订阅扩展、`RpcSubscription.test.ets` | 自查（执行 agent，2026-12-05）：本地 78/78；Mock 终端流设备自检；浅/深系统主题截图；用户验收（2026-12-05） | 无阻断。**实现**：从 Android xterm 文档生成 `rawfile/terminal/index.html`（约 2.4 MB，构建脚本 `tools/build-terminal-rawfile.ts`）；ArkWeb 组件 + `orcaTerminal` 桥 + `window.postMessage` 下行；固定深色背景；中文双宽渲染；RPC tracker 订阅/取消（流式帧）与设备 Mock 订阅（scrollback + data）；选择事件写系统剪贴板。**未验证/偏差**：长按选择/复制未通过自动化模拟（需亲测）；键盘输入按 Android 语义由原生 composer 负责（M2-04），本组件未启用 xterm textarea；ack/streamToken 在 Mock 不提供，需真实桌面；WebGL 仅确认无致命错误，未单独取证；完整 B1-11 会话页留 M2-03 | 证据 `docs/plans/evidence/m2-02/`；点击“订阅 Mock 流”收到 data(2)；浅/深主题背景均 #1a1b26 | 0 | 已验收 | 已验收（2026-12-05） |
| M2-03 | `SessionPage.ets`、`HostWorkspacesPage.ets` 会话入口、`TerminalEngineView` 控制器、`HomeFrame` 路由 | 自查（执行 agent，2026-12-05）：本地 78/78；G-BUILD exit 0；Mock 设备回放 + 实时输出；标签条/菜单截图；用户验收（2026-12-05） | 无阻断。**Mock 可验证**：从工作区进入会话、`session.tabs.list/subscribe` 标签条、`terminal.subscribe` scrollback + data 渲染、深色固定背景、菜单打开（重命名/清空/关闭当前/其他/左/右/显示模式）。**未验证/偏差**：Mock 只有 1 个终端标签且不支持 create/close/rename/clear/displayMode，空态新建、关闭/批量关闭、重命名、清空、显示模式需真实桌面；聊天切换按 M2-01 隐藏；composer/快捷键行 M2-04；ack 未实现（M2-05 或另议）；B1-11/B1-12 视觉逐状态比对未完成 | 设备截图 `docs/plans/evidence/m2-03/`（会话、菜单、回放/实时）；**注意**：模拟器连续热重载/WebView 刷新后可能出现 ArkWeb 内容不合成，冷重启模拟器恢复；不计入产品缺陷 | 0 | 已验收 | 已验收（2026-12-05） |
| M2-04 | `SessionPage.ets` composer/快捷键行、`TerminalEngineView` tap/页面输入桥 | 自查（执行 agent，2026-12-05）：本地 78/78；G-BUILD exit 0；设备键盘弹出/输入/发送草稿清空；用户验收（2026-12-05） | 无阻断。**实现**：底部快捷键行（Esc/Tab/Shift+Tab/Ctrl+C/↑/↓，`terminal.send` 不追加 enter）；composer（`TextInput` + 发送按钮/键盘发送，`terminal.send {text,enter:true}`）；发送中禁用与 spinner；失败/离线保留草稿不自动重试；终端点击聚焦 composer；页面 mouse/tap 输入的 `terminal-input` 转发 `terminal.send`。**未验证/偏差**：Mock 接收 `terminal.send` 但不驱动真实 agent；真实桌面“agent 继续”待验；中文 IME 组合/粘贴待手测；断线重连/投递未知保留草稿仅代码保证；附件/语音按范围未做；Live `openInputSession` 留 M2-05；ack 未实现 | 设备截图 `docs/plans/evidence/m2-04/`（composer、键盘、已输入、已发送）；Mock 发送后草稿清空 | 0 | 已验收 | 已验收（2026-12-05） |
| M2-05 | `SessionPage.ets` Live 态/composer、字号弹层、TerminalEngineController fontScale/columns | 自查（执行 agent，2026-12-05）：本地 78/78；G-BUILD exit 0；设备 Live 聚焦/输入、字号弹层/滑杆/持久化截图；用户验收（2026-12-05） | 无阻断。**实现**：composer 聚焦即 Live 态（绿色描边 + “终端实时输入”提示）；非组合输入按 diff 直接 `terminal.send`，组合态（previewText）不发送，提交发 CR；字号弹层（B1-13 简化）8–26 磅、列数预览、`orca:terminalTextScale` 持久化、`set-font-scale` 实时应用；header 菜单入口。**未验证/偏差（用户已确认留作后续复测）**：1 MB 回放/30 分钟持续输出与内存趋势未实测；中文 IME 组合发送仅代码保证；字号弹层“字体/更多设置”静态（M3）；`outputAck` 不声明（原生 bridge 无 onParsed，D-004）；真实桌面字体/列数与 PTY 视口联动待验；模拟器多次热重载后 ArkWeb 不合成需冷重启（非产品缺陷） | 设备截图 `docs/plans/evidence/m2-05/`；字号 23→26 列、13→46 列预览；持久化重启保留 | 0 | 已验收 | 已验收（2026-12-05） |

## 11. 恢复入口与账本

### 下次会话先读

- 当前里程碑：M2 已完成（M2-01 至 M2-05 全部验收，2026-12-05）。
- 当前任务：无；M2 已完成，M3 规划未建立/未放行。
- 文件基线：Git `main`，基线 `cecdf92`；M0/M1 改动尚未提交。
- 待用户处理：**M3 规划/首项放行**；M2 性能与真实桌面复测；签名落地。

| 时间 | 任务与状态变化 | 文件 / 交接产物 | 验证与证据 | 亲测状态与用户反馈 | 候选下一任务 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-05 | 建立 PLAN-M2；M2 计划待确认 | 本文件、`PLAN-ROADMAP.md`、`CLAUDE.md` | 依据 M1 验收、技术设计 CAP-TERMINAL、RV-01 R-03、B1-11/12/13、Android terminal 源码 | 用户确认计划 | M2-01（未放行） |
| 2026-12-05 | M2-01 放行（终端契约细化） | 本文件第 3、8、9、10、11 节 | 用户回复“确认计划，放行 M2-01”（A-M2-PLAN） | — | M2-01 进行中；M2-02 未放行 |
| 2026-12-05 | M2-01 交付：终端 RPC/订阅、标签/创建/批量关闭、输入/ack、staged/压缩、字号键 | `docs/PRD.md` HM-F04、`docs/API.md` 2.9、`docs/数据库设计.md`、本文件 | 逐项 Android 源码/Mock 核对；文档链接/编码/表格自查 | 待用户确认 | M2-01 待用户回复；M2-02 未放行 |
| 2026-12-05 | M2-01 验收；M2-02 放行 | 本文件第 3、8、10、11 节；`CLAUDE.md` 当前阶段 | 用户回复“按建议来，确认 M2-01，放行 M2-02”（A-M2-02） | — | M2-02 进行中；M2-03 未放行 |
| 2026-12-05 | M2-02 交付：rawfile 终端引擎、ArkWeb 组件/桥、订阅/流式传输扩展、设备自检 | `entry/src/main/resources/rawfile/terminal/index.html`、`tools/build-terminal-rawfile.ts`、`features/terminal/TerminalEngineView.ets`、`pages/TerminalProbePage.ets`、`core/transport/*`、`entry/src/test/RpcSubscription.test.ets`、本文件 | 本地 78/78；G-BUILD exit 0；设备 Mock 订阅 data(2)；浅/深主题截图；无 JS 崩溃；证据 `docs/plans/evidence/m2-02/` | 待用户亲测 | M2-02 待用户回复；M2-03 未放行 |
| 2026-12-05 | M2-02 验收；M2-03 放行 | 本文件第 3、10、11 节；`CLAUDE.md` 当前阶段 | 用户回复“按建议来，验收 M2-02，放行 M2-03”（A-M2-03） | — | M2-03 进行中；M2-04 未放行 |
| 2026-12-05 | M2-03 交付：会话页/标签条/回放/实时输出/菜单 | `features/terminal/SessionPage.ets`、`TerminalEngineView.ets`、`HostWorkspacesPage.ets`、`HomeFrame.ets`、证据 `docs/plans/evidence/m2-03/` | 本地 78/78；G-BUILD exit 0；设备 Mock 回放 + 实时输出；菜单截图；真实桌面 create/close/rename/clear/displayMode 未验 | 待用户亲测 | M2-03 待用户回复；M2-04 未放行 |
| 2026-12-05 | M2-03 验收；M2-04 放行 | 本文件第 3、10、11 节；`CLAUDE.md` 当前阶段 | 用户回复“按建议来，验收 M2-03，放行 M2-04”（A-M2-04） | — | M2-04 进行中；M2-05 未放行 |
| 2026-12-05 | M2-04 交付：快捷键行、composer、发送/键盘/断线保留 | `features/terminal/SessionPage.ets`、`TerminalEngineView.ets`、证据 `docs/plans/evidence/m2-04/` | 本地 78/78；G-BUILD exit 0；设备键盘/输入/发送草稿清空；真实 agent/IME/断线未验 | 待用户亲测 | M2-04 待用户回复；M2-05 未放行 |
| 2026-12-05 | M2-04 验收；M2-05 放行 | 本文件第 3、10、11 节；`CLAUDE.md` 当前阶段 | 用户回复“按建议来，验收 M2-04，放行 M2-05”（A-M2-05） | — | M2-05 进行中 |
| 2026-12-05 | M2-05 交付：Live 态、字号弹层/持久化、legacy 性能口径 | `features/terminal/SessionPage.ets`、`TerminalEngineView.ets`、`docs/API.md`、`docs/decisions.md`、证据 `docs/plans/evidence/m2-05/` | 本地 78/78；G-BUILD exit 0；设备 Live/字号/持久化截图；1MB/30min 未跑 | 待用户亲测 | M2-05 待用户回复；M2 待完成验收 |
| 2026-12-05 | M2-05 验收；M2 完成 | 本文件第 3、10、11 节；`CLAUDE.md`、`PLAN-ROADMAP.md` | 用户回复“按建议来，验收 M2-05” | — | M2-01 至 M2-05 全部验收；M3 未放行 |

## 12. 阶段交接

```text
当前阶段与本轮目标：
本轮任务编号：
本轮结果：已完成 / 部分完成 / 阻塞
已完成内容及变更文件：
验证方式与实际结果：
未完成或未验证项：
问题、风险与需要用户决策的事项：
是否要亲测（入口、步骤及预期，或可查阅的证据）：
候选下一任务及放行状态：
```

完成条件：M2-01 至 M2-05 全部验收；门禁有实际证据；终端 bridge/RPC 契约已按实际结果回写。

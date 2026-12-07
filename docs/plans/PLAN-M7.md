# M7 实施计划：全量功能对等（P1 + P2）

> 状态：**v0.3，2026-12-07 按 M7-01 核查结论（§10.3）完成全部计划修正；基线提交 `c7e1ab0`（CI Run `#47745849909` 通过）；依据 [decisions.md](../decisions.md) `D-009`，M6-03（AGC 发布分发与首期签收）已暂停并保留既有产物；`M7-01` 已验收（`A-M7-01-ACCEPT`）；`M7-02` 已验收（2026-12-07）；`M7-03A` 已放行并执行中；`M7-03B` 及后续未放行。**
> 负责人：用户（审阅计划、拍板未决项与逐项放行）；规划 agent（编写计划、维护契约与范围文档）；外部执行 agent（仅按已放行编号逐项执行，不自行编写计划、不自定契约或扩范围）。
> 全项目路线：[PLAN-ROADMAP.md](../PLAN-ROADMAP.md)。需求正文：[PRD.md](../PRD.md)。重要决策：[decisions.md](../decisions.md)。
> 被迁移代码 `../../mobile/`、orca 主仓 `../../src/` 与 `../spikes/` 只读；本目录为 Git 仓库。

## 0. 路线调整、任务定位与执行边界

1. **路线调整依据（D-009）**：M0–M5 已全部验收，M6-01/M6-02 已完成常规交付，M6-03 已备好 `.github/workflows/release.yml`、最终 AGC Release 签名包（HAP/APP + SHA-256）、`发布清单.md` 与 `回退方案.md`（提交 `c7e1ab0`）。用户决定暂停 M6-03 的 AGC 上传、真实桌面/B1-14 真机复测与发布签收，改为先在 **M7** 完成 Android 版 P1（5 组）与 P2（4 组）全量功能对等，待 M7 完成后再恢复发布收口。
2. **严格按 P1 → P2 顺序编号**：先完成只读契约核对（`M7-01`）与共享传输/存储/Mock 底座（`M7-02`），再依次交付 **P1 5 组**（`HM-F06` Chat UI → `HM-F08` 源码管理 → `HM-F09` 文件 → `HM-F10` 新建工作区 → `HM-F12` Quick Commands），最后依次交付 **P2 4 组**（`HM-F07` 语音 → `HM-F11` 账号与用量 → `HM-F13` 浏览器视图 → `HM-F14` 任务 / 自动化 / Agent 历史 / MCP / Bots）。高体量领域按可独立验证切片拆为 `A/B` 或 `A–F` 子项，确保**每次只执行一个小任务、每项有可独立验证结果**。
3. **外部执行 agent 与规划/契约的边界**：
   - 本计划与 [PRD.md](../PRD.md)（v0.4）已由规划 agent 基于 `../../mobile/` 与 `../../src/main/runtime/rpc/server/` 只读源码核实产出全部范围、RPC allowlist、权限、存储键与验收口径；执行 agent **不得自行编写计划、自定契约或调整范围**。
   - **`M7-01`（契约与缺口只读核对，已定采用方案 A）**明确限定为“**只核对只读证据与本地 SDK/Mock 缺口、不改业务范围、不写计划**”的可执行核查任务（核验 DTO 字段细节、API 26 本地工具链 API 可编译性与 Mock 夹具清单，若发现契约歧义则停下回报规划 agent/用户）。

## 1. 目标、范围与非目标

- **目标**：在既有 M0–M6 稳定底座之上，按 Android 版行为与鸿蒙 HDS/`DESIGN.md` 视觉令牌体系，依次补齐 P1 5 组与 P2 4 组业务能力，消除首页底栏（Bots / 用量 / 自动化）、设置页（语音 / 聊天 / 浏览器）与会话页（Chat / 浏览器 / 文件 / Quick Commands）的全部占位入口，且每项交付持续守住 `G-BUILD`、`G-TEST`、`G-HYGIENE`、`G-LINT` 与 `G-CI` 质量门禁。
- **本期范围（P1 → P2）**：
  - **共享前置**：`M7-01` 只读契约/SDK 核对；`M7-02` 共享传输（`rpc.staged-reply.v1`、二进制帧分发、`clientCapabilities` 协商）、加密/持久草稿与查询缓存、媒体/文件选择器与图像处理适配、扩展本地 Mock 夹具。
  - **P1 5 组**：
    1. `HM-F06` Chat UI（`M7-03A` 核心会话与设置、`M7-03B` 富渲染/附件/斜杠命令/视图切换）
    2. `HM-F08` 源码管理（`M7-04A` Git 变更/暂存/提交/历史/冲突、`M7-04B` Diff Review 与 PR）
    3. `HM-F09` 文件浏览与预览（`M7-05A` 目录树/搜索/增删改/分片上传/分享、`M7-05B` 多格式预览与受保护编辑）
    4. `HM-F10` 新建工作区（`M7-06` 多主机/7 源模式/分支与脚本信任/幂等创建/项目接入）
    5. `HM-F12` Quick Commands（`M7-07` 会话抽屉、桌面同步管理与命令启动；注：会话标签批量关闭已于 M2 按 D-004 交付）
  - **P2 4 组**：
    6. `HM-F07` 语音输入（`M7-08` 麦克风采集、桌面流式转写、可选端侧中文识别与语音设置）
    7. `HM-F11` Agent 账号切换与用量（`M7-09` 首页用量 Tab、主机账号页、多提供商切换/登录、Codex 重置额度与会话 `/usage`）
    8. `HM-F13` 浏览器视图（`M7-10` 二进制帧流双缓冲渲染、触控/滚轮/缩放/IME 输入、对话框/TLS 放行与浏览器设置）
    9. `HM-F14` 扩展工作台（`M7-11A` 任务、`M7-11B` 自动化、`M7-11C` Agent 历史、`M7-11D` MCP 服务器、`M7-11E` Bots 核心与群聊、`M7-11F` Bots 设置/连接器/Webhooks/分享）
- **明确不包含**：
  - M6-03 发布动作：AGC 上传、公开上架 AppGallery、首期发布签收、覆盖升级验证（均暂缓，保留既有签名与 `release.yml` 产物）。
  - 真实物理真机冒烟、真实 Orca 桌面联调与线上第三方账号 OAuth 实测（按 D-009 在 M7 期间暂缓，不以模拟器/Mock 冒充真实桌面/真机通过，统一登记待恢复发布前复测）。
  - 桌面下发移动 Web 页面包（R-04、`CAP-WEBSHELL`，按 D-001 不接入）。
  - 后台远程云推送（M5-03，按 R-05/D-007 维持不执行）。
  - Android 专有能力（Google Play 来源检测、GitHub APK 自更新、Google ML Kit GenAI / AICore 依赖）。

## 2. 前置资料与已核实现状（基线 `c7e1ab0`）

| 资料 | 路径 | 本里程碑用途 |
| --- | --- | --- |
| 产品需求文档 | [PRD.md](../PRD.md)（v0.4） | HM-F06 至 HM-F14 业务规则、边界与验收权威来源 |
| 重要决策记录 | [decisions.md](../decisions.md)（D-001 至 D-009） | 混合路线（D-001）、V2/单 HAP（D-003）、M7 范围与 UI/验证策略（D-009） |
| 设计规范与设计索引 | [DESIGN.md](../../DESIGN.md)、[design/README.md](../design/README.md) | 令牌、HDS 组件映射与偏差记录规范（批次 2/3 未出 PNG 设计稿） |
| 既有协议与存储设计 | [API.md](../API.md)、[数据库设计.md](../数据库设计.md) | E2EE/RPC 信封、端侧存储与安全边界（M7-01 核对增量条目） |
| 技术设计与门禁 | [技术设计.md](../技术设计.md) §10、[CLAUDE.md](../../CLAUDE.md) §8 | `G-BUILD`/`G-TEST`/`G-HYGIENE`/`G-LINT`/`G-CI` 红线 |
| 只读参照源码 | `../../mobile/`、`../../src/main/runtime/rpc/server/runtime-rpc-mobile-*.ts`、`../../src/shared/` | Android 页面行为、allowlist 路由、能力标志与尺寸限制事实源 |

已核实的工程、协议与 SDK 现状（2026-12-07，提交 `c7e1ab0`）：

| 维度 | 已核实事实 | 依据 | 对 M7 的直接影响 |
| --- | --- | --- | --- |
| **工程与测试基线** | 单 `entry` HAP、ArkUI V2、`170/170` 本地单测、`15/15` 设备单测、DevEco 26.2 `G-LINT` 0 defects、`352` 键中英对齐、CI Run `#47745849909` 全绿 | `c7e1ab0`、[PLAN-M6.md](PLAN-M6.md) §11 | M7 每项交付在此基线上增量叠加，不退化既有门禁 |
| **RPC 路由与帧上限** | `MOBILE_RPC_METHOD_ALLOWLIST` 由 `MOBILE_RPC_METHOD_ROUTES` 派生，核实共 **592** 个路由方法，分三域：`execution-host`（跟随执行主机）、`paired-desktop`（始终由配对桌面应答）、`default-scope-host`（跟随桌面默认 `runtime:` 主机，账号连接类 fail-closed）。`rpc.readStagedReply` 由桌面在 allowlist 检查前专门应答，无需改主仓。单帧响应上限 `4 MiB`，入站密文帧上限 `1 MiB`（单次文件写入上限 `720 KiB`），二进制帧上限 `8 MiB` | `src/main/runtime/rpc/server/runtime-rpc-mobile-method-routing.ts`、`runtime-rpc-websocket-dispatch.ts:174`、`src/shared/remote-runtime/remote-runtime-memory-limits.ts`、`runtime-rpc-staged-replies.ts` | 大列表/大 Diff/大文件/500 条历史会超出 `4 MiB`，需在 `M7-02` 补齐 `rpc.staged-reply.v1`（`rpc.readStagedReply`，端侧上限 `32 MiB`） |
| **当前传输层缺口** | `DirectRpcClient.binary()` 为空桩（`// M0 不消费二进制业务帧`）；尚未上报 `clientCapabilities`（v2 令牌 `e2ee_auth` 须保持严格四键以兼容所有 Direct/Relay 宿主，主通道应走鉴权后 `runtime.clientCapabilities.update`）；`RelayRpcClient`/`LogicalRpcClient` 未实现 `rpc.staged-reply.v1` 自动续读与二进制回调路由 | `entry/src/main/ets/core/transport/direct-rpc-client.ets:103-105`、`rpc-client-contract.ets`、`src/shared/remote-runtime/e2ee/paired-e2ee-client-handshake.ts:195-200`、`mobile/src/transport/connection/mobile-runtime-client-capabilities.ts:74-108` | `M7-02` 优先经 `runtime.clientCapabilities.update` 上报能力，并打通 `rpc.readStagedReply` 与二进制业务帧分发，否则 Chat/Diff/Files/QuickCommands/Browser 会受阻 |
| **Mock 覆盖与缺口** | `../../mobile/scripts/mock-server-rpc-handlers.ts`（只读主仓，严禁修改）含 **17 个主 switch 方法**（`status.get`/`worktree.ps`/`repo.list`/`settings.get`/`settings.*QuickCommands`/`ui.get`/`ui.set`/`repo.hooks`/`preflight.detect*`/`ssh.getState`/`ssh.connect`/`worktree.create`/`worktree.activate`/`files.open`/`files.openDiff`）+ **7 个领域模块**（已覆盖 `git.status/upstreamStatus/stage/bulkStage/unstage/bulkUnstage/discard/commit/fetch/pull/diff/push`、`accounts.list/select*/consumeCodexResetCredit/subscribe/unsubscribe`、`files.list/readDir/read/readPreview`、`nativeChat.*`、`clipboard.*`、`session.tabs.*`、`terminal.*` 及 `agentSession.subscribeStatus`、`aiVault.listSessions`）。**实际缺口**：`rpc.readStagedReply`、`runtime.clientCapabilities.update`、`agentSession.*`（除 `subscribeStatus`）、`agentSessionAttachment.*`、`github.*`、`gitlab.*`、`hostedReview.*`、`speech.*`、`browser.*`、`automation.*`、`aiVault.*`（除 `listSessions`）、`mcpServers.*`、`bots.*`、`orcaAccount.*`、`webhooks.*`、`google.*`、`linear.*`/`jira.*`、`files` 变更/搜索/上传/stat、`accounts` 登录/重命名/antigravity/`stats.summary`、`settings.mutateNativeChatSessionOptions`。另 `MockServerFixture.ets` 仅 10 行固定常量，非 handler 注册表 | `../../mobile/scripts/mock-server-*.ts`、`entry/src/main/ets/core/transport/testing/MockServerFixture.ets:1-10`、§10.3-C | M7 暂缓真实桌面（D-009）且严禁改动 `../../mobile/`（CLAUDE §5）；`M7-02` 保留 `MockServerFixture.ets` 常量与主仓 Mock 只读复用，同时在本仓库内新建可编程 Fake RPC 路由测试框架（`FakeRpcRouter.ets`），后续如需 WebSocket 级补齐缺口在 `tools/` 独立扩展 |
| **既有 UI 占位入口** | `HomeFrame.ets` 已含底部 5 Tab（`bots`/`usage`/`automations` 为占位，Feed 隐藏 Bots/Tasks 区）及悬浮 FAB `+`（`HomeFrame.ets:774-792`，`m3_004`）；`HostWorkspacesPage.ets` 底部栏已有右侧 `+` 新建工作区占位按钮（`HostWorkspacesPage.ets:349-360`，`hosts_new_workspace_later`）；`SettingsPage.ets` 已含 `语音`/`聊天`/`浏览器` 占位行；`SessionPage.ets` 当前仅展示 `type==='terminal'` 标签 | `entry/src/main/ets/features/home/HomeFrame.ets`、`hosts/HostWorkspacesPage.ets`、`settings/SettingsPage.ets`、`terminal/SessionPage.ets` | 各任务直接接入既有入口并替换占位，保持导航栈与底栏肌肉记忆一致 |
| **设计稿与视觉依据** | `docs/design/` 仅有批次 1（`B1-01` 至 `B1-22`）PNG；批次 2、3 按要求未启动（已修正旧 `PLAN-ROADMAP.md` §4 的冲突描述） | [design/README.md](../design/README.md) 第 3 行、[decisions.md](../decisions.md) `D-009` | M7 所有新增页面以 Android 源码页面结构 + `DESIGN.md` 令牌与 HDS 组件映射为依据，并逐页记录偏差 |
| **权限与 API 26 SDK** | `module.json5` 当前仅 3 静态权限（`INTERNET`/`GET_NETWORK_INFO`/`CAMERA`）+ 运行时通知。API 26 SDK 已核实存在：`@kit.MediaLibraryKit`（`PhotoViewPicker`，无需相册权限）、`@kit.CoreFileKit`（`DocumentViewPicker`/`fileIo`，无需广域存储权限）、`@kit.AudioKit`（`AudioCapturer`）、`@kit.CoreSpeechKit`（`@hms.ai.speechRecognizer`，**SDK 声明仅支持 `zh-CN` 离线模型，上限 60 s**）、`@kit.ArkWeb`、`@kit.ShareKit` | `entry/src/main/module.json5`、DevEco API 26 SDK `kits/*.d.ts`、`@hms.ai.speechRecognizer.d.ts` | M7 仅 `M7-08`（语音）需新增 `ohos.permission.MICROPHONE`（含 reason）；图片/文件选择走系统 Picker 遵守最小权限；语音不能照搬 Android ML Kit |

## 3. 任务总览清单（按 P1 → P2 严格编号）

| 编号 | 阶段 / 需求 | 目标与核心范围 | 前置 | 验收与可独立验证要点 | 状态 |
| --- | --- | --- | --- | --- | --- |
| M7-01 | 前置审计（只读） | 只读核对 P1/P2 RPC 详细结构、SDK API 26 编译可用性与 Mock 缺口清单（已按方案 A 定稿：不改范围、不写计划） | M6-03 暂停基线 `c7e1ab0`；用户明确放行 | 产出只读核对报告回写 §10；`API.md`/`数据库设计.md` 增量建议表清晰，无业务代码修改 | 已验收（2026-12-07） |
| M7-02 | 共享底座（P1/P2） | `runtime.clientCapabilities.update` 能力通告（主路径）、`rpc.staged-reply.v1` 自动续读、二进制帧分发通道、草稿/查询缓存封装、图片缩放/系统 Picker/剪贴板工具、本仓库可编程 Fake RPC 路由测试框架（`FakeRpcRouter.ets`，不改 `../../mobile/`） | M7-01 验收 | 单测覆盖 staged reply（多片拼接/上限/超时）、二进制帧分发、能力通告与迁移重报、草稿持久化与移除主机清理、FakeRpcRouter 领域路由；既有 170+ 单测零回归；`G-BUILD`/`G-TEST`/`G-LINT`/`G-HYGIENE`/`G-CI` 全过 | 已验收（2026-12-07；G-CI 随提交验证） |
| M7-03A | P1 · `HM-F06` | Chat UI 核心：结构化会话流（`agentSession.*`）、消息发送与排队/编辑/取消、权限与问答审批、模型/会话选项、聊天设置页（`native-chat-settings`） | M7-02 | 会话页支持 Chat 消息流、发送/队列/停止/审批/选项切换；`Settings → 聊天` 生效持久；单测 + Mock 全流通过 | 进行中 |
| M7-03B | P1 · `HM-F06` | Chat UI 富内容与扩展：Markdown/代码高亮/Mermaid/KaTeX/`::orca-visual` ArkWeb 沙箱、图片缩放与分片文件附件上传、`@` 引用、斜杠命令与 Skills、聊天/终端视图切换 | M7-03A | 富文本/公式/图表/沙箱隔离渲染正确；附件分片上传与 18 MiB / 2000 px 限制生效；`/fork`/`/usage`/`/clear`/`/compact` 与桌面专属拒绝提示正确 | 未放行 |
| M7-04A | P1 · `HM-F08` | 源码管理（Git 核心）：变更文件列表、暂存/取消暂存/丢弃、提交与提交草稿、AI 提交说明生成/取消、推送/拉取/变基、冲突解决与提交历史 | M7-02 | `git.*` 读/写/冲突/历史流程通过 Mock 与单测；非幂等写操作断线不自动重放；无主机/旧宿主能力降级正确 | 未放行 |
| M7-04B | P1 · `HM-F08` | 源码管理（Diff Review 与 PR）：逐行 Diff 审查（含大 Diff 与图片 Diff）与批注草稿、PR 视图/创建/关联/取消关联、Checks 详情与重跑、评论/线程解决/合并 | M7-04A | `diff_too_large` 切友好态；PR 托管创建/合并/评论/Checks 经 Mock 与单测验证；外部链接跳转正常 | 未放行 |
| M7-05A | P1 · `HM-F09` | 文件浏览、搜索与变更管理：分页目录树（含旧宿主 `files.list` 降级）、文件名/内容搜索、新建/重命名/复制/删除（ownership 守卫）、分片上传（clash 处理）与下载分享 | M7-02 | `files.readDir`/搜索/变更/分片上传（384 KiB 片、18 MiB 上限）/下载校验 `stat` 通过单测与 Mock；目录删除长超时与确认弹窗完整 | 未放行 |
| M7-05B | P1 · `HM-F09` | 文件多格式预览与受保护编辑：代码语法高亮、Markdown 渲染与笔记标签、图片缩放/SVG、ArkWeb 无脚本 HTML、音视频/PDF、受保护编辑（`writeIfUnchanged` + 草稿恢复）与 Artifact/Chat 附件预览 | M7-05A、M7-03B（复用 Markdown） | 含 `U+FFFD` 或截断文件只读拦截；720 KiB 写入上限与 `expectedSignature` 冲突提示通过单测；HTML 沙箱无脚本与链接拦截生效 | 未放行 |
| M7-06 | P1 · `HM-F10` | 新建工作区：多主机与执行目标选择、7 来源模式（Smart/GitHub/Linear/Jira/GitLab/Branch/Name）与粘贴 URL 解析、分支复用/Setup 脚本信任、SSH 门禁、幂等创建与项目接入 | M7-02 | 7 种模式切换与 `mobile.tasks.v1` 降级、粘贴解析、无幂等能力不重放、10 分钟超时、`repo.add/clone/create` 单测与 Mock 全过 | 未放行 |
| M7-07 | P1 · `HM-F12` | Quick Commands：会话内抽屉（Project/Global 分区与排序搜索）、增删改桌面同步、终端插入/执行与 Agent 启动、`terminal.quick-commands.*` 能力门控与上限保护 | M7-02（注：标签批量关闭已于 M2 完成） | 无 `terminal.quick-commands.v1` 时隐藏入口；长提示词（6000 字符 vs 256 KiB）与大列表（>40）按能力协商；解析失败 fail-closed 不清空桌面配置 | 未放行 |
| M7-08 | P2 · `HM-F07` | 语音输入与语音设置：新增 `MICROPHONE` 权限、16 kHz PCM 采集/音量/中断/防息屏、桌面 RPC 流式转写与重试队列、可选 `CoreSpeechKit` 中文离线引擎与自动降级、`voice-settings` 与听写入口 | M7-02、M7-03A | `module.json5` 权限与隐私文档同步；PCM 分片（≤160 KB/5 s、`seq` 单调、≤4 并发、960 KB 缓冲）与回放重试单测通过；无权限/引擎失败可降级不崩溃 | 未放行 |
| M7-09 | P2 · `HM-F11` | Agent 账号切换与用量：替换首页“用量”Tab 占位、主机账号页（`accounts.*` 订阅与多提供商切换/重命名）、宿主 OAuth/设备码登录、Codex 重置额度 fail-closed 守卫、Antigravity 与会话 `/usage` | M7-02、M7-03A | 离线缓存严格剔除陈旧用量百分比；`orca:usagePercentageDisplay` 联动；Codex 重置额度锁定 `expectedScope` 防误扣；单测 + Mock 全过 | 未放行 |
| M7-10 | P2 · `HM-F13` | 浏览器视图与浏览器设置：16 字节二进制帧解码与双缓冲 `PixelMap` 渲染、`browser.screencast` 与累计 ack、Web/Mobile 视口、手势/滚轮/缩放/IME 输入、弹窗/TLS 放行与 `browser-settings` | M7-02 | 二进制帧头/元数据解析、累计 ack、触控坐标映射、IME 组合态暂存、拦截 `orca:` 外链与 `browser_file_chooser_opened` 单测与 Mock 通过 | 未放行 |
| M7-11A | P2 · `HM-F14a` | 任务（Tasks）：首页任务入口 + 主机任务页（GitHub/GitLab/Linear/Jira 4 提供商 + GitHub Projects v2 表格、`default-scope-host` 路由、筛选/详情/评论/附件、一键创建工作区） | M7-02、M7-06 | 4 提供商列表/详情/评论与 `default-scope-host` fail-closed 登录路由经单测与 Mock 验证；离线查询缓存与评论草稿可恢复 | 未放行 |
| M7-11B | P2 · `HM-F14b` | 自动化（Automations）：替换首页“自动化”Tab 占位 + 主机自动化页（列表、开关、立即运行、运行历史与详情、RRULE 编辑器与 Setup 信任确认） | M7-02 | `automation.*` 7 个 RPC、RRULE 展示与校验、`expectedOwner` 前置与草稿持久通过单测与 Mock；首页 Tab 可切换主机并新建 | 未放行 |
| M7-11C | P2 · `HM-F14c` | Agent 历史（Agent History）：工作区历史会话面板（`aiVault.*` 500 条虚拟列表与搜索、按桌面 OS 恢复 Chat/CLI、跨 Agent Handoff 提示词、重启中断恢复横幅） | M7-02、M7-03A | 500 条列表 `LazyForEach` 虚拟渲染无卡顿；Windows/POSIX Shell 引用转义与 Handoff 复制经单测验证；能力门控降级正确 | 未放行 |
| M7-11D | P2 · `HM-F14d` | MCP 服务器（MCP Servers）：主机 MCP 管理页 + 会话内 `/mcp` 抽屉（列表/详情/增删改/粘贴导入/发现迁移/工作区绑定/OAuth 粘贴回填登录/过期会话重启） | M7-02、M7-03A | `mcpServers.*` 22 RPC + `agentSession.mcp` 经单测与 Mock 验证；60 s OAuth `signIn.wait` 取消安全；主机无本地密钥残留 | 未放行 |
| M7-11E | P2 · `HM-F14e` | Bots 核心：替换首页 Bots Tab 与动态 Bots 区、离线缓存与撤销清理、Bot Home 会话与面板（Items/Chats/Files）、Worker/Access/PairedServer 审批、多 Bot 群聊室与 `orca://bot/` 深链 | M7-02、M7-03B、M7-08 | Bots 列表/离线降灰/撤销清理、群聊室线程与 `@` 提及、三类审批流与深链路由经单测与 Mock 通过 | 未放行 |
| M7-11F | P2 · `HM-F14e` | Bots 扩展：Bot 设置（身份与 512×512 PNG 头像裁剪上传、模型/权限/Soul & Memory/Look-around/Tidy-up/工具）、5 类连接器（Slack/GitHub/Linear/Google/Composio）、Webhooks 与 `orcaAccount.*` 分享发布 | M7-11E、M7-10（连接器复用浏览器）、M7-11D（工具登录复用） | 512×512 PNG 裁剪压缩单测通过；5 类连接器登录回退路径（宿主浏览器/手机浏览器+深链/粘贴回填）、Webhooks 轮换/隐藏与分享流程经 Mock 验证 | 未放行 |

## 4. 逐项详细规范（7 要素完整覆盖）

### 4.0 前置审计与共享基础设施（`M7-01` – `M7-02`）

#### M7-01：P1/P2 契约、SDK 与 Mock 缺口只读核对

- **Android 行为依据**：对照 `../../mobile/src/` 中 P1/P2 9 组模块及 `../../src/shared/rpc-contract/`、`../../src/shared/remote-runtime/`。
- **桌面 RPC / 移动端 allowlist**：核验 `../../src/main/runtime/rpc/server/runtime-rpc-mobile-method-routing.ts` 及其拆分的 7 个 `runtime-rpc-mobile-*-methods.ts` 文件与本计划第 4 节方法列表、路由域及能力字符串的一致性；不新增、不修改任何主仓文件。
- **权限**：只读核对 `entry/src/main/module.json5` 与 API 26 SDK 声明（`@kit.AudioKit`、`@kit.CoreSpeechKit`、`@kit.MediaLibraryKit`、`@kit.CoreFileKit`、`@kit.ShareKit`、`@kit.ArkWeb`），确认仅 `M7-08` 需新增 `ohos.permission.MICROPHONE`。
- **UI 页面**：不新增业务 UI；核对 `HomeFrame.ets`、`SettingsPage.ets`、`SessionPage.ets`、`HostWorkspacesPage.ets` 现有占位入口与路由注册点。
- **数据 / 存储**：核对 [数据库设计.md](../数据库设计.md) 与本计划新增 `orca:*` 偏好键、草稿键、缓存键及移除主机清理清单，确认不引入 RDB 且零敏感字段进 Preferences/日志。
- **验收条件**：输出一份只读核对报告写入本文件 §10（含“已一致项 / 发现差异项 / 本地 SDK 缺口 / Mock 夹具清单”）；**不修改业务代码、不改工程配置、不自定业务范围**；若存在契约冲突，标明阻塞项交规划 agent 与用户拍板。
- **依赖与可独立验证结果**：前置为基线 `c7e1ab0` 与用户放行；独立验证为 `git status` 确认无业务代码变动、`node tools/check-ci-hygiene.mjs` exit 0。

#### M7-02：M7 共享传输、存储与测试底座

- **Android 行为依据**：`mobile/src/transport/rpc/rpc-staged-reply-read.ts`、`mobile/src/transport/connection/mobile-runtime-client-capabilities.ts`、`rpc-client-terminal-binary-frame.ts`、`mobile/src/device-store/`、`mobile/src/files/attachments/mobile-agent-image-fit.ts`、`mobile/src/platform/media/native-media-device.ts`、`mobile/scripts/mock-server-rpc-handlers.ts`（只读参照）。
- **桌面 RPC / 移动端 allowlist**：
  - **能力通告优先路径（已定）**：统一优先使用鉴权后的 **`runtime.clientCapabilities.update`**（`paired-desktop` RPC，params `{ clientCapabilities: string[] }`），在每次连接鉴权成功及 `LogicalRpcClient` 路径迁移/重连成功后自动上报（首期集合包含 `rpc.staged-reply.v1`、`terminal.quick-commands.long-prompts.v1`、`terminal.quick-commands.large-lists.v1`，预留按模块追加扩展）；若旧宿主返回 `method_not_found` 则静默降级不阻断连接。**不在 v2 令牌 `e2ee_auth` 帧添加额外键**，保持 v2 `e2ee_auth` 严格四键以兼容所有 Direct/Relay v2 宿主（依据 `paired-e2ee-client-handshake.ts:195-200`）。
  - **Staged Reply 自动续读**：当 RPC 返回 `error.code === 'reply_staged'` 且携带 `error.data = { replyId: string, length: number }` 时，自动通过 **`rpc.readStagedReply`**（参数 `{ replyId, offset }`，返回 `{ text }`，桌面在 allowlist 检查前专门应答）按 `1 MiB` UTF-16 字符分片循环拉取并拼接 JSON 解析；全部分片共享单次请求的超时预算；端侧硬上限 **`32 MiB` 字符**，超限或分片校验失败 fail-closed 拒收。
  - **二进制帧分发与路由辅助**：在 `DirectRpcClient`、`RelayRpcClient`、`LogicalRpcClient` 与 `RpcClientContract` 暴露入站加密二进制帧回调（`onBinaryFrame`），严格复用既有 v2/legacy 解密与代际守卫；预留 `default-scope-host` 与 `executionHost` 路由参数透传辅助函数。
- **权限**：不新增 `module.json5` 权限；系统图片选择走 `@kit.MediaLibraryKit` `photoAccessHelper.PhotoViewPicker`、文件选择走 `@kit.CoreFileKit` `picker.DocumentViewPicker`，读取流走 `fileIo` 分块读，图片缩放/裁剪走 `@kit.ImageKit` `createImageSource`/`createImagePacker`，均无需相册/存储静态权限。
- **UI 页面**：无新增业务页；沉淀可复用通用基础组件（列表状态骨架/错误重试条、底部半模态 `bindSheet` 统一头栏、HDS 卡片容器封装），严格引用 `DESIGN.md` 第 3 节令牌。
- **数据 / 存储**：
  - 沿用 `PreferencesKeyValueStore` 串行封装，新增 `DraftStore`（键前缀 `orca:draft.v1.<scope>:<hostId>:...`，按主机维护索引键供 `HostRemoval.ets` 彻底清理）与 `QueryCacheStore`（键前缀 `orca:cache.v1.<family>:<hostId>`，含版本号与主机移除清理，禁止写入任何 token/密钥/敏感原文）。
  - 遵循 Preferences 单值上限与串行写约束，单条草稿软上限 256 KiB，不引入 RDB。
- **Mock 与测试框架（边界明确）**：
  - **严禁修改 `../../mobile/scripts/mock-server-*`**（主仓目录在本 Git 仓库外，遵守 `CLAUDE.md` §5 只读红线；已有方法如 `git.*`/`accounts.*`/`files.readDir`/`nativeChat.*`/`settings.*QuickCommands`/`worktree.create` 仅只读复用）。
  - **保留 `entry/src/main/ets/core/transport/testing/MockServerFixture.ets` 为 10 行固定测试参数常量**（不改作 handler 注册表）。
  - **本仓库内新建可编程 Fake RPC 路由测试框架**（如 `entry/src/main/ets/core/transport/testing/FakeRpcRouter.ets`，实现 `RpcClientContract`，支持按方法名/领域注册确定性 handler、模拟 `reply_staged` 多片返回、模拟入站二进制帧推送、模拟断线/超时与 `LogicalClientCutoverError`），作为 M7 全部单测与 Debug 页面自检的统一测试底座；若后续模拟器 WebSocket 级联调需要补齐 §2 所列主仓 Mock 缺口，在本仓库 `tools/` 下独立新建扩展脚本（不改 `../../mobile/`）。
- **验收条件**：
  1. 单测覆盖 `rpc.readStagedReply`（单片/多片拼接、共享超时、>32 MiB 拒收、损坏分片与 `error.data` 非法拒绝）、`runtime.clientCapabilities.update` 上报与迁移重报及旧宿主 `method_not_found` 降级、二进制帧分发与代际隔离、`DraftStore`/`QueryCacheStore` 读写与主机移除清理、图片缩放/裁剪边界计算。
  2. 单测覆盖本仓库 `FakeRpcRouter.ets` 领域注册、staged reply 桩与二进制帧推送桩；确认未修改 `../../mobile/` 且未破坏既有 170 项单测与 M0–M6 行为。
  3. `G-BUILD`、`G-TEST`、`G-HYGIENE`、`G-LINT`（DevEco 26.2 CLI）、`G-CI` 全绿。
- **依赖与可独立验证结果**：前置 `M7-01` 验收（已验收）；作为全部 P1/P2 任务的共享底座，可通过本地单测 + 编译 + Lint 独立验收。

---

### 4.1 P1 五组功能（`M7-03A` – `M7-07`）

#### M7-03A：HM-F06 Chat UI 核心会话与聊天设置

- **Android 行为依据**：`mobile/app/h/[hostId]/session/[worktreeId].tsx`、`mobile/app/native-chat-settings.tsx`、`mobile/src/settings/native-chat-settings-screen.tsx`、`mobile/src/session/native-chat/` 核心会话链路（`MobileNativeChatView.tsx`、`use-mobile-native-chat-controller.ts`、`agent-session/mobile-structured-agent-session-rpc.ts`、`mobile-structured-agent-session-host-support.ts`、`mobile-structured-transcript-subscription.ts`、`input/prompts/*`、`input/queued-messages/*`、`input/session-options/*`、`composer/drafts/*`）。
- **桌面 RPC / 移动端 allowlist**：
  - `MOBILE_AGENT_SESSION_RPC_METHODS`（`execution-host`）核心集：`agentSession.{createSupport,agents,create,ensure,reveal,send,sendRecorded,cancel,continueInterrupted,queuedMessageSend,queuedMessageDelete,queuedMessageMove,queuedMessageUpdate,queuedMessageEditHold,queuedMessagesResume,close,delete,respondToApproval,respondToQuestion,setOption,handoffStatus,options,modelCatalog,threadGoal,history,currentRequests,subscribe,unsubscribe,liveTextShown,subscribeStatus,item,rewind,cancelUsageLimitContinue,skipAsyncQuestions}`；兼容旧终端聊天回退 `nativeChat.{readSession,subscribe,unsubscribe}`（`execution-host`）。
  - `paired-desktop`：`settings.mutateNativeChatSessionOptions`、`settings.get`、`settings.update`、`runtime.clientEvents.subscribe/unsubscribe`（`nativeChatQueueFollowUpsChanged`、`nativeChatCiResultLinesChanged`）。
  - 能力门控：按 `mobile-structured-agent-session-host-support.ts` 30+ 能力键动态启停功能（含 `prompt-cancel`、`question-answers`、`queued-messages`、`queued-message-edit/reorder`、`coherent-model-catalog`、`permission-modes`、`rewind.phone.v1`、`continue-interrupted.phone.v1`、`thread-goal.phone.v1`、`skip-async-questions`）。
- **权限**：无新增静态权限（复用 `INTERNET`/`GET_NETWORK_INFO`）；使用系统剪贴板。
- **UI 页面**：
  - **会话页 Chat 模式**（扩展既有 `SessionPage.ets` 标签模型以同时支持 `chat` 与 `terminal` 标签）：原生 `HdsNavDestination` + 顶部标签条 + `LazyForEach` 消息转录流（用户消息、Assistant 文本、工具执行折叠卡 `ToolRun`/`ToolLine`、Turn Diff 汇总卡、权限审批卡、结构化问答卡、排队消息/离线队列区）+ 底部薄材质 Composer（多行输入、模型/思考强度/权限模式选择胶囊、发送/停止按钮）。
  - **聊天设置页**（替换 `SettingsPage.ets` `聊天` 占位入口）：`HdsNavDestination` + `ListItemGroup`，含字号滑杆（11–24 pt）、字体（`system`/`serif`/`mono`）、行距（`compact`/`default`/`relaxed`）、默认以聊天模式打开开关、恢复默认。
  - **视觉与偏差**：遵循 `D-009`，结构对齐 Android，色彩/圆角/间距 100% 使用 `DESIGN.md` 第 3 节令牌，逐页偏差记入 §10 与 `design/README.md`。
- **数据 / 存储**：
  - `orca:defaultSessionView`（`'terminal' | 'chat'`，默认 `'terminal'`）
  - `orca:newAgentSurface`（`'chat' | 'terminal'`）
  - `orca:nativeChatText`（JSON `{ size, font, lineSpacing, v: 2 }`）
  - `orca:nativeChatTabs:<encHostId>:<encWorktreeId>`（按工作区视图覆盖）
  - 草稿（`DraftStore`：`draft:chat:<worktreeId>`，保存文本/排队发送状态，16 KiB 兜底兼容）与本地转录缓存（`QueryCacheStore`：最近 8 会话 LRU，移除主机时清理）。
- **验收条件**：
  1. 在 Mock 驱动下完成 Chat 会话创建、转录回放与增量流更新、发送消息、停止生成、继续中断、排队消息增删改排序、权限批准/拒绝、结构化问答提交与模型/选项切换。
  2. 断线时消息进入明确失败/离线队列状态，不静默丢草稿，不自动重放未知投递。
  3. 聊天设置页改动即时反映到会话页并重启持久；中英文 `base`/`en_US` 零缺键。
  4. `G-BUILD`、`G-TEST`、`G-HYGIENE`、`G-LINT`、`G-CI` 全过。
- **依赖与可独立验证结果**：前置 `M7-02`；不依赖富渲染/附件即可通过单测、Mock 会话流与模拟器页面自检独立验收。

#### M7-03B：HM-F06 Chat UI 富内容、附件、斜杠命令与视图切换

- **Android 行为依据**：`mobile/src/components/markdown/MobileMarkdown.tsx`、`mobile/src/components/mermaid/MermaidDiagram.tsx`、`mobile/src/components/markdown/math/MobileMarkdownMath.tsx`、`mobile/src/session/native-chat/visual/MobileNativeChatVisualFrame.tsx`、`composer/attachments/*`、`composer/commands/*`、`composer/menus/*`、`composer/skills/*`、`mobile/src/files/attachments/mobile-agent-session-attachment-upload.ts`、`mobile-agent-image-fit.ts`。
- **桌面 RPC / 移动端 allowlist**：
  - `agentSessionAttachment.{uploadStart,uploadAppend,uploadCommit,uploadAbort,read,readTextChunk}`（`execution-host`，单片 `384 KiB` raw / `512 KiB` base64，单消息最多 `20` 图 / `64 MiB`，手机选文件硬上限 `18 MiB`）。
  - `clipboard.{startImageUpload,appendImageUploadChunk,commitImageUpload,abortImageUpload,saveImageAsTempFile}`（`execution-host`，单帧回退上限 `256 KiB` base64；图片缩放最长边 `2000 px`、上限 `3.75 MiB` JPEG q=0.85）。
  - `agentSession.{conversationCommand,commands,readVisual}`、`skills.discover`、`files.readChatImage`、`files.searchPaths`、`files.list`（`execution-host`）。
- **权限**：无新增静态权限（相册走 `PhotoViewPicker`，文件走 `DocumentViewPicker`，剪贴板图片走系统 `pasteboard`）。
- **UI 页面**：
  - 复用 `M7-03A` Chat 会话页：补齐 Markdown 富文本组件（标题/列表/引用/表格/代码块高亮与复制）、Mermaid/KaTeX 渲染与全屏缩放、`::orca-visual` 沙箱卡片（ArkWeb 隔离渲染，禁用同源权限，单视觉 ≤512 KiB，随浅/深主题同步）、Composer 附件托盘（选图/选文件/粘贴图片/移除）、`/` 斜杠命令与 `@` 文件/Skill 补全弹层、会话内聊天↔终端视图切换与双指缩放改 `orca:nativeChatText`。
  - 斜杠命令约束：手机支持 `/fork`、`/usage`、`/clear`、`/compact`（后两者有待发附件时禁止且超时 ≥195 s）；`/resume`、`/side`、`/btw` 显式提示“仅桌面端支持”。
- **数据 / 存储**：复用 `M7-03A` 的 `DraftStore`（扩展保存待发附件元信息与已选 Skill）与 `orca:terminalLinkOpenMode`（链接点击打开模式）。若引入本地只读 Mermaid/KaTeX 静态资源进 `entry/src/main/resources/rawfile/`，须沿用 M2 xterm.js 打包方案并经用户确认，不引入未经批准的 ohpm 依赖。
- **验收条件**：
  1. 单测覆盖图片 2000 px / 3.75 MiB 适配、384 KiB 分片上传状态机（开始/续传/提交/中止/256 KiB 回退）、18 MiB 选文件超限拒收、斜杠命令过滤与桌面专属拒绝、`::orca-visual` 512 KiB 上限与沙箱隔离配置。
  2. Mock 环境下 Markdown/代码块/表格/Mermaid/KaTeX/Visual 渲染、浅深主题适配、附件预览与聊天↔终端切换可用。
  3. `G-BUILD`、`G-TEST`、`G-HYGIENE`、`G-LINT`、`G-CI` 全过。
- **依赖与可独立验证结果**：前置 `M7-03A`；独立验证含富渲染单测、附件分片状态机单测与模拟器展示截图。

#### M7-04A：HM-F08 源码管理（Git 变更、暂存、提交、历史与冲突）

- **Android 行为依据**：`mobile/app/h/[hostId]/source-control/[worktreeId].tsx`、`mobile/app/h/[hostId]/history/[worktreeId].tsx`（重定向至 `tab=history`）、`mobile/src/source-control/{MobileSourceControlPanel.tsx,git/*,changes/*,conflicts/*,commits/*,history/*,branches/*,workflows/*,folder/*}`。
- **桌面 RPC / 移动端 allowlist**：
  - `git.*`（`execution-host`，核心 29 个）：`status`、`upstreamStatus`（旧宿主不可用 `method_not_found` 时回退读取 `git.status` 响应中的 `upstreamStatus` 字段，不调用不存在的 `git.status.upstreamStatus` 方法）、`branchCompare`、`branchDiff`、`commitCompare`、`commitDiff`、`diff`、`history`、`localBranches`、`remoteCommitUrl`（被拒时隐藏菜单）、`checkIgnored`、`atRiskLocalFiles`、`stage`、`unstage`、`bulkStage`、`bulkUnstage`、`discard`、`commit`、`push`、`pull`、`fetch`、`fastForward`、`checkout`、`rebaseFromBase`、`forkSync`、`resolveConflict`、`completeMerge`、`abortMerge`、`abortRebase`。
  - AI 提交信息（`execution-host`，3 个）：`git.discoverCommitMessageModels`、`git.generateCommitMessage`、`git.cancelGenerateCommitMessage`（单通道取消支持）。
  - 辅助：`worktree.show`、`repo.baseRefDefault`、`repo.searchRefs`、`agent.launch`（`execution-host`）；`settings.get`（`paired-desktop`，读取 `sourceControlGroupOrder`/`sourceControlCompareAgainstUpstream`/`sourceControlAi`）。
- **权限**：无新增权限；使用剪贴板与外部链接（`openLink`）。
- **UI 页面**：
  - **源码管理主页面**（从主机工作区页与会话页顶栏/菜单进入）：`HdsNavDestination` + 顶部 Tab（变更 / 提交历史 / PR，PR Tab 本项先置入口、`M7-04B` 填充）+ 变更分组列表（已暂存 / 未暂存 / 未跟踪 / 冲突）+ 底部提交输入区（支持 AI 生成与取消、提交/推送/拉取动作条）+ 提交详情子页与分支切换/对比弹层。
  - 冲突解决页/确认弹窗：支持按文件选 ours/theirs/标记已解决、继续或中止 Merge/Rebase；旧宿主不支持 `git.resolveConflict`/`completeMerge` 时提示升级桌面。
- **数据 / 存储**：无独立 `orca:` 偏好键（读取桌面 `settings.get`）；提交草稿存入 `DraftStore`（`draft:commit:<worktreeId>:<hostId>:<executionHost>`，随主机移除清理）。
- **验收条件**：
  1. 单测覆盖状态分组、上游降级、冲突能力门控、提交草稿持久化，以及 **`git.commit`/`git.push`/`git.discard` 断线未知投递严禁自动重试**。
  2. Mock 驱动下完成变更查看、单个与批量暂存/取消暂存、丢弃二次确认、提交、AI 生成与取消、提交历史与分支对比。
  3. `G-BUILD`、`G-TEST`、`G-HYGIENE`、`G-LINT`、`G-CI` 全过。
- **依赖与可独立验证结果**：前置 `M7-02`；可脱离 PR 与 Diff 细节独立测试与验收。

#### M7-04B：HM-F08 源码管理（Diff Review 与 PR）

- **Android 行为依据**：`mobile/app/h/[hostId]/review/[worktreeId].tsx`、`mobile/app/h/[hostId]/pr/[worktreeId].tsx`（重定向至 `source-control?tab=pr`）、`mobile/src/source-control/review/{MobileDiffReviewRouteScreen.tsx,diff-loading/*,diff-actions/*,diff-screen/*,review-notes/*,pull-request/*,creation/*,github-operations/*,agent-launch/*}`。
- **桌面 RPC / 移动端 allowlist**：
  - `hostedReview.*`（`execution-host`，4 个）：`getCreationEligibility`（不可用时 fail-closed 禁用“推送并创建”）、`create`、`createStacked`、`forBranch`（覆盖 GitHub/GitLab/Bitbucket/Azure DevOps/Gitea）。
  - `github.*`（`execution-host`，PR 核心 23 个）：`repoSlug`、`prForBranch`、`workItemDetails`、`prChecks`、`prCheckDetails`、`prComments`、`prFileContents`、`listAssignableUsers`、`mergePR`、`updatePR`、`updatePRTitle`、`updatePRState`、`markPRDraft`、`markPRReadyForReview`、`setPRAutoMerge`、`requestPRReviewers`、`removePRReviewers`、`rerunPRChecks`、`addIssueComment`、`addPRReviewComment`、`addPRReviewCommentReply`、`resolveReviewThread`、`setPRFileViewed`。
  - `github.project.*`（`paired-desktop`，2 个）：`updateIssueCommentBySlug`、`deleteIssueCommentBySlug`。
  - `git.generatePullRequestFields`、`git.cancelGeneratePullRequestFields`、`worktree.set`（保存 `linkedPR`/`linkedGitLabMR`/`suppressedGitHubPR`/`baseRef`/`diffComments`）。
- **权限**：无新增权限；外部链接跳转 PR 页面。
- **UI 页面**：
  - **Diff Review 页**：`HdsNavDestination`，支持文件切换、逐行增删高亮（复用 `M7-03B` 语法高亮，单文件限制 24,000 字符 / 500 行防卡顿）、图片 Diff 对比、`diff_too_large` / `tooLarge` 非错误降级卡片、单行批注与草稿保存、就地暂存/取消暂存。
  - **PR Tab 与创建/关联弹层**：PR 概览（状态/Draft/AutoMerge/Reviewers）、Checks 列表与详情/重跑、评论与 Review 线程回复/Resolve、推送并创建 PR（含 AI 字段生成）、关联/取消关联 PR（写 `suppressedGitHubPR` 防止自动重关联）、发起 PR AI 分诊（`agent.launch`）。
- **数据 / 存储**：Diff 批注草稿存入 `DraftStore`（`draft:reviewNote:<worktreeId>:<hostId>:<executionHost>`）；其余设置取自 `settings.get`（`diffShowWhitespace`、`prAutoRefresh`）。
- **验收条件**：
  1. 单测覆盖 `diff_too_large` 降级、图片/二进制 Diff 判定、托管资格 fail-closed、取消关联写 `suppressedGitHubPR`、`github.*` 写操作禁止自动重放。
  2. Mock 环境下完成逐行 Diff 浏览、批注草稿保存恢复、PR 查看/创建/评论/Checks 重跑/合并确认。
  3. `G-BUILD`、`G-TEST`、`G-HYGIENE`、`G-LINT`、`G-CI` 全过。
- **依赖与可独立验证结果**：前置 `M7-04A`（可选复用 `M7-03B` Markdown/高亮）；可独立单测与 Mock 验收。

#### M7-05A：HM-F09 文件浏览、搜索与变更管理

- **Android 行为依据**：`mobile/app/h/[hostId]/files/[worktreeId].tsx`、`mobile/src/files/explorer/*`、`file-tree.ts`、`file-list-fallback.ts`、`file-content-search-operations.ts`、`mutation-ownership/mobile-file-mutation-ownership.ts`、`use-mobile-file-explorer-share.ts`。
- **桌面 RPC / 移动端 allowlist**：
  - `files.*`（`execution-host`，浏览/搜索/变更/上传 19 个）：`readDir`（游标分页，门控 `files.readDir.paged.v1`）、`list`（旧宿主回退）、`searchPaths`（文件名搜索，上限 32）、`search`（内容搜索，门控 `files.mobile-content-search.v1`）、`stat`、`pathsExist`、`readChunk`（384 KiB 分片下载分享）、`createFile`、`createDir`、`rename`、`copy`、`delete`（永久删除，大目录超时 5 分钟，门控 `files.mobile-explorer-mutations.v1`）、`uploadBegin`、`saveChunk`、`uploadCommit`、`saveAbort`（分片上传，门控 `files.upload.staged.v1`）、`open`、`openDiff`。
  - 写操作归属护栏：携带 `files.mutation-ownership.v1` 令牌，防止迁移中的工作区误写到错误主机。
- **权限**：无新增静态权限；本地选文件上传用 `picker.DocumentViewPicker` + `fileIo` 分块读，下载后分享用系统 `@kit.ShareKit` / 缓存目录临时文件（用完清理）。
- **UI 页面**：
  - **工作区文件浏览页**（从主机工作区页与会话页入口进入）：`HdsNavDestination` + 面包屑路径栏 + 分页目录列表（文件夹/文件图标、大小、修改时间）+ 顶部搜索切换（文件名搜索 / 内容搜索）+ 长按 `Menu`（重命名、复制、删除二次确认、分享）+ 底部悬浮操作条（新建文件/文件夹、上传文件；同名冲突弹层支持“保留两者 / 跳过”）。
- **数据 / 存储**：无独立 `orca:` 键；分享下载落入应用沙箱缓存目录（单文件最大 `256 MiB`，下载完二次 `stat` 校验 `size/mtime/ctime` 未变化，并在分享后或清理时删除）。上传硬上限 `18 MiB`/文件（`384 KiB` raw / `512 KiB` base64 分片）。
- **验收条件**：
  1. 单测覆盖 `readDir` 分页与 `list` 回退、ownership 令牌校验、384 KiB 分片上传/中止/同名冲突、下载二次 `stat` 一致性校验、18 MiB 超限拒收与无能力时隐藏对应入口。
  2. Mock 环境下完成目录浏览、文件名与内容搜索、新建/重命名/复制/删除与模拟上传。
  3. `G-BUILD`、`G-TEST`、`G-HYGIENE`、`G-LINT`、`G-CI` 全过。
- **依赖与可独立验证结果**：前置 `M7-02`；可独立于文件预览/编辑器完成单测与 Mock 验收。

#### M7-05B：HM-F09 文件多格式预览与受保护编辑

- **Android 行为依据**：`mobile/app/h/[hostId]/files/preview/[worktreeId].tsx`、`mobile/src/files/{MobileFilePreviewScreen.tsx,preview/*,markdown/*,media/*,attachments/MobileChatAttachmentPreview.tsx,session-documents/*}`、`mobile/src/drafts/document-edit-draft-rows.ts`。
- **桌面 RPC / 移动端 allowlist**：
  - `files.*`（`execution-host`，预览/编辑/Artifact 11 个）：`read`、`readPreview`、`readChunk`、`readDocPreview`、`writeIfUnchanged`（门控 `files.mobile-write-if-unchanged.v1` + `files.write.disk-precondition.v1`，带 `expectedSignature` 与 `requireLosslessUtf8: true`）、`resolveTerminalPath`、`statTerminalArtifact`、`readTerminalArtifact`、`readTerminalArtifactChunk`（门控 `files.readTerminalArtifactChunk.v1`）、`readTerminalArtifactPreview`、`writeTerminalArtifact`。
  - 关联（`execution-host`）：`markdown.{readTab,saveTab}`、`agentSessionAttachment.{read,readTextChunk}`。
- **权限**：无新增静态权限；PDF/文档系统预览使用鸿蒙 `filePreview` 或系统分享打开沙箱临时文件，音视频使用原生 `Video`/AVPlayer。
- **UI 页面**：
  - **统一文件预览与编辑页**：支持三种来源（`worktree` / `terminalArtifact` / `chatAttachment`）与行号定位（`line`/`column`）。
  - 多格式渲染视图：代码（语法高亮，上限 48,000 字符 / 3,000 段，带行号与复制）、Markdown（预览/源码切换，复用 `M7-03B` 渲染器，支持会话 Markdown 笔记标签）、图片（双指缩放与平移）、SVG（预览/源码切换）、HTML（ArkWeb `javaScriptAccess(false)` 沙箱，预览/源码切换并拦截跳转）、音视频播放与 PDF 打开按钮。
  - **受保护文本编辑模式**：切换编辑态、展示未保存提示与“恢复草稿/放弃/复制”横幅；含 `U+FFFD`、被截断、超出 `720 KiB` 或宿主缺少能力时自动锁定只读并说明原因。
- **数据 / 存储**：编辑草稿存入 `DraftStore`（`draft:fileEdit:<worktreeId>:<hostId>:<executionHost>:<path>` 与 `draft:markdownTab:...`，结构 `{ content, baseHash, savedAt }`）。
- **验收条件**：
  1. 单测覆盖可编辑性判定（`U+FFFD`/截断/>720 KiB/只读能力）、`writeIfUnchanged` 签名冲突处理、草稿恢复与放弃、三类来源路由参数解析、HTML 沙箱安全策略。
  2. Mock 环境下完成代码/Markdown/图片/SVG/HTML/PDF 预览、行号跳转与受保护编辑保存。
  3. `G-BUILD`、`G-TEST`、`G-HYGIENE`、`G-LINT`、`G-CI` 全过。
- **依赖与可独立验证结果**：前置 `M7-05A`、`M7-03B`（复用 Markdown/高亮）；可独立单测与 Mock 验收。

#### M7-06：HM-F10 新建工作区

- **Android 行为依据**：`mobile/app/new-workspace.tsx`、`mobile/app/h/[hostId]/new-workspace.tsx`、`mobile/src/new-workspace/{NewWorkspaceOverlay.tsx,NewWorkspaceHostPicker.tsx,creation/*,source-selection/*,runtime/*}`、`mobile/src/project-admission/*`。
- **桌面 RPC / 移动端 allowlist**：
  - `MOBILE_PROJECT_RPC_METHODS`（`execution-host`，19 个）：`project.list`、`projectGroup.list`、`projectHostSetup.list`、`folderWorkspace.{list,create,delete}`、`repo.{list,gitAvailable,baseRefDefault,searchRefs,hooks,update,sparsePresets,saveSparsePreset}`、`repo.{add,checkCloneTarget,clone,create,defaultCreateParent}`（门控 `mobile.project-admission.v1`，配合 `files.browseServerDir`）。
  - 工作区/SSH/预检（`execution-host`）：`worktree.{create,prefetchCreateBase,resolvePrBase,resolveMrBase,runApprovedSetup,list,ps,listRetiredNames}`、`agent.{launch,launchReplay}`、`ssh.{connect,getState,listTargets,listTargetSummaries,listRemovedTargetLabels}`、`preflight.{check,detectAgents,installedAgents,detectRemoteAgents,refreshAgents}`。
  - 来源搜索：`github.{listWorkItems,workItem,workItemByOwnerRepo,repoSlug}`（`execution-host`）、`gitlab.{listWorkItems,workItemByPath,workItemDetails}`（`execution-host`）、`linear.{listIssues,searchIssues,status,getIssue,issueContext}` 与 `jira.{status,searchIssues,listIssues,getIssue}`（`default-scope-host`）、`linear.resolveCurrentIssue`（`execution-host`）。
  - `paired-desktop`：`mobileRelay.hosts.{list,worktrees}`、`ui.get`（受信 Setup 钩子）、`settings.get`。
- **权限**：无新增权限；剪贴板粘贴 URL、外部链接打开 Issue。
- **UI 页面**：
  - 入口（已核实两处占位均存在于现网源码，直接替换）：
    1. **首页悬浮 FAB `+`**：`entry/src/main/ets/features/home/HomeFrame.ets:774-792`（`fabButton`，当前触发 `toast(AppI18n.text('m3_004'))`；多主机时先经主机选择器进入新建工作区）。
    2. **主机工作区页底部 `+` 按钮**：`entry/src/main/ets/features/hosts/HostWorkspacesPage.ets:349-360`（`bottomBar()` 右侧 `44×44` 圆钮，当前触发 `toast(AppI18n.text('hosts_new_workspace_later'))`；点击直接携带当前 `hostId` 进入新建工作区）。
  - **多主机选择器**（>1 台已配对主机时先选配对桌面）→ **新建工作区半模态/全屏流程**：选择 Project 与“运行于（Run on）”执行主机、SSH 连接状态与一键连接门禁、**7 种来源模式**（`Smart` / `GitHub` / `Linear` / `Jira` / `GitLab` / `Branch` / `Name`）与剪贴板 URL/`#编号` 自动解析、高级选项（自定义名称、分支名、“复用已有分支 vs 创建新本地分支”开关、Sparse Preset）、Setup 脚本审查与信任确认、嵌入式“添加项目”（浏览服务器目录 / Clone / 创建项目）。
- **数据 / 存储**：表单状态仅内存维护；新建 Agent 标签时读取 `orca:defaultSessionView` 决定进入 Chat 或 Terminal。
- **验收条件**：
  1. 单测覆盖 7 种模式状态机与无 `mobile.tasks.v1` 时降级为 `Branch/Name`、粘贴 GitHub/GitLab URL 与 `#123` 解析、`worktree.create-idempotency.v1` 50 s 幂等窗口（无能力时严禁重放、且永不重放 `folderWorkspace.create`）、`worktree.open-existing-branch.v2` 开关门控、SSH 阻断门禁、10 分钟创建超时配置。
  2. Mock 环境下完成选主机 → 选项目 → 7 模式搜索/填写 → 创建成功跳转会话页，以及项目接入子流程。
  3. `G-BUILD`、`G-TEST`、`G-HYGIENE`、`G-LINT`、`G-CI` 全过。
- **依赖与可独立验证结果**：前置 `M7-02`；可独立单测与 Mock 验收。

#### M7-07：HM-F12 Quick Commands（快速命令）

- **Android 行为依据**：`mobile/src/session/MobileSessionSheets.tsx`、`mobile/src/terminal/quick-commands/{QuickCommandsSheet.tsx,QuickCommandsList.tsx,QuickCommandRow.tsx,QuickCommandEditorForm.tsx,quick-commands.ts,quick-command-draft.ts,use-quick-commands.ts,mobile-quick-command-operations.ts,mobile-session-quick-command-launch.ts}`、`src/shared/terminal/quick-commands/*`。（注：`HM-F12` 中的“会话标签批量关闭”已于 M2 按 D-004 交付，本项仅补齐 Quick Commands。）
- **桌面 RPC / 移动端 allowlist**：
  - `paired-desktop`（2 个）：`settings.getTerminalQuickCommands`、`settings.updateTerminalQuickCommands`（`{ mutation: { type: 'upsert', command } | { type: 'delete', id } }`，桌面同步规范化列表）。
  - `execution-host`（启动）：终端命令走 `session.tabs.createTerminal`（`appendEnter: true` 时扁平化多行并传 `startupCommand` + `startupCommandDelivery: 'shell-ready'`；`false` 时传 `initialPrompt` + `enter: false` 并提示“已插入”）；Agent 提示词走 `agentSession.create` / 终端 Agent 启动（遵循 `orca:defaultSessionView`）。
  - 能力门控：`terminal.quick-commands.v1`（硬门控，无则完全隐藏入口）；`terminal.quick-commands.long-prompts.v1`（无则编辑限制 6,000 字符并提示更新宿主，有则上限 256 KiB UTF-8 JSON 字节）；`terminal.quick-commands.large-lists.v1`（端侧在 `M7-02` 声明后突破 40 条限制）。
- **权限**：无新增权限。
- **UI 页面**：
  - **会话页内 Quick Commands 抽屉**（`bindSheet` 厚材质 + 降级实色，3 视图切换：`list` 含当前仓库 Project 与 Global 分区及排序搜索、`editor` 新增/编辑表单、`agent` 支持的 TUI Agent 选择器）；删除使用居中 `ImmersiveDialog` 二次确认（同步删桌面数据）。
  - 在文件夹/浮动工作区（`repoId === null`）自动禁用 Project 作用域，仅允许 Global。
- **数据 / 存储**：**无本地持久存储**（完全由配对桌面持有，仅打开抽屉时懒加载，FIFO 串行写队列，保存失败回滚乐观更新，遇 `LogicalClientCutoverError` 读重试 ≤5 次；解析返回 `null` 时 fail-closed 报错，**严禁回退 `[]` 以免覆盖清空桌面命令**）。
- **验收条件**：
  1. 单测覆盖 3 项能力门控、标签 80 字符 / 终端文本 4,000 字符 / 提示词 6,000 vs 256 KiB / 整表 `4 MiB - 128 KiB` 校验、多行扁平化、FIFO 串行更新与失败回滚、损坏列表 fail-closed 保护、`stdin-after-start` Agent 过滤。
  2. Mock 环境下（Mock 已含 `settings.*QuickCommands`）完成抽屉打开、搜索、新建/编辑/删除与执行/插入。
  3. `G-BUILD`、`G-TEST`、`G-HYGIENE`、`G-LINT`、`G-CI` 全过。
- **依赖与可独立验证结果**：前置 `M7-02`（需在握手声明 long-prompts / large-lists 能力）；可独立单测与 Mock 验收。

---

### 4.2 P2 四组功能（`M7-08` – `M7-11F`）

#### M7-08：HM-F07 语音输入与语音设置

- **Android 行为依据**：`mobile/app/voice-settings.tsx`、`mobile/src/settings/{voice-settings-screen.tsx,voice-settings-operations.ts,voice-transcribe-on-section.tsx,voice-dictation-modes.ts}`、`mobile/src/dictation/*`、`mobile/src/hooks/{use-mobile-dictation.ts,mobile-dictation-audio-chunk.ts,mobile-dictation-device-engine.ts,mobile-dictation-pending-audio-budget.ts,mobile-dictation-retry.ts}`、`mobile/src/session/native-chat/composer/dictation/MobileNativeChatComposerMic.tsx`。
- **桌面 RPC / 移动端 allowlist**：
  - `paired-desktop`（8 个，`runtime-rpc-mobile-paired-desktop-methods.ts`）：`speech.dictation.{setup,start,chunk,finish,cancel}`、`speech.models.{list,download,delete}`。（OpenAI API Key 配置保持桌面专属，不在移动端暴露。）
- **权限**：
  - **新增 1 项动态敏感权限**：`ohos.permission.MICROPHONE`（在 `entry/src/main/module.json5` 声明 `reason` 与 `usedScene.when: "inuse"`，并同步更新 [隐私与权限声明.md](../隐私与权限声明.md) 与 [发布清单.md](../发布清单.md) §7）。
  - 使用 `@kit.AudioKit`（`audio.createAudioCapturer`：16 kHz、单声道、16-bit signed LE PCM、`SOURCE_TYPE_VOICE_COMMUNICATION`）、防息屏（`window.setWindowKeepScreenOn`）、音频焦点/中断回调（切后台/来电自动停止录音）与剪贴板兜底复制。
  - **端侧 STT 鸿蒙差异（已核实 API 26 SDK）**：Android 的 Google ML Kit GenAI 与 Android `SpeechRecognizer` 在鸿蒙不存在；鸿蒙 `@kit.CoreSpeechKit`（`@hms.ai.speechRecognizer`）**当前仅支持 `zh-CN` 离线识别且单次最长 60 s**。因此：
    - **默认/主路径（`computer` 及 `automatic` 回退）**：采集 16 kHz PCM 分片（每片 ≤5 s / `160 KB` raw base64，单调 `seq` 去重，最多 4 个在途分片，断线 30 s 宽限 / `960 KB` 缓冲），经 E2EE RPC 流式上传配对桌面转写（桌面本地 GGUF 模型或桌面端配置的云转写）。
    - **可选端侧路径（`phone` / `automatic` 中文）**：在支持 `SystemCapability.AI.SpeechRecognizer` 且语言为中文时可尝试 `CoreSpeechKit` 写入 PCM（640/1280 B 块），任一失败无缝用内存完整 PCM 录音缓存回放给桌面转写或提示重试（不丢录音）。
- **UI 页面**：
  - **语音设置页**（替换 `SettingsPage.ets` `语音` 占位入口）：`HdsNavDestination` + `ListItemGroup`，含转写位置选择（自动 / 本机[仅中文离线] / 电脑）、桌面听写开关/模式/长按录音/去语气词/静音停止时长、桌面语音模型列表（下载/切换/删除）。
  - **听写交互控件**：会话页（Chat 与终端 Composer）麦克风按钮、实时录音胶囊（`DictationPill` + RMS 音量电平条 + 取消/完成/重试）与桌面首次配置引导弹层（`DictationSetupSheet`）；权限拒绝时引导去系统设置。
- **数据 / 存储**：
  - `orca:dictationEngine`（Preferences，`'automatic' | 'phone' | 'computer'`，默认 `'automatic'`；不支持端侧识别设备在 UI 标注说明）。
  - 完整 PCM 录音仅驻留内存用于失败回放重试，转写结束或离开页面立即释放，不落盘。
- **验收条件**：
  1. 单测覆盖 16 kHz PCM 切分（≤160 KB）、单调 `seq`、4 并发窗口、960 KB 缓冲上限与丢弃策略、端侧失败无缝回放桌面、权限拒绝/切后台中断处理、`orca:dictationEngine` 持久。
  2. Mock 环境下完成模型列表/下载/删除、`speech.dictation.start → chunk → finish` 完整写入输入框，以及 `voice-settings` 配置生效；隐私声明同步更新。
  3. `G-BUILD`、`G-TEST`、`G-HYGIENE`、`G-LINT`、`G-CI` 全过（真机麦克风音质与 `CoreSpeechKit` 实测登记为后续真机复测项）。
- **依赖与可独立验证结果**：前置 `M7-02`、`M7-03A`；音频采集与引擎通过接口注入可 100% 离线单测与 Mock 验收。

#### M7-09：HM-F11 Agent 账号切换与用量

- **Android 行为依据**：`mobile/app/h/[hostId]/accounts.tsx`（`.web.tsx`）、`mobile/src/accounts/*`（29 文件）、`mobile/src/home/tabs/{MobileHomeUsageTab.tsx,home-usage-cards.ts}`、`mobile/src/home/MobileHomeStats.tsx`、`mobile/src/session/native-chat/usage/MobileNativeChatAccountUsageSheet.tsx`、`transcript/notices/MobileAntigravityChatAccountSheet.tsx`。
- **桌面 RPC / 移动端 allowlist**：
  - `paired-desktop`（15 个）：`accounts.{list,subscribe,unsubscribe,selectClaude,selectCodex,selectCodexForTarget,selectData,renameClaude,renameCodex,consumeCodexResetCredit,hostSignInStart,hostSignInWait,hostSignInSubmitCode,hostSignInCancel}`、`stats.summary`。
  - `execution-host`（4 个）：`accounts.{antigravityList,antigravitySelect}`（长超时防宿主钥匙串弹窗阻塞）、`agentSession.accountUsage`（45 s 超时，门控 `agent-session.account-usage.phone.v1`）、`agentSession.cancelUsageLimitContinue`。
- **权限**：无新增权限；使用 `UIAbilityContext.openLink` 打开宿主 OAuth 登录页（严格按 `isHostAccountSignInPage` 域名白名单校验）与剪贴板复制设备码/链接。
- **UI 页面**：
  - **首页“用量”Tab**（替换 `HomeFrame.ets` 占位）：跨主机统计汇总 + 各主机提供商用量卡片（进度条遵循 `orca:usagePercentageDisplay` 已用/剩余切换、60 s 本地倒计时刷新），点击进入对应主机账号页。
  - **主机账号页**：`HdsNavDestination`，分组展示 Claude、Codex（区分 `host` 与各 `wslDistro` 目标）、OpenCode/Devin、Antigravity、其他只读 Agent 用量窗口；支持切换活动账号、重命名、发起宿主 OAuth/设备码登录（含输入验证码与取消）、消费 Codex 重置额度（二次确认锁定 `expectedScope`）。
  - **会话内弹层**：Chat `/usage` 账号用量弹层与 Antigravity 账号切换弹层。
- **数据 / 存储**：
  - 复用既有 `orca:usagePercentageDisplay`（`'used' | 'remaining'`，已在 M3 `B1-16` 持久化）。
  - `QueryCacheStore` 缓存账号列表（`accounts.snapshot@1`）：**落盘前强制剔除全部用量百分比字段（`withoutAccountUsage`）**，且仅当 `dataUpdatedAt >= Math.max(lastConnectedAt, mountedAt)` 时才绘制实时百分比，绝不把离线陈旧额度当实时数据展示。
- **验收条件**：
  1. 单测覆盖快照解码（5 类提供商 + WSL 目标）、`withoutAccountUsage` 缓存清洗、实时新鲜度守卫、Codex 重置额度 `expectedScope` fail-closed 拦截、OAuth 链接白名单校验、`used`/`remaining` 显示切换。
  2. Mock 环境下首页“用量”Tab、主机账号页切换/重命名/登录/重置额度与会话内 `/usage` 完整可用。
  3. `G-BUILD`、`G-TEST`、`G-HYGIENE`、`G-LINT`、`G-CI` 全过。
- **依赖与可独立验证结果**：前置 `M7-02`、`M7-03A`；可独立单测与 Mock 验收。

#### M7-10：HM-F13 浏览器视图与浏览器设置

- **Android 行为依据**：`mobile/app/browser-settings.tsx`、`mobile/src/settings/browser-settings-screen.tsx`、`mobile/src/browser/*`（51 文件，含 `MobileBrowserPane.tsx`、`screencast/browser-screencast-protocol.ts`、`browser-frame-pacer.ts`、`page-interaction/*`、`certificate/*`、`link-open/*`）。
- **桌面 RPC / 移动端 allowlist**：
  - `browser.*`（`execution-host`，22 个）：
    - 流与视口（4）：`browser.screencast`（订阅）、`browser.screencast.ack`、`browser.screencast.unsubscribe`、`browser.viewport`
    - 导航与配置（7）：`browser.goto`、`browser.back`、`browser.forward`、`browser.reload`、`browser.stop`（门控 `browser.mobile-stop.v1`）、`browser.tabCreate`、`browser.profileList`
    - 输入事件（7）：`browser.mouseClick`、`browser.mouseDown`、`browser.mouseMove`、`browser.mouseUp`、`browser.mouseWheel`、`browser.keyboardInsertText`、`browser.keypress`
    - 弹窗与证书（4）：`browser.dialogAccept`、`browser.dialogDismiss`、`browser.pagePromptAnswer`（门控 `browser.page-prompts.v1`）、`browser.certificate.proceed`（门控 `browser.certificate-trust.v1`）
- **权限**：无新增权限；使用 `@kit.ImageKit`（`image.createImageSource` 直接将二进制 JPEG/PNG 解码为 `PixelMap`，零 base64 中转）、`openLink`（外部打开）与剪贴板。
- **UI 页面**：
  - **非本地 WebView 浏览**：按 Android 架构渲染桌面远程 Chromium 投屏帧流（双缓冲 `Image(PixelMap)` 交替提交，旧 `PixelMap` 及时 `release()` 防显存泄漏）。
  - **会话页 Browser 标签体**：地址栏与前进/后退/刷新/停止/Profile 切换/Web↔Mobile 视口切换 + 交互画布（单击→`mouseClick` 14 vp 容差、550 ms 长按→右键、单指拖拽→70 ms 节流 `mouseWheel`、双指缩放与平移）+ 隐藏输入框捕获中文 IME 组合输入（组合态暂存、提交后按字素 diff 串行发 `Backspace`/`keyboardInsertText`）+ JS 弹窗（alert/confirm/prompt）、页面提示（外部应用跳转拦截 `orca:` scheme）、TLS 证书放行确认与下载状态提示（文件选择器错误 `browser_file_chooser_opened` 仅 Toast 绝不重试）。
  - **浏览器设置页**（替换 `SettingsPage.ets` `浏览器` 占位入口）+ 链接打开方式弹层（询问 / 在 Orca 浏览器打开 / 在手机浏览器打开）。
- **数据 / 存储**：
  - `orca:terminalLinkOpenMode`（Preferences，`'ask' | 'orca-browser' | 'phone-browser'`，默认 `'ask'`，同时接入终端与聊天链接点击）。
  - `browserViewModeByPageKey`（`'web' | 'mobile'`，LRU 40）与帧缓冲仅内存驻留，应用进后台时释放帧缓存。
- **验收条件**：
  1. 单测覆盖 16 字节二进制帧头解析（magic `0x62`/v1/op1/format/u32 LE `seq`/`metadataLength`/UTF-8 JSON/图像字节）、累计 `browser.screencast.ack`、坐标反投影与缩放换算、IME diff 串行队列、`orca:` 外链拦截与 `browser_file_chooser_opened` 禁重试。
  2. Mock 推送合成二进制 JPEG 帧驱动双缓冲渲染、导航/视口切换/弹窗处理及 `browser-settings` 持久化验证；确保 `PixelMap.release()` 生命周期无泄漏。
  3. `G-BUILD`、`G-TEST`、`G-HYGIENE`、`G-LINT`、`G-CI` 全过。
- **依赖与可独立验证结果**：前置 `M7-02`（二进制帧分发）；可为 `M7-11F` Bots 连接器登录提供 bare 模式复用，独立验收。

#### M7-11A：HM-F14a 任务（Tasks）

- **Android 行为依据**：`mobile/app/h/[hostId]/tasks.tsx`（`.web.tsx`）、`mobile/src/home/MobileHomeTasksSection.tsx`、`mobile/src/tasks/*`（152 文件，含 `providers/{jira/,linear/}`、`project-board/`、`task-list/`、`item-detail/`、`hosted-review/`、`workspace-creation/`）。
- **桌面 RPC / 移动端 allowlist**（共 96 个任务/工单方法，门控 `mobile.tasks.v1`）：
  - `default-scope-host`（32 个，`runtime-rpc-mobile-tracker-methods.ts`）：`jira.*`（7：`status/connect/listIssues/searchIssues/getIssue/issueComments/attachmentImage`）与 `linear.*`（25：`status/connect/selectWorkspace/listTeams/teamStates/teamLabels/teamMembers/listIssues/searchIssues/agentSearchIssues/mcpListIssues/getIssue/issueComments/issueContext/createIssue/updateIssue/addIssueComment/listProjects/getProject/listProjectIssues/createProject/listCustomViews/getCustomView/listCustomViewIssues/listCustomViewProjects`）。其中 `jira.connect`/`linear.connect`/`linear.selectWorkspace` 必须遵循 fail-closed 语义，防止在错误主机写入凭据。
  - `execution-host`（48 个）：`linear.resolveCurrentIssue`、`ui.{getJiraQuickFilters,setJiraQuickFilters,getJiraSavedFilters,mutateJiraSavedFilters}`、`github.*`（31 个，含 `createIssue`/`updateIssue`/`uploadAttachment`/`countWorkItems` 等）、`gitlab.*`（12 个：`listWorkItems/workItemDetails/workItemByPath/todos/createIssue/updateIssue/addIssueComment/addMRComment/mergeMR/resolveMRDiscussion/updateMR/updateMRState`）。
  - `paired-desktop`（16 个）：`github.project.*`（`listAccessible/listViews/viewTable/resolveRef/workItemDetailsBySlug/listLabelsBySlug/listAssignableUsersBySlug/listIssueTypesBySlug/updateIssueBySlug/updatePullRequestBySlug/updateIssueTypeBySlug/updateItemField/clearItemField/addIssueCommentBySlug/updateIssueCommentBySlug/deleteIssueCommentBySlug`）。
- **权限**：无新增静态权限（GitHub 评论图片附件走 `PhotoViewPicker`，外链走 `openLink`）。
- **UI 页面**：
  - 首页动态 Tab 补回“任务”入口行（选主机进入）+ **主机任务页**：顶部提供商切换（GitHub / GitLab / Linear / Jira / GitHub Projects v2 表格视图）、快捷筛选与已保存筛选器、分页列表、工单/PR/MR 详情页（正文 Markdown、评论与图片附件、字段编辑、合并/状态变更）、新建工单弹层与“基于此任务创建工作区”（联动 `M7-06`）。
- **数据 / 存储**：
  - `QueryCacheStore`：`tasks.hydration@1`、`tasks.jiraStatus@1`、`tasks.list@1`、`tasks.lastList@1`（随主机移除清理）。
  - `DraftStore`：`draft:taskComment::<itemIdentity>`、`draft:taskCreate::`。
- **验收条件**：
  1. 单测覆盖 4 提供商列表/详情规范化、`default-scope-host` fail-closed 路由守卫、GitHub Projects v2 字段更新、评论/新建草稿持久化与无 `mobile.tasks.v1` 降级提示。
  2. Mock 环境下完成 4 提供商与 Projects v2 浏览、筛选、评论、创建工单及跳转新建工作区。
  3. `G-BUILD`、`G-TEST`、`G-HYGIENE`、`G-LINT`、`G-CI` 全过。
- **依赖与可独立验证结果**：前置 `M7-02`、`M7-06`（任务创建工作区联动）；可独立单测与 Mock 验收。

#### M7-11B：HM-F14b 自动化（Automations）

- **Android 行为依据**：`mobile/app/h/[hostId]/automations.tsx`（`.web.tsx`）、`mobile/src/home/tabs/{MobileHomeAutomationsTab.tsx,MobileHomeAutomationRows.tsx}`、`mobile/src/automations/*`（42 文件）。
- **桌面 RPC / 移动端 allowlist**（`execution-host`）：
  - 核心（7 个）：`automation.{list,show,create,update,delete,runNow,runs}`。
  - 编辑器清单（4 个）：`project.list`、`projectHostSetup.list`、`ssh.listTargetSummaries`、`worktree.list`。
- **权限**：无新增权限。
- **UI 页面**：
  - **首页“自动化”Tab**（替换 `HomeFrame.ets` 占位）：跨主机自动化列表、启用/停用开关、最近运行状态、FAB `+` 新建。
  - **主机自动化页**：列表、详情与运行记录列表/单次运行详情、自动化编辑器（支持工作区自动化与 Bot 自动化模式、RRULE 周期与时区选择器、未受信任项目 Setup 钩子同意确认弹层、立即运行与删除二次确认）。
- **数据 / 存储**：编辑草稿存入 `DraftStore`（`draft:automation::<executionHost|'paired'>:<automationId|'new'>`）。
- **验收条件**：
  1. 单测覆盖 RRULE 解析/人类可读标签生成、`expectedOwner` 前置校验、Setup 信任同意拦截、草稿读写与断线 `runNow`/`create`/`delete` 禁自动重放。
  2. Mock 环境下完成首页 Tab 与主机页的增删改、启停开关、立即运行与运行记录查看。
  3. `G-BUILD`、`G-TEST`、`G-HYGIENE`、`G-LINT`、`G-CI` 全过。
- **依赖与可独立验证结果**：前置 `M7-02`；可独立单测与 Mock 验收。

#### M7-11C：HM-F14c Agent 历史（Agent History）

- **Android 行为依据**：`mobile/app/h/[hostId]/agent-history/[worktreeId].tsx`（`.web.tsx`）、`mobile/src/agent-history/*`（34 文件）。
- **桌面 RPC / 移动端 allowlist**（`execution-host`）：
  - AI Vault（6 个，门控 `MOBILE_AI_VAULT_CAPABILITY`）：`aiVault.{listSessions,prepareSessionHandoffPrompt,prepareSessionResume,resolveSessionTitles,searchSessions,searchStatus}`。
  - 重启中断恢复横幅（4 个，门控 `agent-session.restart-resume.phone.v1`）：`agentSession.{restartResumable,restartContinue,restartLaunchSettled,restartResumableDismiss}`。
  - 辅助：`status.get`（识别桌面 OS/Windows Shell/WSL）、`worktree.ps`、`agent.launch`、`terminal.createAgentSession`。
- **权限**：无新增权限；剪贴板复制 Handoff 提示词。
- **UI 页面**：
  - **工作区 Agent 历史页**（从工作区/会话页进入）：`HdsNavDestination` + 搜索栏 + `LazyForEach` 虚拟化历史会话列表（支持最多 `500` 条）、恢复为结构化 Chat 或 CLI 终端动作、跨 Agent Handoff 弹层（生成并复制/发起新会话）、重启中断恢复横幅。
- **数据 / 存储**：无本地持久化（内存缓存 30 s 新鲜期）。
- **验收条件**：
  1. 单测覆盖 500 条列表映射、POSIX/Windows/WSL Shell 引用转义、Handoff 提示词组装、两项能力门控降级与重启恢复横幅状态机。
  2. Mock 环境下完成 500 条历史滚动、搜索、恢复会话、跨 Agent Handoff 与重启恢复确认。
  3. `G-BUILD`、`G-TEST`、`G-HYGIENE`、`G-LINT`、`G-CI` 全过。
- **依赖与可独立验证结果**：前置 `M7-02`、`M7-03A`；可独立单测与 Mock 验收。

#### M7-11D：HM-F14d MCP 服务器（MCP Servers）

- **Android 行为依据**：`mobile/app/h/[hostId]/mcp.tsx`（`.web.tsx`）、`mobile/src/mcp-servers/*`（20 文件）、`mobile/src/session/native-chat/mcp/*`（8 文件）。
- **桌面 RPC / 移动端 allowlist**（`execution-host`）：
  - `MOBILE_MCP_SERVER_RPC_METHODS`（22 个，门控 `mcp-servers.v1`）：`mcpServers.{list,details,add,update,remove,previewPaste,discover,move,copy,problems,cancelProblems,setAgentEnabled,setWorkspaces,setSharedProcess,signOut}`、`mcpServers.agentFiles.allow`、`mcpServers.sessions.{stale,restart}`、`mcpServers.signIn.{start,wait,finish,cancel}`。
  - 会话内（1 个，门控 `agent-session.mcp.v1`）：`agentSession.mcp`（90 s 超时）。
- **权限**：无新增权限；外部浏览器登录（`openLink`）+ 剪贴板粘贴回填 OAuth 回调与 JSON/CLI 配置导入。
- **UI 页面**：
  - **主机 MCP 服务器管理页**（从主机工作区菜单进入，携带 `executionHost`）：服务器列表与问题诊断、详情页（启用 Agent、绑定工作区、共享进程、密钥表单、登出）、添加/自定义/粘贴导入预览弹层、从其他 Agent 配置发现与移动/复制、粘贴回填式 OAuth 登录页（`signIn.wait` 60 s 长轮询与取消）、过期会话重启提示条。
  - **Chat 会话内 `/mcp` 抽屉**：查看当前会话 MCP 状态、粘贴/快速登录。
- **数据 / 存储**：无本地存储（配置与密钥均由执行主机管理，端侧表单密钥提交后立即清空内存状态、不进日志）。
- **验收条件**：
  1. 单测覆盖 22+1 个 RPC 映射、粘贴预览解析、OAuth 60 s 等待/超时/离开取消、敏感密钥不落日志与能力门控。
  2. Mock 环境下完成添加/编辑/删除/发现迁移、工作区绑定、粘贴登录与会话 `/mcp` 抽屉交互。
  3. `G-BUILD`、`G-TEST`、`G-HYGIENE`、`G-LINT`、`G-CI` 全过。
- **依赖与可独立验证结果**：前置 `M7-02`、`M7-03A`；沉淀通用粘贴式 OAuth 组件供 `M7-11F` 复用，独立验收。

#### M7-11E：HM-F14e Bots 核心（首页 Bots、Bot 对话、审批与群聊室）

- **Android 行为依据**：`mobile/src/home/tabs/MobileHomeBotsTab.tsx`、`mobile/src/home/MobileHomeBots.tsx`、`mobile/src/home/bots/*`、`mobile/app/h/[hostId]/group/[groupId].tsx`（`.web.tsx`）、`mobile/src/bots/{MobileBotPanel.tsx,MobileBotGroupRoom.tsx,MobileBotGroupChat.tsx,MobileBotGroupApprovalDock.tsx,MobileBotGroupItems.tsx,MobileBotAccessDecision.tsx,MobileBotPairedServers.tsx,BotLinkRouter.tsx,BotSessionLinkResolver.tsx,items/*}`、`mobile/src/session/native-chat/input/prompts/{MobileNativeChatWorkerApproval.tsx,MobilePairedServerAsk.tsx}`、`transcript/bot-cards/*`、`slack-mirror/*`。
- **桌面 RPC / 移动端 allowlist**（`execution-host`，核心 75 个）：
  - `bots.*` 核心（38）：`list/create/update/delete/activity/agentChoices/roster/chat.{open,reset}/chatTree/chats{,.own,.search,.seen,.unseen}/session.start/avatar.read/takeOver/kickoff.retry/sendRunAgain/offer.answer/request.outcome/suggestions.{dismiss,start}/upNext.{seen,unseen}` 等。
  - 审批与群聊（19）：`bots.access.{list,decide,redeem}`（3）、`bots.groups.{list,create,update,delete,read,send,stop,newThread,renameThread,reorder}`（10）、`bots.items.owner.{list,show,comment,status,snooze,opened}`（6）。
  - 编排与镜像（18）：`orchestration.*`（11：`partyLocation/partyOpen/workerApprovalsSubscribe/workerApprovalsUnsubscribe/approvalAnswer/workerDockRead/workerDockSubscribe/workerTerminalUserInput/workerChatTouch/workerAutoClose/workerKeepOpen`）、`pairedServerAsks.{list,decide,allowances,disallow}`（4）、`connector.slackMirror.{set,post,status}`（3）。
- **权限**：无新增权限；复用 `PhotoViewPicker`（群聊图片附件）、`M7-08` 听写、`EntryAbility` `orca://bot/` 深链解析。
- **UI 页面**：
  - **首页 Bots Tab 与动态 Tab Bots 区**（替换 `HomeFrame.ets` 占位）：跨主机 Bots 列表（离线降灰缓存）、新建 Bot 弹层、待处理审批角标。
  - **Bot Home 会话与 Bot Panel**（会话页内）：Items（Owner 收件箱/Needs-you 询问/评论/稍后提醒/状态移动）、Chats（对话树与搜索）、Files 标签，及 Chat 内 Bot 卡片与 Worker/PairedServer/Access 审批卡。
  - **多 Bot 群聊室**（`group/[groupId]`）：线程切换与重命名、`@` 提及与回复对象选择、审批停靠栏、附件与语音听写。
- **数据 / 存储**：
  - `orca.bots.chatFolds`（Preferences，沿用 Android 点分隔键名保存对话折叠态）。
  - `QueryCacheStore`：`bots.serverListing.v1|<executionHostId>` 与 `bots.homeComputer.v1`（撤销设备或移除主机时按 `forgetKeptBots` 语义立即清除）。
  - 群聊草稿复用 `DraftStore`。
- **验收条件**：
  1. 单测覆盖离线 Bot 缓存与撤销/移除清理、`orca.bots.chatFolds` 读写、`orca://bot/` 深链与 access token 解析、群聊线程与审批状态机。
  2. Mock 环境下完成首页 Bots 列表、新建 Bot、Bot Panel 3 标签、Owner Item 处理、审批决策与多 Bot 群聊室交互。
  3. `G-BUILD`、`G-TEST`、`G-HYGIENE`、`G-LINT`、`G-CI` 全过。
- **依赖与可独立验证结果**：前置 `M7-02`、`M7-03B`、`M7-08`；聚焦核心使用闭环，可独立验收。

#### M7-11F：HM-F14e Bots 扩展（设置、工具、连接器、Webhooks 与分享）

- **Android 行为依据**：`mobile/src/bots/{MobileBotSettingsTab.tsx,bot-avatar-photo.ts,connectors/*,tools/*,webhooks/*,soul-memory/*,skills/*,sharing/*}`（含 46 个连接器文件、22 个分享文件、13 个工具文件、8 个 Webhook 文件、6 个 Soul & Memory 文件）。
- **桌面 RPC / 移动端 allowlist**（`execution-host`，扩展 93 个）：
  - 记忆/整理/巡检/导入（11）：`bots.{avatar.upload,import.sources,skillProjects.scan,lookAround.{lookNow,set},tidyUp.{get,now,undo},memory.{edit,forget,history,undo}}`。
  - 工具（16）：`bots.tools.{list,details,add,update,remove,connect,context,problems,cancelProblems,finishSignIn,setHostMcpServers,signInStatus}`、`bots.tools.signIn.{start,wait,finish,cancel}`。
  - 连接器（52）：`bots.connect.{start,wait,redeem,cancel}`（4）、`bots.github.*`（4）、`bots.linear.*`（4）、`bots.slack.*`（9）、`bots.googleSetup.*`（3）、`google.*`（10）、`bots.composio.*`（18）。
  - Webhooks 与分享（24）：`webhooks.{list,card,calls,sample,secret,reveal,rotate,pause,delete}`（9）、`bots.share.{prepare,publish,review,status,stop,view}`（6）、`orcaAccount.{status,subscribe,unsubscribe,selectOrg,signOut,signIn.{start,wait,complete,cancel}}`（9）。
- **权限**：无新增静态权限；头像选择走 `PhotoViewPicker` + 原生 `@kit.ImageKit`（`PixelMap` 居中裁剪缩放为 `512×512 PNG`，源图上限 10 MB，输出满足传输帧上限）；连接器 OAuth 优先复用 `M7-10` 宿主浏览器 bare 模式，否则回退手机浏览器 + `orca://` 深链回跳或粘贴回填（复用 `M7-11D` 登录页）。
- **UI 页面**：
  - **Bot 设置全量页**：身份与头像裁剪上传、Agent/模型/权限/允许提问者/配对服务器、Soul & Memory（查看/编辑/遗忘/历史撤销）、Skills、Look-around 与 Tidy-up 计划、Tools 工具列表与登录、5 类连接器配置向导（Slack/GitHub/Linear/Google/Composio）、Webhooks（调用日志、密钥显隐/轮换/暂停/删除）与分享发布（含 `orcaAccount` 登录与组织选择）。
- **数据 / 存储**：无新增敏感本地存储（Webhook 密钥、Composio API Key 与连接器凭据均由宿主保管，端侧仅临时展示，关闭页即清除且严禁入日志）。
- **验收条件**：
  1. 单测覆盖 `512×512 PNG` 裁剪缩放参数与 10 MB 超限校验、Webhook 密钥默认掩码与不进日志守卫、5 类连接器登录三态回退（宿主浏览器 / 手机浏览器+深链 / 粘贴回填）、`orcaAccount` 登录取消与清理。
  2. Mock 环境下完成 Bot 设置编辑、头像上传模拟、Soul & Memory 历史撤销、连接器配置、Webhook 轮换与分享预览。
  3. `G-BUILD`、`G-TEST`、`G-HYGIENE`、`G-LINT`、`G-CI` 全过。
- **依赖与可独立验证结果**：前置 `M7-11E`、`M7-10`、`M7-11D`；作为 M7 最终业务切片独立验收。

## 5. 依赖关系与汇合点

```text
M7-01 (只读 DTO/SDK/Mock 核对，方案 A 已确认)
  └── M7-02 (共享传输 staged-reply/binary/capabilities + Draft/Cache + Picker/Image + Mock 底座)
        ├── [P1] M7-03A (Chat 核心) ──► M7-03B (Chat 富渲染/附件/命令)
        ├── [P1] M7-04A (Git 核心)  ──► M7-04B (Diff Review / PR)
        ├── [P1] M7-05A (文件浏览)  ──► M7-05B (多格式预览/编辑，复用 M7-03B Markdown)
        ├── [P1] M7-06  (新建工作区)
        ├── [P1] M7-07  (Quick Commands)
        │
        ├── [P2] M7-08  (语音输入，依赖 M7-03A 入口)
        ├── [P2] M7-09  (账号与用量，依赖 M7-03A /usage 入口)
        ├── [P2] M7-10  (浏览器视图，依赖 M7-02 二进制帧)
        └── [P2] M7-11A (Tasks，联动 M7-06)
                 M7-11B (Automations)
                 M7-11C (Agent History，联动 M7-03A)
                 M7-11D (MCP Servers，联动 M7-03A)
                 M7-11E (Bots 核心，联动 M7-03B / M7-08) ──► M7-11F (Bots 扩展，复用 M7-10 / M7-11D)
```

执行原则：**严格单任务串行推进**（P1 全部完成后再进入 P2；每次仅放行一个编号，不并行启动不同编号任务）。

## 6. UI 实施规范与偏差记录规则（D-009）

因设计稿批次 2、3 按要求未启动（见 [design/README.md](../design/README.md)），M7 全部新增与扩展页面统一遵守以下约束：

1. **交互与信息架构依据**：以 `../../mobile/` 对应页面与组件的真实交互、状态机、空/加载/错误态与文案语义为基准，不删减核心流程，不引入 Android 专有项（Google Play / APK 自更新 / ML Kit）。
2. **视觉令牌与组件硬约束**：
   - 颜色、字号、圆角、间距 **100% 引用 [DESIGN.md](../../DESIGN.md) 第 3 节令牌**（`$r('app.color.*')` / `$r('app.float.*')`），禁止硬编码业务色值；若确实出现令牌缺口，先提议记录再经用户确认，不得擅自新增。
   - 一级页顶栏用 `HdsNavigation`（`ADAPTIVE` + `GRADIENT_BLUR`），二级页用 `HdsNavDestination`（`IMMERSIVE`），半模态用 `bindSheet`，长按/更多菜单用 `Menu`，危险二次确认用居中 `ImmersiveDialog`；所有沉浸材质走 `MaterialUtil.supported()` 降级回实色 + `border_subtle`。
   - 所有新增用户可见文案同步写入 `entry/src/main/resources/base/element/string.json` 与 `en_US/element/string.json`，保持键集 100% 对齐并通过 `G-HYGIENE`。
3. **逐页偏差记录**：每项含 UI 产出的任务完成后，必须在本文档 §10 与 [design/README.md](../design/README.md) 第 6 节登记该页相对 Android 源码的有意鸿蒙适配或平台差异（如 HDS 组件替换、无材质降级、鸿蒙 Picker 替代、CoreSpeechKit 中文限制等）。

## 7. 交付边界、质量门禁与验证策略

- **交付边界**：
  - 不修改 `../../mobile/`、`../../src/` 与 Orca 生产服务；不新增未经用户批准的 `ohpm` 第三方依赖；不操作、不提交签名证书或密码；不私自 `git commit` / `git push`。
  - `module.json5` 新增 `ohos.permission.MICROPHONE`（仅 `M7-08`）与 `rawfile/` 新增只读前端静态资源（`M7-03B` Mermaid/KaTeX 引擎）已按 `A-M7-PLAN` 批准，须严格限制在对应任务放行后实施，且同步更新隐私与发布文档。
- **保留的强制质量门禁（每项任务交付必跑）**：
  - `G-BUILD`：`hvigorw assembleHap --mode module -p product=default --no-daemon`（exit 0，零新增 ArkTS 警告）
  - `G-TEST`：`hvigorw test` + `node tools/assert-test-result.mjs`（Failure=0、Error=0；每项新模块须配套新增本地单测）
  - `G-HYGIENE`：`node tools/compare-design-tokens.mjs` + `node tools/check-ci-hygiene.mjs`（令牌一致、中英键对齐、UTF-8 无 BOM、SVG 纯 ASCII、零敏感文件）
  - `G-LINT`：DevEco Studio 26.2 CLI 全量扫描 `entry/src/main/ets`、`ohosTest`、`test`（0 defects）
  - `G-CI`：推送后 GitHub Actions `lint-and-hygiene` 与 `harmony-test-and-build` 全绿
- **M7 期间暂缓的验证项（D-009）**：
  - 物理鸿蒙真机冒烟（含真机麦克风、相机、通知槽位）、真实 Orca 桌面联调（含真实 Git/GitHub/Linear/Jira/Slack/Composio 账号）与 AGC 上传分发。
  - **严禁以模拟器或 Mock 冒充真机/真实桌面通过**；凡依赖真实桌面或真机的场景，必须在每项交付中显式列在“未完成或未验证项”并归档至待恢复 M6-03 前集中复测清单。

## 8. 风险、技术约束与已确认决策

| 编号 | 风险 / 事项 | 已核实事实与影响 | 已采纳方案（2026-12-07） | 确认状态 |
| --- | --- | --- | --- | --- |
| 1 | `M7-01` 定位（规划代理已审计 vs 执行代理核对） | 本计划已基于 `mobile/` 与桌面路由完成全量 P1/P2 方法、页面、权限与存储核查；外部执行 agent 不负责写计划/定契约 | **采纳方案 A**：保留 `M7-01` 仅作只读 DTO/SDK/Mock 缺口核查表，不写计划、不自定契约、不改代码 | 已确认（用户 2026-12-07） |
| 2 | `HM-F07` 语音端侧识别平台差异 | Android 使用 Google ML Kit GenAI / Android SpeechRecognizer；API 26 `@kit.CoreSpeechKit` 仅支持 `zh-CN` 离线且上限 60 s | 主路径采用 **桌面 RPC 流式转写**（`speech.dictation.*`，覆盖多语言与所有桌面模型）；中文场景可选接入 `CoreSpeechKit` 并在失败时自动用内存 PCM 回放桌面 | 已确认（用户 2026-12-07） |
| 3 | `M7-03B` 富渲染引擎资产（Mermaid / KaTeX / 代码高亮） | Android 使用打包好的 `mermaid-page-engine`、`katex` 与 `lowlight`；ArkTS 原生无等价轻量公式/流程图渲染器 | 沿用 M2 xterm.js 方案，允许将只读轻量前端资产打包进 `entry/src/main/resources/rawfile/` 供 ArkWeb 离线沙箱渲染，不引入外部网络请求与未经批准的 ohpm 包 | 已确认（用户 2026-12-07） |
| 4 | `M7-08` 新增 `ohos.permission.MICROPHONE` | 当前工程仅 3 静态权限（`INTERNET`/`GET_NETWORK_INFO`/`CAMERA`）；语音采集必须申请麦克风权限 | 在 `M7-08` 放行并实施时新增 `ohos.permission.MICROPHONE`（`when: inuse`），并同步更新 `隐私与权限声明.md` 与 `发布清单.md` §7 | 已确认（用户 2026-12-07） |
| 5 | `M7-11E/F` Bots 规模极大（311 文件 / 168 RPC） | Bots 含 5 类第三方连接器、Composio、Webhooks 与分享发布，工作量接近整个 P1 之和 | 按高/低频拆为 `M7-11E`（核心列表/会话/审批/群聊）与 `M7-11F`（设置/5 连接器/Webhooks/分享）；按顺序串行执行，完成 `M7-11E` 后再评估 `M7-11F` 推进节奏 | 已确认（用户 2026-12-07） |
| 6 | M7 期间无真实桌面与真机验证 | 暂缓真实桌面/真机可加速功能落地，但存在与真实桌面细微 schema 偏差累积的风险 | 每项以 `src/shared/rpc-contract/` 严格校验单测 + 扩展 Mock 夹具 + 模拟器自检兜底；M7 结束后恢复 M6-03 前安排一轮真实桌面集中联调 | 已按 D-009 接受 |

## 9. 批准记录与首项执行说明

| 批准标识 | 内容与范围 | 依据和时间 | 限制 | 影响任务 |
| --- | --- | --- | --- | --- |
| A-M7-SCOPE | 暂停 M6-03（保留产物、未签收），转向 M7（P1 5 组 + P2 4 组），采用 Android 页面 + HDS 令牌与保留自动化门禁/暂缓真机真实桌面策略 | 用户 2026-12-07 指示（记入 `D-009`） | 仅授权规划与更新范围/状态文档；不等于放行实施 | 全 M7（规划层） |
| A-M7-PLAN | 审阅通过本计划 `PLAN-M7.md` v0.2 并采纳第 8 节全部 5 项建议决策（`M7-01` 方案 A、语音桌面主路径、富渲染 `rawfile/`、M7-08 新增 `MICROPHONE`、Bots 分 `M7-11E/F`） | 用户 2026-12-07 回复“决策使用你建议的即可” | **批准计划与决策不等于自动放行任务；`M7-01` 及后续全部任务仍待用户明确放行** | M7-01 至 M7-11F（规划层） |
| A-M7-01-RELEASE | 放行 `M7-01`（只读 DTO/SDK/Mock 缺口核查） | 用户 2026-12-07 回复“M7任务已经全部写好，执行任务” | 仅 M7-01；不写计划、不改业务代码/工程配置；M7-02 及后续未放行 | M7-01 |
| A-M7-01-ACCEPT | 验收 M7-01 只读审计结论 | 用户 2026-12-07 回复“按建议来，修正后放行 M7-02” | M7-01 审计结论通过；M7-02 仍待计划修正后放行 | M7-01 / M7-02 |
| A-M7-02-RELEASE | 放行 `M7-02`（共享传输、存储、平台封装与 `FakeRpcRouter` 底座） | 用户 2026-12-07 回复“修正完成，放行 M7-02” | 仅 M7-02；M7-03 及后续未放行 | M7-02 |
| A-M7-02-ACCEPT | 验收 M7-02 共享底座 | 用户 2026-12-07 回复“验收 M7-02，提交推送，放行 M7-03A” | M7-02 验收；`G-CI` 随提交推送验证 | M7-02 / M7-03A |
| A-M7-03A-RELEASE | 放行 `M7-03A`（Chat UI 核心） | 同上 | 仅 M7-03A；M7-03B 及后续未放行 | M7-03A |

### M7-01 精确执行说明（已于 2026-12-07 验收，留档）

- **目标**：严格以只读方式核对 M7 共享底座（`M7-02`）与 P1 5 组所需的关键 RPC 请求/响应 DTO 字段、本地 API 26 SDK 编译桩可用性与 Mock 夹具缺口，形成执行前证据表。
- **红线**：**不编写计划、不自定契约、不改动范围、不修改任何业务源码与工程配置**；如发现本计划未覆盖的协议歧义或 SDK 缺口，记录并停下回报规划 agent/用户。
- **产出**：在本文档 §10 新增 `M7-01` 核查结果行与核查明细（已完成，见 §10.3）。

### M7-02 精确执行说明（已于 2026-12-07 放行并完成，留档）

- **目标**：补齐 M7 P1/P2 全部业务共用的传输、存储、系统平台工具与本仓库可编程测试路由底座，零回归既有 M0–M6 功能。
- **交付范围**：
  1. **能力通告**：在连接鉴权成功及 `LogicalRpcClient` 路径迁移/重连后调用 `runtime.clientCapabilities.update`（params `{ clientCapabilities: string[] }`，首期含 `rpc.staged-reply.v1`、`terminal.quick-commands.long-prompts.v1`、`terminal.quick-commands.large-lists.v1`）；旧宿主返回 `method_not_found` 时静默忽略；**保持 v2 令牌 `e2ee_auth` 严格四键不变**。
  2. **Staged Reply**：`rpc-envelope.ets` 解析 `error.data`（保留对象字段以读 `{ replyId, length }`），在 RPC 调用层实现 `reply_staged` → 循环调用 `rpc.readStagedReply { replyId, offset }`（1 MiB 字符片、共享超时预算、32 MiB 硬上限 fail-closed）。
  3. **入站二进制帧分发**：在 `RpcClientContract`、`DirectRpcClient`、`RelayRpcClient`、`LogicalRpcClient` 补齐 `onBinaryFrame` 注册/注销与代际守卫，打通 `DirectRpcClient.binary()` 空桩。
  4. **存储与主机清理**：新增 `DraftStore`（`orca:draft.v1.*`）与 `QueryCacheStore`（`orca:cache.v1.*`，版本号+禁止敏感值），并接入 `HostRemoval.ets` 移除主机清理链路。
  5. **平台适配封装**：新增 `core/platform/` 轻封装（`PhotoViewPicker`、`DocumentViewPicker`、`fileIo` 分块读、`ImageSource`/`ImagePacker` 缩放与正方形裁剪、系统剪贴板与外部链接安全打开），不新增任何 `module.json5` 权限或 ohpm 依赖。
  6. **测试路由底座**：保留 `MockServerFixture.ets` 10 行常量且**绝不修改 `../../mobile/`**；在本仓库新建 `entry/src/main/ets/core/transport/testing/FakeRpcRouter.ets`（实现 `RpcClientContract`，支持按方法/领域注册 handler、staged reply 与二进制帧推送模拟）并配套完整本地单测。
- **必跑验证**：`HM-TOKENS`、`HM-HYGIENE`、`HM-TEST`（新增单测 + 既有 170 项全绿）、`HM-BUILD`（Debug 未签名构建 exit 0）、DevEco 26.2 CLI `G-LINT`（0 defects）。
- **交付红线**：不改 `../../mobile/`、`../../src/`；不改 `module.json5` 权限；不加 ohpm 依赖；不提前实现 M7-03A+ 业务页面；不擅自 commit/push。

## 10. 审查、质量门禁与偏差记录表

### 10.1 任务执行与门禁记录

| 任务 | 产物与范围 | 自查 / 独立审查 | 发现与严重性 | 修复与证据 | 轮次 | 用户需确认 | 状态 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| M7-01 | 只读 DTO/SDK/Mock 核查报告（见 §10.3） | 自查（只读证据） | 4 项计划描述差异；无主仓 allowlist/SDK 阻断缺口 | 见 §10.3；全部差异已于 2026-12-07 修正至 PLAN-M7 v0.3；未改业务代码 | 1 | 已验收；全部差异修正完毕 | 已验收（2026-12-07） |
| M7-02 | 共享传输/存储/平台封装与 `FakeRpcRouter` 底座（见 §4/§9） | 自查（单测、构建、Lint、卫生/令牌） | 无阻断；`rpc-staged-reply` 1 处 await-thenable 已修复并复扫 0 | 单测 185/185、G-BUILD exit 0、G-LINT main/test 0、HYGIENE 500/352、TOKENS/DIFF 0 | 1 | 已验收；G-CI 通过（Run 47842660904） | 已验收（2026-12-07） |
| M7-03A | Chat UI 核心（见 §4） | — | — | — | 0 | 已放行 | 进行中 |

### 10.2 M7 逐页 UI 偏差记录（D-009）

> 每完成一项含 UI 改动的 M7 任务，须在此表及 [design/README.md](../design/README.md) 第 6 节登记相对 Android 源码的鸿蒙适配偏差。

| 任务 | 页面 | Android 参照源文件 | 鸿蒙适配表现与令牌依据 | 偏差原因 | 批准状态 |
| --- | --- | --- | --- | --- | --- |
| 待实施 | — | — | — | — | — |

### 10.3 M7-01 只读 DTO/SDK/Mock 核查明细（2026-12-07）

> **结论**：M7-01 完成（只读）。未发现主仓 allowlist 或 API 26 SDK 的阻断缺口；`rpc.readStagedReply` 由桌面在移动 allowlist 检查之前专门应答，无需改主仓。发现 4 项计划描述差异，其中 M7-02 的 Mock 目标与 M7-04A 的 upstream 回退方法建议先由规划 agent 修正，再放行 M7-02。未修改任何业务代码或工程配置。

#### A. RPC 契约与 allowlist

| 核查项 | 结果 | 证据 |
| --- | --- | --- |
| `rpc.readStagedReply` 参数/返回 | 参数 `{ replyId: string, offset: int >= 0 }`；单次返回 `{ text: string }`；`reply_staged` 错误 data 为 `{ replyId, length }`；桌面上限 `64 MiB`，手机端 `32 MiB` 字符，分片 `1 MiB` 字符，分片共享单次超时预算 | `src/shared/remote-runtime/rpc/runtime-rpc-staged-reply.ts:12-38`、`src/shared/remote-runtime/requests/runtime-rpc-staged-reply-read.ts:20-72`、`mobile/src/transport/rpc/rpc-staged-reply-read.ts:12-54` |
| `rpc.readStagedReply` 准入 | **无 allowlist 缺口**：`runtime-rpc-websocket-dispatch.ts` 先调用 `stagedReplies.answerRead`（约 174 行），再在约 180 行检查移动 allowlist；该方法由 staged reply custody 专门应答，不需要加入 `MOBILE_RPC_METHOD_ROUTES` | `src/main/runtime/rpc/server/runtime-rpc-websocket-dispatch.ts:174,180`、`runtime-rpc-staged-replies.ts:85-104` |
| `e2ee_auth.clientCapabilities` 编码 | 共享握手已支持 `options.clientCapabilities`，写入 `e2ee_auth` 的 `clientCapabilities: string[]`；手机现有 `MOBILE_RUNTIME_CLIENT_CAPABILITIES` 已含 `rpc.staged-reply.v1`，并另有 `runtime.clientCapabilities.update` 通道。M7-02 可二选一或两者并用；计划中的“e2ee_auth 协商”可行，但应明确优先复用现有 update 通道 | `src/shared/remote-runtime/e2ee/paired-e2ee-client-handshake.ts:63,136-138,196-214`、`mobile/src/transport/connection/mobile-runtime-client-capabilities.ts:34-108` |
| allowlist 方法规模与计划覆盖 | 源码 `MOBILE_RPC_METHOD_ALLOWLIST` 共 **592** 个路由方法；计划 §4 抽取出 **111** 个方法/组前缀。除下述 `git.status.upstreamStatus` 外，未发现计划中具体的 P1/P2 方法不在 allowlist；计划使用 `agentSession.*`/`bots.*` 等组前缀，源码均有对应展开。`agentSession.hold`/`release` 是兼容 no-op，计划未列，无影响 | `src/main/runtime/rpc/server/runtime-rpc-mobile-method-routing.ts:14-319`、`runtime-rpc-mobile-agent-session-methods.ts`、其余 7 个 domain 文件 |
| 路由域 | `execution-host` / `paired-desktop` / `default-scope-host` 三域与计划 §2/§4 一致；`default-scope-host` 的账号 setup 有 fail-closed 约束 | `runtime-rpc-mobile-method-routing.ts:10-12,315-319`、`runtime-rpc-mobile-tracker-methods.ts` |
| 帧/内存上限 | 单帧响应 `4 MiB`、入站密文 `1 MiB`、二进制帧 `8 MiB`、单次文件写入 `720 KiB`；与计划 §2 一致 | `src/shared/remote-runtime/remote-runtime-memory-limits.ts`（计划已引） |
| **差异：`git.status.upstreamStatus`** | 计划 M7-04A 写“`git.upstreamStatus`（不可用时回退 `git.status.upstreamStatus`）”；allowlist 只有 `git.upstreamStatus`，没有 `git.status.upstreamStatus`。Android 源码使用 `status?.upstreamStatus` 字段与 `git.upstreamStatus`，未发现独立回退方法。**建议 M7-04A 改为 `git.upstreamStatus` 或 `git.status` 的 `upstreamStatus` 字段，由规划 agent 修正。** | `runtime-rpc-mobile-method-routing.ts:158`、`mobile/src/source-control/workflows/mobile-source-control-primary-action.ts:102,228`、`mobile/scripts/mock-server-git-state.ts:80` |

#### B. API 26 SDK 签名

| API | 核查结果 | 证据 |
| --- | --- | --- |
| AudioCapturer | `createAudioCapturer(options: AudioCapturerOptions): Promise<AudioCapturer>`；`AudioSamplingRate.SAMPLE_RATE_16000 = 16000`；`SourceType.SOURCE_TYPE_VOICE_COMMUNICATION = 7`；`AudioCapturerOptions` 存在 | `sdk/default/openharmony/ets/api/@ohos.multimedia.audio.d.ts:139-154,1042-1074,6986,7107` |
| PhotoViewPicker | `class PhotoViewPicker`、`select(option?: PhotoSelectOptions): Promise<PhotoSelectResult>`；无需相册静态权限 | `sdk/default/openharmony/ets/api/@ohos.file.photoAccessHelper.d.ts:4443-4528` |
| DocumentViewPicker | `class DocumentViewPicker`、`select(option?: DocumentSelectOptions): Promise<Array<string>>`；无需广域存储静态权限 | `sdk/default/openharmony/ets/api/@ohos.file.picker.d.ts:628-706` |
| ImagePacker | `function createImagePacker(): ImagePacker`；`packToData(source, options): Promise<ArrayBuffer>`；`PackingOption` 存在 | `sdk/default/openharmony/ets/api/@ohos.multimedia.image.d.ts:4374,12854` |
| CoreSpeechKit | `createEngine()`、`startListening()`；支持语言仅 `["zh-CN"]`；注释明确最大音频长度 `60,000 ms`。计划“桌面 RPC 流式转写为主、端侧中文可选”成立 | `sdk/default/hms/ets/api/@hms.ai.speechRecognizer.d.ts:22-114` |
| 权限 | 当前 `module.json5` 3 静态权限；P1/P2 仅 M7-08 需新增 `ohos.permission.MICROPHONE`（`when: inuse`）；Picker/ArkWeb/ShareKit 无需新增静态权限 | `entry/src/main/module.json5`、计划 §4 M7-08 |
| ArkWeb / ShareKit | 计划用于 M7-03B/05B/11F；本次 M7-01 未做签名级复核，留对应任务实施前按 `@kit.ArkWeb`/`@kit.ShareKit` 再核对；不构成当前阻断 | 计划 §4 |

#### C. Mock 覆盖与缺口

| 核查项 | 结果 | 证据 |
| --- | --- | --- |
| 主 mock 入口 | 主 switch 17 个方法，并注册 7 个领域 handler；不是“仅 17 个、缺 git”。已覆盖：`git.status/upstreamStatus/stage/bulkStage/unstage/bulkUnstage/discard/commit/fetch/pull/diff/push`、`accounts.list/select*/consumeCodexResetCredit/subscribe/unsubscribe`、`files.list/readDir/read/readPreview`、`nativeChat.*`、`clipboard.*`、`session.tabs.*`、`terminal.list/subscribe/send`、`status.get`、`worktree.ps`、`settings.*QuickCommands`、`ui.get/set`、`repo.list/hooks`、`preflight.*`、`ssh.*` | `mobile/scripts/mock-server-rpc-handlers.ts:127-240`、`mock-server-git-state.ts:58-155`、`mock-server-account-rpc.ts:21-71`、`mock-server-file-preview-data.ts:49-91`、`mock-server-native-chat-scenario.ts:186-303` |
| 实际缺口 | `agentSession.*`（除 `subscribeStatus`）、`agentSessionAttachment.*`、`github.*`、`gitlab.*`、`hostedReview.*`、`speech.*`、`browser.*`、`automation.*`、`aiVault.*`（除 `listSessions`）、`mcpServers.*`、`bots.*`、`orcaAccount.*`、`webhooks.*`、`google.*`、`linear/jira`、`worktree.create`（主 mock 未见）、`files` 变更/搜索/上传/stat、`accounts` 登录/重命名/antigravity/stats、`settings.mutateNativeChatSessionOptions` | 上列源码逐项对照 |
| **差异：本地 MockServerFixture** | `entry/src/main/ets/core/transport/testing/MockServerFixture.ets` 仅 10 行常量（endpoint、测试公钥、固定 token），**不是 handler 注册表**。计划 M7-02 写“扩展 MockServerFixture 为可注册领域 handler”目标不准确；应扩展 `mobile/scripts/mock-server-rpc-handlers.ts` 的领域 handler/路由注册，或另建测试路由注册表。建议规划 agent 修正 M7-02 描述 | `entry/src/main/ets/core/transport/testing/MockServerFixture.ets:1-10` |

#### D. UI、存储与权限

| 核查项 | 结果 | 证据 |
| --- | --- | --- |
| 首页底栏 | 5 Tab 中存在 `bots`、`usage`、`automations` 占位 | `entry/src/main/ets/features/home/HomeFrame.ets:81-84` |
| 设置页入口 | `settings_voice`、`settings_chat`、`settings_browser` 三行存在并指向后续版本提示 | `entry/src/main/ets/features/settings/SettingsPage.ets:183-203` |
| 会话页 | 当前只有终端视图，没有 Chat/浏览器标签；计划 M7-03A/10 需扩展 | `entry/src/main/ets/features/terminal/SessionPage.ets`（本次检索未见 chat 标签） |
| **差异：新建工作区入口** | `HostWorkspacesPage.ets` 中未找到“新建工作区”底部按钮/FAB；计划 M7-06 的“主机工作区页底部新建按钮（替换占位）”需在实现前定位或新增入口 | `entry/src/main/ets/features/hosts/HostWorkspacesPage.ets`（检索未见新建入口） |
| 存储键 | 现有 `orca:` 键（appearance/uiLanguage/usagePercentageDisplay/terminal*/connectionLog/relay* 等）；计划新增 `orca:defaultSessionView`、`orca:newAgentSurface`、`orca:nativeChatText`、`orca:nativeChatTabs`、`orca:dictationEngine`、`orca:terminalLinkOpenMode`、`orca:draft.v1.*`、`orca:cache.v1.*`、`orca.bots.chatFolds`（保留 Android 点分隔键）。未发现冲突；无 RDB；`HostRemoval`/`HostEditPage` 需扩展清理 | `docs/数据库设计.md` 第 3 节、计划 §4 |
| 权限 | 除 M7-08 `MICROPHONE` 外无新增静态权限；系统 Picker/ArkWeb/ShareKit 均不需要 | `entry/src/main/module.json5`、SDK d.ts |

#### E. 差异清单与建议

| # | 差异 | 影响 | 建议 |
| --- | --- | --- | --- |
| 1 | M7-02 的 Mock 目标写成 `MockServerFixture.ets`，实际为 10 行常量；mock 领域 handler 在 `mobile/scripts/mock-server-*` | M7-02 若照计划实施会改错文件 | 规划 agent 修正 M7-02 的 Mock 扩展目标与缺口清单 |
| 2 | M7-04A 的 `git.status.upstreamStatus` 不在 allowlist；源码只有 `git.upstreamStatus`/`git.status.upstreamStatus` 字段 | M7-04A 上游状态降级可能调用不存在的方法 | 规划 agent 修正为 `git.upstreamStatus` 或 `git.status` 字段 |
| 3 | M7-06 计划中的 `HostWorkspacesPage` 新建入口未在源码找到 | 入口落点需确认 | 规划 agent/实现时定位首页 FAB 或新增底部按钮 |
| 4 | 计划 §2 写 mock “仅 17 个、缺 git.*” 与源码不符；实际 git/accounts/files/nativeChat/session tabs 已部分覆盖 | Mock 缺口清单偏大/偏错 | 按 §10.3-C 更新缺口清单 |
| 5 | `e2ee_auth` 与 `runtime.clientCapabilities.update` 两种能力通告路径并存 | M7-02 需明确优先路径 | 建议优先复用现有 update 通道；如走握手，按共享握手字段实现 |
| 6 | `agentSession.hold`/`release` 为兼容 no-op，计划未列 | 无功能影响 | 保持现状，不纳入任务 |

> **规划 agent 复核与闭环注记（2026-12-07，PLAN-M7 v0.3）**：
> 上表全部 1–5 项差异已完成源码二次复核并修正落盘：
> - **#1 & #4（Mock 边界与缺口）**：严守 `CLAUDE.md` §5 红线，**不得修改仓库外只读目录 `../../mobile/scripts/mock-server-*`**；`MockServerFixture.ets` 保留为 10 行固定常量；`M7-02` 改为在本仓库新建可编程 `FakeRpcRouter.ets`（及后续按需在 `tools/` 独立建脚本）。另二次核实 `mock-server-rpc-handlers.ts:246-277` 已包含 `worktree.create`/`worktree.activate`/`files.open`/`files.openDiff`，已同步修正 §2 实际覆盖与缺口清单。
> - **#2（`git.upstreamStatus`）**：已修正 M7-04A 为“优先 `git.upstreamStatus`，旧宿主回退读取 `git.status` 响应中的 `upstreamStatus` 字段”。
> - **#3（M7-06 新建入口）**：二次核实源码确认**两处占位入口均已存在**——首页 FAB `+`（`HomeFrame.ets:774-792`，`m3_004`）与主机工作区页底部 `+` 按钮（`HostWorkspacesPage.ets:349-360`，`hosts_new_workspace_later`），均已精确写入 M7-06。
> - **#5（能力通告优先路径）**：二次核实 `paired-e2ee-client-handshake.ts:195-200`（v2 令牌 `e2ee_auth` 须保持严格四键兼容全部 Direct/Relay 宿主），已明确 `M7-02` 统一优先走鉴权后的 `runtime.clientCapabilities.update`（且迁移/重连后重报）。

#### F. 只读验证

- `git status --short`：仅 `CLAUDE.md`、`docs/PLAN-ROADMAP.md`、`docs/PRD.md`、`docs/decisions.md`、`docs/design/README.md`、`docs/plans/PLAN-M6.md` 与 `docs/plans/PLAN-M7.md` 有改动；未修改 `entry/src`、`AppScope`、`module.json5`、`build-profile.json5` 等业务/工程文件。
- `node tools/check-ci-hygiene.mjs`：exit 0（本次核查后复跑）。
- 本核查未运行构建/单测（只读任务）；`G-BUILD/G-TEST/G-LINT/G-CI` 由 M7-02 及后续任务在各自交付中执行。

## 11. 恢复入口与账本

### 下次会话先读

- 当前里程碑：**M7（全量功能对等，P1 + P2）实施中**；`PLAN-M7.md` v0.3 已按 `M7-01` 审计结论完成全部差异修正，并同步 [PLAN-ROADMAP.md](../PLAN-ROADMAP.md) 与 [CLAUDE.md](../../CLAUDE.md)。
- 前序基线：代码与 M6-03 发布准备基线提交 `c7e1ab0`（CI Run `#47745849909` 全绿）；M6-03 已按 `D-009` 暂停且未签收，所有签名与发布准备产物完整保留。
- 当前放行状态：**`M7-01` 已验收（`A-M7-01-ACCEPT`）；`M7-02` 已验收（`A-M7-02-ACCEPT`）；`M7-03A` 已放行并执行中；`M7-03B` 及后续未放行**。
- 待用户处理：M7-02 验收与提交推送已按用户 2026-12-07 指示执行；M7-03A 执行中，待用户审阅交付。

| 时间 | 任务与状态变化 | 文件 / 交接产物 | 验证与证据 | 亲测状态与用户反馈 | 候选下一任务 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-07 | 建立 `PLAN-M7.md` v0.1 草案并同步 6 份范围/状态文档；基线 `c7e1ab0` | 本文件；[decisions.md](../decisions.md) `D-009`、[PRD.md](../PRD.md)、[PLAN-ROADMAP.md](../PLAN-ROADMAP.md)、[design/README.md](../design/README.md)、[PLAN-M6.md](PLAN-M6.md)、[CLAUDE.md](../../CLAUDE.md) | 基于 `../../mobile/`、`../../src/main/runtime/rpc/server/runtime-rpc-mobile-*.ts` 与 API 26 SDK 只读核实；未修改业务代码与工程配置 | 待用户审阅计划与确认第 8 节事项 | M7-01（未放行，或跳过直放 M7-02） |
| 2026-12-07 | 确认 `PLAN-M7.md` v0.2 与第 8 节全部 5 项建议决策（`A-M7-PLAN`） | 本文件；[decisions.md](../decisions.md) `D-009`、[PLAN-ROADMAP.md](../PLAN-ROADMAP.md)、[PLAN-M6.md](PLAN-M6.md)、[CLAUDE.md](../../CLAUDE.md) | 用户回复“决策使用你建议的即可”；同步定稿 `M7-01` 方案 A、语音桌面主路径、富渲染 `rawfile/`、M7-08 `MICROPHONE` 与 Bots 分阶段 | 计划与 5 项决策已确认；等待明确放行 `M7-01` | M7-01（未放行） |
| 2026-12-07 | 执行 `M7-01` 只读 DTO/SDK/Mock 核查；报告见 §10.3 | 本文件 §10.3 | allowlist 592 方法、`rpc.readStagedReply` 专门准入、`e2ee_auth`/update 能力通道、5 类 SDK 签名、mock 实际覆盖与 4 项计划差异；`node tools/check-ci-hygiene.mjs` exit 0；未改业务代码/工程配置 | 用户 2026-12-07 按建议确认；M7-01 未亲测（只读审计） | M7-02（未放行，待规划 agent 修正差异） |
| 2026-12-07 | 按 `M7-01` §10.3-E 完成全部计划修正（`PLAN-M7.md` v0.3）并补充 `M7-02` 精确执行说明 | 本文件；[PLAN-ROADMAP.md](../PLAN-ROADMAP.md)、[CLAUDE.md](../../CLAUDE.md) | 二次核实 `paired-e2ee-client-handshake.ts`、`mock-server-rpc-handlers.ts:246-277`、`HostWorkspacesPage.ets:349-360`、`HomeFrame.ets:774-792`；明确不改 `../../mobile/`、新建 `FakeRpcRouter.ets` 与优先 `runtime.clientCapabilities.update`；门禁卫生复核通过 | 待用户明确放行 `M7-02` | M7-02（未放行，已修正就绪） |
| 2026-12-07 | M7-02 完成：能力通告、staged reply、二进制帧、Draft/QueryCache、平台封装、FakeRpcRouter 与单测 | `entry/src/main/ets/core/transport/*`、`core/store/*`、`core/platform/*`、`HostConnectionManager.ets`、`HostRemoval.ets`、`entry/src/test/*` | 单测 185/185；G-BUILD exit 0；G-LINT main/test 0；HYGIENE 500/352；TOKENS/DIFF 0；修 1 处 await-thenable | 用户 2026-12-07 验收；未亲测；G-CI 通过（Run 47842660904） | M7-03A（进行中） |
| 2026-12-07 | 用户验收 M7-02；提交推送 M7 规划文档与 M7-02 代码；放行 M7-03A | 本文件；M7-02 代码/测试 | 本地门禁已全绿；G-CI 通过（Run 47842660904） | 用户 2026-12-07 验收；M7-02 未亲测（共享底座） | M7-03A（进行中） |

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

完成条件：M7-01（如执行）与 M7-02 至 M7-11F 按 P1 → P2 全部完成验收；每项均通过 `G-BUILD`/`G-TEST`/`G-HYGIENE`/`G-LINT`/`G-CI` 且逐页 UI 偏差归档完毕；所有暂缓的真实桌面与真机复测项清单汇总交接至 M6-03 恢复收口。

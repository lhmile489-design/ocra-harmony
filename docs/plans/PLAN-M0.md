# M0 实施计划：基础工程与安全连接内核

> 状态：v0.1，用户 2026-12-02 同意按本计划推进并改由外部 agent 执行（批准 A-M0-PLAN）；M0-01 至 M0-06 已全部验收，M0 于 2026-12-04 完成；M1 未获准实施。
> 计划版本 v0.1，整理日期 2026-12-01；负责人：用户（审批与放行）；外部执行 agent（执行，按用户转交的提示词）；主会话 agent（编写提示词、复核交付）。
> 全项目路线与当前计划入口：[PLAN-ROADMAP.md](../PLAN-ROADMAP.md)。本文件只细化 M0，不另抄总路线。
> 被迁移代码 `../../mobile/`、orca 主仓与 `../spikes/risk-probe/` 只读；本目录为 Git 仓库（基线 `cecdf92`，见第 11 节）。

## 1. 目标、范围与授权

- 目标：建立正式鸿蒙工程的骨架和质量门禁，交付经测试的三项内核能力，供 M1 直接使用：
  - CAP-CRYPTO：与现网协议逐字节兼容的加密（legacy NaCl box 与 v2）。
  - CAP-STORE：主机记录、凭据、v2 锁定标记、偏好的端侧存储。
  - CAP-TRANSPORT：WebSocket RPC 客户端（握手、鉴权、请求响应、协议版本检查）。
- 关联需求：HM-F01、HM-F02 的技术前提（PRD 第 4 节），技术设计第 9 节 CAP-CRYPTO / CAP-STORE / CAP-TRANSPORT。
- 可观察结果：命令行构建、检查、测试可复现；向量测试全绿；设备测试连 Mock Server 完成握手与 RPC。
- 不包含：任何业务页面（配对、主机列表、终端等属于 M1、M2）、Relay 路径（M4）、推送（M5）、签名与发布（M6）、页面包壳。
- 用户已确认：RV-01 验收、开始规划（2026-12-01）。路线和本计划尚未确认，见第 8 节。

## 2. 前置资料与现状

| 输入 | 版本或实际情况 | 待解决缺口 | 是否阻断 |
| --- | --- | --- | --- |
| PRODUCT / PRD | 首期范围已定（D-002）；流程与规则为草案 | M0 不涉及业务规则；M1-01 再细化 | 否 |
| 设计稿 / DESIGN | DESIGN v0.1 令牌已定；批次 1 设计稿用户 2026-12-02 审核通过，此后页面开发须严格按稿（DESIGN.md 第 10.3 节） | M0 不做页面；设计稿提出的 5 组令牌缺口已于 2026-12-02 补入 DESIGN.md 第 3 节 | 否 |
| 技术方案 | 路线 C 已定；网络、加密、存储、状态管理未选 | M0-01 补齐 | 阻断 M0-03 起 |
| 协议对照 / 端侧存储 | API.md、数据库设计只整理了来源 | M0-02 补齐 | 阻断 M0-03 起 |
| 现有工程 | DevEco 空模板，配置未改（`AppScope/app.json5` 等修改时间 2026-12-01 13:45）；2026-12-01 22:52 有一次 DevEco 同步，生成了 `oh_modules/`、`oh-package-lock.json5`、`.hvigor/`、`.idea/` | 来源未知，M0-03 开工时确认是否保留 | 否 |
| 运行环境 | DevEco Studio api26.1（`D:\Program Files\Huawei\api26.1\DevEco Studio\`）；模拟器 Mate 90 Pro（HarmonyOS 7.0.0，API 26）；本机 Node 25.4.0（仓库要求 24）；本机 6768 被真实 Orca 桌面占用 | 命令行 hvigor / ohpm 路径未记录；Mock Server 需用 `PORT=6769` | 否，M0-03 记录 |
| Spike 参考 | `../spikes/risk-probe/`：`Nacl.ets`（873 行）、WebSocket 与终端测试页、`evidence/vectors.json` | 只作参考；正式代码重写或复制后必须复核 | 否 |
| Skills | `.claude/skills/` 26 个目录，未审核 | M0-01 标出 M0 实际使用的技能 | 否 |

## 3. 路线基线与阶段依赖

- 路线版本：[PLAN-ROADMAP.md](../PLAN-ROADMAP.md) v0.1 草案，待确认。
- 前序：无前序里程碑。直接依赖 RV-01 验收结论，见[技术设计.md](../技术设计.md)第 7 节。
- 交给 M1 的产物（交接时以实际结果替换）：
  - CAP-CRYPTO / CAP-STORE / CAP-TRANSPORT 的模块路径与公开接口；
  - README 第 6 节中已验证的 HM-BUILD、HM-LINT、HM-TEST、ORCA-MOCK 命令；
  - 技术设计第 10 节中已接入并自验证的门禁；
  - 令牌资源文件。

RV-01 带入 M0 的缺口：

| 缺口 | 落在哪个任务 |
| --- | --- |
| ArkTS 侧跑 v2 向量与 v2 framing | M0-04 |
| 复核 poly1305 | M0-04 |
| v2 二进制帧与压缩帧 | M0-01 决定首期不声明压缩，M0-06 不实现压缩帧；v2 framing 的二进制帧能力已实现并单测，业务二进制帧与压缩留 M2/后续里程碑 |
| 终端深色主题背景、长按复制 | M2-02（不属于 M0） |

## 4. 当前任务清单

| 编号 | 目标与需求来源 | 修改模块 / 文件范围 | 前置依赖 | 执行角色 | 产物 | 验证与完成条件 | 状态 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| M0-01 | 技术方案细化（技术设计第 2.2、3、4、10 节） | `docs/技术设计.md`；按需 `docs/decisions.md`、`CLAUDE.md` 第 6 节 Skills 表 | 路线与本计划获批 | 外部执行 agent | 选型结论、模块与目录约定、门禁阈值 | 每项选型有官方来源与版本；用户确认 | 已验收（2026-12-02，5 项决策按建议采纳） |
| M0-02 | 协议对照与端侧存储（M0 范围） | `docs/API.md`、`docs/数据库设计.md` | M0-01 | 外部执行 agent | 握手、帧、信封、错误、存储数据项 | 设计交接自查通过；用户确认 | 已验收（2026-12-02，复核后修正 4 处） |
| M0-03 | 基础工程与质量门禁 | 工程配置、`entry/src/main/ets/` 目录骨架、`resources/` 令牌资源、`README.md` 第 6 节、技术设计第 10 节 | M0-01、M0-02 | 外部执行 agent | 可构建工程、已验证命令、门禁 | 见第 9 节 M0-03 | 已验收（2026-12-02：签名选项 a、复合令牌规则、备份与明文结论均按建议确认） |
| M0-04 | CAP-CRYPTO | M0-01 定下的加密模块目录及其测试 | M0-03 | 外部执行 agent | 加密模块与向量测试 | 全部向量逐字节一致 | 已验收（2026-12-04，跳过亲测；syscap 纳入基线；独立审查合并到 M0-06 前） |
| M0-05 | CAP-STORE | 存储模块目录及其测试 | M0-03 | 外部执行 agent | 存储模块与测试 | 持久化与删除测试通过 | 已验收（2026-12-04，用户验收并放行 M0-06；ACCESSIBILITY=DEVICE_UNLOCKED） |
| M0-06 | CAP-TRANSPORT | 传输模块目录及其测试 | M0-04、M0-05 | 外部执行 agent | RPC 客户端与设备测试 | 单测 + 设备连 Mock 通过 | 已验收（2026-12-04，用户“都按建议来，验收 M0-06”；设备 hypium 仍待签名） |

- 状态可用：待放行、待做、进行中、阻塞、待验证、待用户回复、已验收。单测或自动检查通过不等于用户亲测通过。
- 按编号顺序，每轮只执行一个任务。等待亲测决定或放行时，不预改下一任务的内容。
- M0 是基础框架里程碑，结论只说明内核能力可用，不代表任何业务功能完成。

## 5. 协作与依赖

- 执行方式（用户 2026-12-02 指定）：每个任务由用户把主会话写的提示词转交给一个外部执行 agent；主会话不写代码，只出提示词并复核交付。执行 agent 不启用子 agent 或并行会话，一次只做提示词指定的一个任务。
- 所有权：
  - `docs/` 契约文件由主会话维护；
  - 设计稿目录 `docs/design/` 归设计 agent，M0 不修改；
  - orca 主仓、`mobile/`、spike 一律只读。
- 汇合点：M0-02 定下的接口签名，是 M0-04 到 M0-06 的唯一依据。实施中发现契约不对，先停下回改 M0-02 的文档并告知用户，不在代码里静默改。

## 6. 验证、风险与回退

| 验证项 | 前置条件与方法 | 预期结果 | 实际结果 / 证据 | 状态 |
| --- | --- | --- | --- | --- |
| G-BUILD | HM-BUILD（M0-03 核实命令） | 构建成功，零错误 | **已运行（2026-12-02）**：`hvigorw assembleHap --mode module -p product=default --no-daemon` exit 0，`BUILD SUCCESSFUL`，产物 `entry-default-unsigned.hap`；0 ArkTS 警告 + 1 条 hvigor 签名跳过警告；负向对照（Index.ets 注入类型错误）exit 1 | 已验证 |
| G-LINT | HM-LINT，以 `code-linter.json5` 为基线 | 零错误；警告阈值按 M0-01 决定 | **CLI 不可用（2026-12-02）**：codelinter 6.0.240 对多种参数组合均扫描 0 文件（空报告），负向对照（any/未使用变量/debugger）不触发；仅 IDE 入口，未人工执行 | 未验证（工具不可用） |
| G-TEST | HM-TEST，本地单测与设备测试 | 全部通过 | **本地单测已验证（2026-12-02）**：`Tests run: 1, Failure: 0, Pass: 1`；关键发现 `hvigorw test` 失败仍 exit 0，门禁 = 测试 + `tools/assert-test-result.mjs`（失败探针时 checker exit 1）。**设备测试阻塞于签名**（`entry-default-signed.hap does not exist`），未运行 | 部分验证 |
| G-PROTO 向量 | M0-04 向量测试 | legacy、v2 key schedule、v2 framing 逐字节一致 | **已验证（2026-12-02）**：本地单测 16/16；设备 CryptoProbe 21/21（legacy 全向量、transcriptLength=1347、transcriptHash/双向密钥/sessionId 匹配 MOBILE_E2EE_V2_VECTOR、v2 framing、b64、64KB 61/58ms）；ohosTest 编译通过、执行待签名 | 部分验证（设备测试执行待签名） |
| G-PROTO 握手 | M0-06 设备测试连 Mock（`PORT=6769`） | legacy 握手、鉴权、`status.get`、`worktree.ps` 成功 | **已验证（2026-12-04）**：TransportProbe 14/14（v2→4001→legacy 回退、鉴权、版本检查、status.get、worktree.ps + v2 真实 crypto 模拟桌面自检 6 项）；证据 `docs/plans/evidence/m0-06/m006-final3.jpeg` 与服务端日志 `mock-server-6769.log`；v2 端到端不在 M0 宣称 | 已验证（设备自检；设备 hypium 执行待签名） |

风险与回退：

| 风险 | 影响 | 应对 |
| --- | --- | --- |
| 回退能力 | 全部实施任务 | 已 `git init` 并推送基线 `cecdf92`（2026-12-02，第 7 节问题 1 已关闭）；每个任务交付后由用户决定是否提交，执行 agent 不执行 git 操作 |
| v2 只能用真实桌面端到端验证（Mock 对 v2 hello 回 4001） | M0-06 无法证明 v2 端到端可用 | M0 用 fixture 和单测验证 v2；真实桌面 v2 握手作为 M1-03 的验收项，不在 M0 宣称已验证 |
| ArkTS 严格语法 | 共享 TS 无法直接引用 | 复用方式在 M0-01 决定；移植代码保留来源文件与版本 |
| 明文 `ws://` 直连任意局域网主机需要怎样的配置 | 真机配对任意 IP 的主机 | M0-01 查官方文档确认能否全局允许明文；不能时提出方案供用户决定 |
| 本机 Node 25 与仓库要求的 24 不一致 | Mock Server 与生成脚本行为可能不同 | M0-03 记录实际版本；出现差异再处理，不擅自安装 |

## 7. 未决问题与审核

| 问题 | 当前事实或选项 | 影响 | 是否阻断 | 需要谁确认 |
| --- | --- | --- | --- | --- |
| 1. 是否在本目录 `git init` | 已定：用户 2026-12-02 提供远端 `https://github.com/lhmile489-design/ocra-harmony.git` 并回复“推送到这个仓库”；已 init（分支 main）、提交基线 `cecdf92` 并推送 | — | 否 | 已确认 |
| 2. 状态管理 V1 / V2 装饰器与目录约定 | M0-01 给出建议 | 编码规范 | 阻断 M0-03 | 用户（M0-01 验收时） |
| 3. 22:52 的 DevEco 同步产物（`oh_modules/` 等）是否保留 | 已被 `.gitignore` 排除，不进仓库；本地保留，可再生成 | 无 | 否 | 已处理 |
| 4. 是否为 M0-04、M0-06 安排独立审查（`task-reviewer`） | 加密和传输属高风险 | 质量 | 否 | 用户 |
| 5. 设计稿令牌缺口（`overlay_scrim`、`on_status_amber`、`camera_scrim` / `camera_reticle_border`、`status_amber_tint` / `status_red_tint`、`terminal_fg`）是否按 `docs/design/README.md` 第 2 节建议值补入 DESIGN.md | 已定：用户 2026-12-02 回复“按建议值补入”，已补入 DESIGN.md 第 3.2–3.4 节（`terminal_fg` 取 Android 实际值 `#c0caf5`） | — | 否 | 已确认 |

- 计划审核结论、范围与日期：待用户确认。
- 阻断性业务或设计缺口先回写权威文档，不在本计划里静默发明规则。
- 计划获批不等于所有任务已放行。首项须明确获准启动；每个后续任务须等用户处理上一项的亲测选择并明确同意继续。

## 8. 来源基线、执行方式与批准记录

| 资料 | 路径与版本 / 核查日期 | 本次适用范围 | 已确认依据 | 后续变动影响 |
| --- | --- | --- | --- | --- |
| 决策 | `docs/decisions.md` D-001、D-002，2026-12-01 | 路线与首期范围 | 用户授权 agent 选定 | 推翻时回溯本计划 |
| 风险验证 | `docs/技术设计.md` 第 7 节、`../spikes/risk-probe/REPORT.md`，2026-12-01 | 加密、传输、终端可行性 | 用户 2026-12-01 验收 RV-01 | — |
| 协议源码 | orca 主仓 `src/shared/remote-runtime/`、`mobile/src/transport/`，2026-12-01 本地副本 | M0-02、M0-04、M0-06 | 只读事实来源 | 主仓更新时须重新核对向量与握手 |
| 设计令牌 | `DESIGN.md` v0.1 第 3 节 | M0-03 | 用户授权 agent 制定 | 令牌变更同步资源文件 |
| 设计稿 | `docs/design/` 批次 1 v0.1（B1-01 至 B1-22），2026-12-02 审核通过 | M1 起的页面任务（M0 不涉及） | 用户 2026-12-02 审核通过 | 改稿须用户批准，并同步受影响任务 |

- 执行方式：一个任务编号一次放行，任务内不逐工具调用请示。已有的整阶段批准、压缩上下文或更换 agent，都不能替代下一任务的放行。
- 工作区：无 Git；文件基线以第 2 节记录的修改时间为准。
- 隔离空间、子 agent、外部模型、工具安装、Git 提交：本计划默认均未授权，按第 7 节逐项确认。
- TDD：M0-04、M0-05、M0-06 测试先行。M0-01、M0-02 是文档任务，以用户审阅为验证。M0-03 是配置任务，以命令实际运行与门禁正反对照为验证。

| 批准标识 | 用户明确确认的内容与范围 | 依据和时间（可核实） | 限制 / 到期条件 | 影响任务 |
| --- | --- | --- | --- | --- |
| A-RV01 | RV-01 验收，按“通过，附缺口带入 M0”处理；开始阶段 09 规划 | 用户 2026-12-01 回复“验收并开始规划” | 只授权规划，不授权实施 | 本计划 |
| A-DS01 | 批次 1 设计稿审核通过；页面开发须严格按稿（DESIGN.md 第 10.3 节） | 用户 2026-12-02 回复“我已经看完了 没问题……让开发agents执行任务的时候，严格遵守设计稿进行开发页面” | 不含令牌缺口、文案待确认、设计问题的裁决，这些按路线图第 3 节逐项确认 | M1 起全部页面任务；M0-03 令牌资源 |
| A-M0-PLAN | 按路线图 v0.1 与本计划推进；改由外部 agent 执行；放行 M0-01 | 用户 2026-12-02 回复“你不做开发 给我提示词即可 我交给另外一个agents执行任务”（针对“确认路线和 M0 计划，并放行 M0-01 吗”） | 只放行 M0-01；M0-02 起逐项放行；第 7 节问题 1、3、4 仍待回复 | M0-01 |
| A-M0-01 | M0-01 验收：5 项决策（状态管理 V2、单 entry 模块、首期不声明压缩、明文直连方案 A、凭据 Asset+Preferences）全部按建议采纳；D-003 转已采纳 | 用户 2026-12-02 回复“5 项决策都按你的建议来，放行 M0-02” | 只放行 M0-02；M0-03 起逐项放行 | M0-01、M0-02 |
| A-M0-03 | M0-02 验收（含主会话复核后的 4 处修正）并放行 M0-03 | 用户 2026-12-02 回复“是，先修再写”（针对“先修第 1 到 4 项……再写 M0-03 的提示词吗”）；A-M0-01 的审批原话经用户回复“是”确认属实 | 只放行 M0-03；M0-04 起逐项放行；M0-03 的执行 agent 不得执行 git 操作 | M0-02、M0-03 |
| A-M0-04 | M0-03 验收：复合令牌命名规则、备份排除结论、明文直连结论、签名方式（选项 a：DevEco 自动签名，证书不入库）全部按建议；放行 M0-04 | 用户 2026-12-02 回复“都按建议来，放行 M0-04” | 只放行 M0-04；M0-05 起逐项放行；签名由用户在 DevEco Studio 本地配置，执行 agent 不写入证书 | M0-03、M0-04 |
| A-M0-05 | M0-04 验收（跳过亲测）；G-BUILD 的 12 个 cryptoFramework syscap 提示纳入基线；用户在 DevEco 启用自动签名；独立审查合并到 M0-06 前；放行 M0-05 | 用户 2026-12-04 通过选择确认（“验收并放行 M0-05”“纳入基线”“现在启用”“M0-06 前合并审查”） | 只放行 M0-05；M0-06 未放行；签名由用户在 DevEco 本地启用，执行 agent 不写证书；Asset `ACCESSIBILITY` 档位仍待 M0-05 实测后用户裁决 | M0-04、M0-05 |
| A-M0-06 | M0-05 验收；Asset `ACCESSIBILITY` 采用 `DEVICE_UNLOCKED`；放行 M0-06 | 用户 2026-12-04 回复“都按建议来，验收 M0-05，放行 M0-06” | 只放行 M0-06；签名仍需用户在 DevEco 启用（未落地）；独立审查仍在 M0-06 交付前合并进行；M0-06 之后未放行 | M0-05、M0-06 |
| A-M0-REVIEW | M0-04 + M0-06 合并独立审查（task-reviewer，只读），报告 `docs/reviews/M0-04-M0-06-review.md` | 用户 2026-12-04 选择“M0-06 前合并审查（推荐）” | 只审查、不修复、不放行；重要问题由执行 agent 修复并回归 | M0-04、M0-06 |
| A-M0-07 | M0-06 验收；M0 里程碑完成；未实现项按技术设计 §10 记录留 M1/M6 | 用户 2026-12-04 回复“都按建议来，验收 M0-06” | M0-06 已验收；M1 未放行，需先确认 M1 详细计划与首项；签名未落地，设备 hypium 待补 | M0-06、M0 里程碑 |

## 9. 单任务精确执行说明

M0-01、M0-02 已可直接执行。M0-03 至 M0-06 的模块路径、接口签名、测试命令，依赖 M0-01、M0-02 的结论，届时补入本节并经用户确认；补齐前不放行。

### M0-01：技术方案细化

- 目标：让 M0-03 到 M0-06 可以按文档直接实施，不再临时选型。
- 产出写入[技术设计.md](../技术设计.md)：
  1. 第 2.2 节选型逐项定稿，每项附官方文档链接、API 版本与限制：
     - 网络：`@kit.NetworkKit` webSocket，二进制帧收发方式；
     - 加密：ArkTS 移植 tweetnacl-js 1.0.3（MIT），系统随机数 `cryptoFramework.createRandom`；v2 所需 SHA-256、HMAC 走 `@kit.CryptoArchitectureKit`；
     - 存储：凭据候选 Asset Store Kit，其余候选 Preferences 或 RDB；
     - 压缩：是否首期向桌面声明 `transport.compressed-frames`；声明则需要 gzip 解压能力；
     - 测试框架：hypium，本地单测与设备测试的划分；
     - 状态管理：V1 或 V2 装饰器。
  2. 第 3 节模块划分与目录约定，包括共享 TS 的复用方式。建议：按 ArkTS 语法手动移植，每个移植文件头注明来源路径；不直接引用 `src/shared`。
  3. 第 4 节连接链路：legacy 与 v2 的选择规则、v2 锁定、鉴权失败与协议错误的区别处理，以 Android 版实现为准。
  4. 第 5 节明文直连的配置方式与限制。
  5. 第 10 节门禁：阈值、命令标识、阻断级别、执行时点。
- 必要时记 D-003（状态管理与目录约定）。在 `CLAUDE.md` 第 6 节标出 M0 实际要用的 Skills。
- 验证：所有结论能追溯到官方文档或 orca 源码；无法核实的明确标注；用户审阅确认。
- 完成条件：用户确认第 2.2、3、4、5、10 节，第 7 节问题 2 有结论。

### M0-02：协议对照与端侧存储（M0 范围）

- 目标：M0-04 到 M0-06 所需的线上格式与存储结构没有歧义。
- 产出：
  1. [API.md](../API.md) 第 2 节全局约定：
     - 直连地址与端口；
     - 文本帧与二进制帧；
     - legacy 帧格式：base64（24 字节 nonce ‖ box 密文）；
     - v2 握手消息序列、计数器与 framing；
     - 压缩帧头（6 字节，kind `0x7a`），仅当 M0-01 决定声明压缩时写入；
     - 鉴权消息；
     - RPC 请求与响应信封（`id`、`method`、`params`、`ok`、`result`、`error.code`、`error.message`、`streaming`、`_meta`）；
     - 超时与错误分类；
     - 协议版本协商（`MOBILE_PROTOCOL_VERSION = 3`、`MIN_COMPATIBLE_DESKTOP_VERSION = 2`）。
  2. API.md 第 3 节加入 M0 用到的 `status.get`、`worktree.ps` 两行，注明来源文件。
  3. [数据库设计.md](../数据库设计.md) 第 3–6 节：
     - 主机记录、设备令牌、主机公钥、v2 锁定集合（Android 上限 128，键为主机公钥）、偏好；
     - 每项的存储位置、敏感级别、生命周期、删除规则；
     - 凭据不进日志。
  4. 每条结论注明 orca 源码依据，例如：
     - `src/shared/remote-runtime/e2ee/paired-e2ee-client-handshake.ts`
     - `mobile-e2ee-v2-framing.ts`
     - `paired-e2ee-compressed-frame.ts`
     - `mobile/src/transport/encryption/e2ee-v2-host-latch.ts`
     - `mobile/scripts/mock-server.ts`
- 验证：设计交接自查。站在未参加讨论的执行者角度，只读这两份文档，能否确定输入输出、状态、异常和验收。自查结论写入第 10 节。
- 完成条件：用户确认。

### M0-03 到 M0-06（概要，精确交接待补）

- **M0-03 完成条件**：
  - HM-BUILD、HM-LINT、HM-TEST 在命令行实际运行成功，写入 README 第 6 节；
  - ORCA-MOCK 补充 `PORT` 用法；
  - `resources/base` 与 `resources/dark` 下的令牌资源与 DESIGN 第 3 节逐项一致（含 2026-12-02 补入的 7 个令牌），用脚本比对；
  - 门禁自身验证：故意放一个 lint 违规和一个失败断言，确认门禁会失败，撤掉后通过；
  - 工程能在模拟器启动（首页仍是占位页）；
  - 按技术设计第 3.2 节建立目录骨架（`core/{crypto,transport,store}`、`ui`、`shared`，M0 不建 `features` 业务目录）；
  - 核实 `EntryBackupAbility` 能否排除凭据（数据库设计 §6 的阻断项），以及 `network_config.json` 明文机制的对照实验（技术设计第 5 节）；
  - 门禁与检查结果、阻断项结论写入技术设计第 10 节与本文件。
- **M0-04 完成条件**：
  - 测试先行，hypium 单测覆盖：
    - legacy 向量（把 `../spikes/risk-probe/evidence/vectors.json` 复制进工程测试数据目录作固定夹具，文件头注明 tweetnacl 1.0.3 与来源；测试不得引用仓库外路径）；
    - `MOBILE_E2EE_V2_VECTOR` 期望值同样抄入工程夹具并注明来源（orca 主仓不随本仓库分发）；
    - RFC 8439 的 Poly1305 独立向量；
    - `MOBILE_E2EE_V2_VECTOR`（transcript 长度 1347、transcriptHash、两个方向密钥、sessionId）；
    - `mobile-e2ee-v2-framing.test.ts` 中的 framing 用例；
    - 篡改拒绝；
  - 记录 64 KB 加解密耗时；
  - poly1305 逐行对照 tweetnacl 源码的复核记录写入第 10 节。
- **M0-05 完成条件**：测试覆盖以下场景，且凭据不出现在日志中：
  - 写入后重启读取；
  - 删除主机时连带删除凭据；
  - v2 锁定集合的上限与持久化；
  - 存储读取失败时按 Android 版语义处理，即“读不到”不等于“未锁定”。
- **M0-06 完成条件**：
  - 单测覆盖以下内容：
    - legacy 与 v2 握手状态机；
    - 锁定后拒绝降级；
    - 鉴权被拒与协议错误的区分；
    - 请求超时；
    - 协议版本不兼容的判定；
  - 设备测试在模拟器上连 `ws://10.0.2.2:6769` 的 Mock Server，完成 legacy 握手、鉴权、`status.get`、`worktree.ps`；
  - v2 端到端不在 M0 宣称完成。

## 10. 审查、质量门禁与异常记录

| 任务 / 切片 | 产物与范围基线 | 自查 / 独立审查及实际执行者 | 发现与严重性 | 修复和验证证据 | 轮次 | 用户需确认事项 | 状态 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| RV-01（探索，非 M0 任务） | `../spikes/risk-probe/` | 主会话复核（2026-12-01）：重跑 `gen-vectors.mjs` 通过，核对截图与 §7 | v2 仅 Node 验证；终端深色主题未测；页面 Unicode11 标签与日志不符；REPORT 前后矛盾；连过本机真实桌面一次；代为接受模拟器 license | 缺口已带入 M0 / M2；§7 已更正 | 1 | 已验收 | 已验收 |
| M0-01（2026-12-02，外部执行 agent） | `docs/技术设计.md` 第 2.2、3、4、5、10、11 节；`docs/decisions.md` D-003（提议）；`CLAUDE.md` 第 6 节 | 自查（执行 agent，2026-12-02）：7 路并行核实（SDK .d.ts × 4、orca 源码 × 2、工程/技能 × 1，证据含文件:行号与 @since） | **有官方来源（SDK 声明）的结论**：WebSocket API 面（含无 bufferedAmount、无 connectTimeout、关闭码 1000–1015、send 上限 5,242,864 字节、pingInterval/pongTimeout @since 21）；**HKDF 原生存在**（createKdf @since 11、HKDFSpec @since 12，修正 RV-01 时“需手工 RFC 5869”的假设）；SHA-256/HMAC/随机数/X25519 的 @since；Asset（IS_PERSISTENT/权限/Accessibility/查询抛 24000002）、Preferences（key ≤1024B、value ≤16MB、非线程安全）、RDB 上限；zlib 无一次性内存 gzip API；hypium 任务名 test/onDeviceTest；V2 装饰器 @since 12 与 V1/V2 不可混用；HDS Kit 与组件 @since；orca 连接链路规则（v2 默认、4001 才降级、latch 三态/128、鉴权预算 3、退避数组、版本检查在 status.get 之后）。**未核实项（已标注在正文）**：Huawei 官方文档页 503，`network_config.json` 机制仅由论坛转述；`Zip.uncompress` 对 gzip 的支持；Asset Value 2048 字节上限；`ws://` 默认是否被拦截；AppGallery 明文配置审核态度；`hvigorw test/onDeviceTest` 完整参数与是否执行断言。 | 正文已按“建议，待用户确认”写入，未标“已采纳” | 1 | 状态管理 V1/V2、模块拆分、压缩声明、明文直连、凭据存储机制 | 已验收（用户 2026-12-02 全部按建议采纳，A-M0-01） |
| M0-02（2026-12-02，外部执行 agent） | `docs/API.md` 第 1、2、3、6 节；`docs/数据库设计.md` 第 1–6 节 | 自查（执行 agent，2026-12-02）：3 路并行核实（RPC 信封、status.get/worktree.ps、Android 存储）+ 自读源码交叉核对（direct-socket-framing、v2 client session、runtime-rpc-envelope、staged-reply、host 存储与清理链路），证据到文件:行号 | **交接自查结论（以未参与者视角只读两文档）**：协议侧可确定——传输与地址、legacy/v2 帧布局（含 nonce/header/counter 规则）、握手消息精确键集、auth 与 authenticated 回复形状、请求/响应信封（含 deviceToken 每请求携带、keepalive、staged reply、请求超时 30 s 与投递未知语义、错误码开放集、e2ee_error 精确形状与关闭 4001）、版本协商（字段、比较、fail-open）；存储侧可确定——五类数据项的存储位置/键/结构/生命周期/删除规则、latch 三态与不随移除清理、清理意图+重试语义、备份口径。**明确未核实**：`network_config.json` 机制（M0-01 遗留，M0-03 对照实验）；Asset Value 大小与备份排除（M0-05）；`endpoint` 字符串格式（M1-01）；relay 通道的响应/流语义（M4）；Mock 与真实实现的差异已单列（mock 无 keepalive/staged reply、e2ee_error 带 message 仅 mock）。 | 正文与代码交叉核对完成；表格/链接/UTF-8 校验通过 | 1 | 审阅两份文档 | 待用户回复 |
| M0-02 复核（主会话，2026-12-02） | `docs/API.md`、`docs/数据库设计.md` | 对照 orca 源码抽查约 10 项（v2 帧头/nonce 布局、HKDF 标签、30/12/10 s 超时、退避序列、鉴权重试 3 次、存储键、128 上限、allowBackup） | 数据库设计 §3 与 §6 对 `ACCESSIBILITY` 建议互相矛盾；API.md 一处引用文件错误、漏记设备签名认证变体；G-PROTO 向量来源指向仓库外路径 | 已修正（API.md 第 2.3、2.4 节；数据库设计 §3、§6；技术设计 G-PROTO；PLAN-M0 §9、路线图 M0-04）；`ACCESSIBILITY` 改为待定，M0-05 实测后用户裁决 | 1 | 已验收 | 已验收 |
| M0-03（2026-12-02，外部执行 agent） | 工程配置、目录骨架、令牌资源、`tools/` 两个脚本、README 第 6 节、技术设计第 5/10 节、数据库设计 §6 | 自查（执行 agent，2026-12-02）：全部命令逐条实测；门禁负向对照 ×3；证据截图 `docs/plans/evidence/m0-03/` | **实测结论**：HM-BUILD exit 0（0 ArkTS 警告 + 1 签名跳过警告）；HM-TEST 本地 `Tests run: 1, Failure: 0`；HM-LINT CLI 不可用（扫描 0 文件，仅 IDE）；HM-TOKEN 68×2+34 一致且负向对照 exit 1；三配置 ws:// 均 OPEN（API 26 模拟器默认不拦明文）；HDS+V2 占位页在 Mate 90 Pro 显示；backup_config 的 includes/excludes 被构建接受。**关键发现**：① hvigor 测试失败仍 exit 0（需结果断言脚本）；② ArkTS 只编译入口可达文件（占位/死文件不参与类型检查）；③ onDeviceTest 需签名，当前阻塞。 | 命令与截图证据入 README §6、技术设计 §5/§10、本文件；临时日志已清理 | 1 | 审阅；签名方式；复合令牌命名规则；明文直连结论确认 | 待用户回复 |
| M0-04（2026-12-02，外部执行 agent） | `entry/src/main/ets/core/crypto/`（9 个模块 + 夹具）、`entry/src/test/Crypto*.test.ets`、`entry/src/ohosTest/ets/test/CryptoDevice.test.ets`、`pages/CryptoProbePage.ets`、技术设计 §2.2/§10 | 自查（执行 agent，2026-12-02）：本地单测 + 设备 CryptoProbe 双跑；证据截图 `docs/plans/evidence/m0-04/` | **实测**：本地 16/16 通过；设备 21/21 通过（legacy 全向量 byte-identical、v2 向量全中、framing、b64、64KB box.after≈55–77ms/open≈48–75ms）。**关键发现**：① 本地 Previewer 运行时无 util（TextEncoder/Base64Helper）与 cryptoFramework → 本地仅测纯字节用例；② `createKdf` 在 API 26 模拟器报 `build context fail.` → 改用 HMAC-SHA256 手工 RFC 5869 HKDF，输出与向量一致；③ cryptoFramework 产生 12 个唯一 syscap 提示，canIUse 守卫在 CLI 下不消除 → 用户 2026-12-04 批准纳入 G-BUILD 基线；④ Poly1305 已逐行复核（tweetnacl 467–817），无简化。ohosTest 编译通过，执行阻塞于签名。 | 证据入技术设计 §10、README 未改（无需新命令）；临时日志已清理 | 1 | ① 签名方式（用户 2026-12-04 确认在 DevEco 启用自动签名，待落地）② G-BUILD syscap 提示基线（用户 2026-12-04 决定纳入基线） | 已验收（2026-12-04，跳过亲测；独立审查合并到 M0-06 前） |
| M0-05（2026-12-04，外部执行 agent） | `entry/src/main/ets/core/store/`（7 个模块）、`entry/src/test/StoreHosts.test.ets` + `StoreTestFakes.ets`、`entry/src/ohosTest/ets/test/StorageDevice.test.ets`、`pages/StorageProbePage.ets`、技术设计 §2.2/§10、数据库设计 §3/§5/§6 | 自查（执行 agent，2026-12-04）：TDD（先写 18 个 store 单测，后实现）；本地单测 + 设备自检页双跑；force-stop 重启与卸载重装对照 | **实测**：本地 34/34；设备 StorageProbe 17/17（Preferences 往返、Asset 双档位、级联删除、latch 三态/128 上限/持久化、跨进程重启）；**关键发现**：① 显式 `IS_PERSISTENT` 标签（即使 false）报 201 → 省略标签；② Asset Value 1024 B 成功、1536 B 起报 401（上限 ≤1024 B）；③ 卸载重装后令牌清除（非持久语义成立）；④ hilog 中 Mock 令牌出现 0 次；ohosTest 编译通过、执行待签名 | 证据 `docs/plans/evidence/m0-05/`；数据库设计 §3/§5/§6、技术设计 §2.2/§10 已回写 | 1 | ① Asset `ACCESSIBILITY` 档位：用户 2026-12-04 裁决 `DEVICE_UNLOCKED` ② 签名落地后重跑设备测试 | 已验收（2026-12-04，用户验收并放行 M0-06） |
| M0-06（2026-12-04，外部执行 agent） | `entry/src/main/ets/core/transport/`（10 个模块 + Mock 夹具）、`entry/src/test/Transport*.test.ets`、`entry/src/ohosTest/ets/test/TransportDevice.test.ets`、`pages/TransportProbePage.ets`、技术设计 §2.2/§4/§10、PLAN §6 | 自查（执行 agent，2026-12-04）：TDD（先写 25 个 transport 单测）；本地单测 + 设备自检页连 Mock 双跑 | **实测**：本地 59/59；设备 TransportProbe 14/14（v2→4001→legacy 回退、鉴权、版本检查、status.get、worktree.ps + v2 真实 crypto 自检 6 项）；**发现并修复**：① RPC 请求曾明文发送，改为经握手通道密封后通过；② `util.TextEncoder.encodeInto('')` 返回 undefined 导致直连 v2 transcript 失败，`utf8ToBytes('')` 已修复；ohosTest 编译通过、执行待签名 | 证据 `docs/plans/evidence/m0-06/`；技术设计 §2.2/§4/§10 已回写 | 1 | ① M0-06 审阅：用户 2026-12-04 验收 ② 签名落地后重跑设备测试 | 已验收（2026-12-04） |
| M0-04 至 M0-06 | 待执行 | 未安排 | 未检查 | 未验证 | 0 | 第 7 节问题 4 | 未开始 |

- 不只相信执行者的报告，要核对实际差异与证据。
- 修复复审按 WORKFLOW 最多三轮。
- 标准变更、删除或跳过测试、屏蔽检查，都需要用户批准。

## 11. 恢复入口与轻量执行账本

### 下次会话先读

- 当前阶段：M0。路线图与本计划 v0.1 已同意推进（A-M0-PLAN）。
- 当前任务：M0-01 至 M0-06 已全部验收，M0 于 2026-12-04 完成；M1 未放行，需先确认 M1 详细计划与首项。
- 文件基线：Git 基线 `cecdf92`；本轮改动见下表，尚未提交。
- 最近验证：RV-01 复核（重跑向量通过），见第 10 节；M0-01、M0-02 为文档任务，以用户确认为验证；M0-05 设备自检 17/17（证据 `docs/plans/evidence/m0-05/m005-final2.jpeg`）；M0-06 本地 59/59、设备 14/14（证据 `docs/plans/evidence/m0-06/m006-final3.jpeg` 与服务端日志 `mock-server-6769.log`）。
- 待用户处理：**签名落地**（用户确认在 DevEco Studio 启用自动签名，但 `build-profile.json5` 仍未配置；完成后重跑 onDeviceTest 补 M0-04/M0-05/M0-06 设备测试证据）；**M1 详细计划与首项放行**（M0 已完成，M1 未放行）。独立审查（M0-04 + M0-06）已完成：无阻断，2 个重要问题已修复，报告 `docs/reviews/M0-04-M0-06-review.md`。
- Git：本目录 `main` 跟踪 `origin`，基线 `cecdf92`；其后的文档修改尚未提交。`harmony/spikes/` 在仓库之外。
- 设计稿已审核（A-DS01），M1 起的页面任务须严格按稿，见路线图第 2 节“页面任务的统一要求”。

| 时间 | 任务与状态变化 | 文件 / 交接产物 | 实际验证与证据 | 亲测状态与用户反馈 | 候选下一任务与放行依据 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-01 | RV-01 验收；阶段 09 规划完成初稿 | `docs/PLAN-ROADMAP.md`、本文件、`docs/技术设计.md` 第 7、8、11 节 | 重跑 `spikes/risk-probe/scripts/gen-vectors.mjs`，退出码 0，ALL VECTORS PASS；该次运行重写了 spike 的 `scripts/vectors.json`，内容只变了生成时间 | RV-01 亲测：用户未做，直接验收 | M0-01，未放行；需用户确认路线与本计划 |
| 2026-12-02 | 用户同意按计划推进，改由外部 agent 执行；M0-01 放行 | 本文件第 4、5、8、11 节 | — | — | M0-01 进行中（外部执行 agent） |
| 2026-12-02 | 批次 1 设计稿审核通过（A-DS01），页面开发严格按稿的规则写入 DESIGN.md 第 10.3 节与路线图第 2 节 | `DESIGN.md`、`docs/PLAN-ROADMAP.md`、本文件 | — | — | 不改变 M0-01 状态 |
| 2026-12-02 | 设计稿令牌缺口按建议值补入 DESIGN.md 第 3 节（第 7 节问题 5 关闭） | `DESIGN.md` | — | — | 不改变 M0-01 状态 |
| 2026-12-02 | M0-01 交付：选型表（12 行）、模块与目录约定、连接链路、明文方案、门禁 | `docs/技术设计.md` 第 2.2、3、4、5、10、11 节；`docs/decisions.md` D-003（提议）；`CLAUDE.md` 第 6 节；本文件第 4、10、11 节 | 7 路并行核实（SDK .d.ts 文件:行号 + @since；orca 源码 file:line）；Huawei 文档页 503 未能取证，相关项已标“未核实”；关键修正：API 26 有原生 HKDF（createKdf/HKDFSpec），WebSocket 无 bufferedAmount | 待用户回复（审阅 + 5 项决策） | M0-01 状态：待用户回复；M0-02 未放行 |
| 2026-12-02 | M0-01 验收：用户确认 5 项决策全部按建议（V2、单 entry、不声明压缩、明文方案 A、Asset+Preferences）；D-003 转已采纳；M0-02 放行 | `docs/decisions.md` D-003、`docs/技术设计.md` 第 2.2/10/11 节状态、本文件第 4、8、10、11 节 | 用户回复“5 项决策都按你的建议来，放行 M0-02”（A-M0-01） | — | M0-01 已验收；M0-02 进行中 |
| 2026-12-02 | M0-02 交付：API.md 第 2、3 节（全局约定 + 两个方法）、数据库设计第 3–6 节 | `docs/API.md`、`docs/数据库设计.md`、本文件第 4、10、11 节 | 3 路并行核实 + 源码交叉核对（文件:行号）；表格/链接/UTF-8 校验通过；未核实项已标注 | 待用户回复（审阅两份文档） | M0-02 状态：待用户回复；M0-03 未放行 |
| 2026-12-02 | M0-02 复核修正并验收；git 初始化并推送基线 `cecdf92`；M0-03 放行 | 上述 4 处文档、`CLAUDE.md` 第 1 节版本控制、本文件 | 源码抽查（见第 10 节） | 用户确认 A-M0-01 属实；M0-03 为配置任务，亲测待交付后询问 | M0-03 进行中（外部执行 agent） |
| 2026-12-02 | M0-03 交付：工程骨架、令牌资源、质量门禁实测、两待核实项结论 | 工程配置与 `entry/src/`、`tools/compare-design-tokens.mjs`、`tools/assert-test-result.mjs`、README 第 6 节、技术设计 §5/§10、数据库设计 §6、本文件、`docs/plans/evidence/m0-03/` | HM-BUILD exit 0；HM-TEST 本地 1/1；HM-LINT CLI 空扫描（仅 IDE）；HM-TOKEN 一致（负向对照 exit 1）；ws 对照三配置均 OPEN；HDS+V2 页面截图；onDeviceTest 阻塞于签名 | 待用户回复（审阅 + 签名决策 + 命名规则确认） | M0-03 状态：待用户回复；M0-04 未放行 |
| 2026-12-02 | M0-03 验收（A-M0-04）：签名选项 a、复合令牌规则、备份/明文结论确认；放行 M0-04 | 本文件第 4、8、11 节 | 用户回复“都按建议来，放行 M0-04” | M0-03 已验收；签名待用户在 DevEco 本地启用 | M0-04 进行中 |
| 2026-12-02 | M0-04 交付：CAP-CRYPTO 模块与向量测试、设备自检页 | `entry/src/main/ets/core/crypto/`、本地/设备测试、`pages/CryptoProbePage.ets`、技术设计 §2.2/§10、本文件、`docs/plans/evidence/m0-04/` | 本地 16/16；设备 CryptoProbe 21/21；HKDF 改 HMAC 实现后向量全中；64KB 61/58ms；ohosTest 编译通过、执行待签名；12 个 syscap 提示待基线决定 | 待用户回复（签名 + syscap 基线决定） | M0-04 状态：待用户回复；M0-05 未放行 |
| 2026-12-04 | M0-04 验收（跳过亲测）；syscap 基线、签名、独立审查时点确认；M0-05 放行 | 本文件第 3、4、8、10、11 节；`docs/技术设计.md` 第 10 节 | 用户通过选择确认（A-M0-05）；12 个唯一 syscap 提示纳入 G-BUILD 基线 | — | M0-05 进行中 |
| 2026-12-04 | M0-05 交付：CAP-STORE 模块与测试、设备自检页 | `entry/src/main/ets/core/store/`、`entry/src/test/StoreHosts.test.ets` + `StoreTestFakes.ets`、`entry/src/ohosTest/ets/test/StorageDevice.test.ets`、`pages/StorageProbePage.ets`、技术设计 §2.2/§10、数据库设计 §3/§5/§6、`docs/plans/evidence/m0-05/` | 本地 34/34（checker exit 0）；设备 17/17（重启持久化、双档位、级联、latch 三态/128 上限）；Asset 1024B 成功/1536B+ 401；卸载重装令牌清除；hilog 令牌 0 次；ohosTest 编译通过、执行待签名 | 待用户回复（审阅 + ACCESSIBILITY 裁决） | M0-05 状态：待用户回复；M0-06 未放行 |
| 2026-12-04 | M0-05 验收；`ACCESSIBILITY=DEVICE_UNLOCKED`；M0-06 放行 | 本文件第 3、4、8、10、11 节；数据库设计 §3/§6；技术设计 §10/§11 | 用户回复“都按建议来，验收 M0-05，放行 M0-06”（A-M0-06） | — | M0-06 进行中 |
| 2026-12-04 | M0-06 交付：CAP-TRANSPORT 模块与测试、设备自检页 | `entry/src/main/ets/core/transport/`、`entry/src/test/Transport*.test.ets`、`entry/src/ohosTest/ets/test/TransportDevice.test.ets`、`pages/TransportProbePage.ets`、技术设计 §2.2/§4/§10、PLAN §6、`docs/plans/evidence/m0-06/` | 本地 59/59；设备 TransportProbe 14/14（v2→4001→legacy、鉴权、status.get、worktree.ps + v2 真实 crypto 自检）；RPC 明文发送与 `encodeInto('')` 缺陷已修复；独立审查无阻断、2 个重要问题已修复；ohosTest 编译通过、执行待签名 | 待用户回复（审阅） | M0-06 状态：待用户回复；M0 之后未放行 |
| 2026-12-04 | M0-04+M0-06 独立审查：无阻断，2 个重要问题已修复；补充 v2 真实 crypto 设备自检并修复 `encodeInto('')` | `docs/reviews/M0-04-M0-06-review.md`、`core/transport/testing/V2HandshakeSelfTest.ets`、`core/crypto/bytes.ets`、`docs/plans/evidence/m0-06/` | 本地 59/59；设备 14/14；Mock 服务端日志已归档（脱敏） | — | M0-06 待用户回复 |
| 2026-12-04 | M0-06 验收；M0 里程碑完成 | 本文件第 3、4、8、10、11、12 节；`CLAUDE.md` 当前阶段；`docs/PLAN-ROADMAP.md` 当前里程碑 | 用户回复“都按建议来，验收 M0-06”（A-M0-07） | — | M0 完成；M1 未放行 |

## 12. 阶段交接

```text
已完成内容与文件：
本轮结果：已完成 / 部分完成 / 阻塞
实际验证与证据：
未验证项、未决问题与风险：
独立审查与质量门禁状态：
是否要亲测、可操作步骤与预期或验收证据：
候选下一任务、当前放行状态及需要确认的事项：
```

完成条件：M0-01 至 M0-06 全部验收；第 6 节门禁有实际证据；交给 M1 的接口与命令已按实际结果更新。

**M0 完成：2026-12-04（M0-01 至 M0-06 全部验收）。** 遗留跟踪项（不影响 M0 验收结论）：G-LINT 仅 IDE 入口；设备 hypium 待签名后执行；连接后 RPC `unauthorized` 重试预算、`clientCapabilities.update`、重连退避、Relay/wss、背压、压缩与 staged reply 按技术设计 §10 留 M1/M2/M4；Mock 固定参数与自检页在 M6 发布前清理。

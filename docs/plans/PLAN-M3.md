# M3 实施计划：设置、诊断与连接韧性（HM-F15，HM-F02 韧性部分）

> 状态：**v0.1，2026-12-05 建立；用户确认计划与路线调整；M3-01 至 M3-07 已全部验收（2026-12-06），M3 完成。**
> 负责人：用户（审批与放行）；主会话 agent（编写提示词、复核交付）；外部执行 agent（按提示词执行）。
> 全项目路线：[PLAN-ROADMAP.md](../PLAN-ROADMAP.md)。本文件只细化 M3，不另抄总路线。
> 被迁移代码 `../../mobile/`、orca 主仓与 `../spikes/` 只读；本目录为 Git 仓库。

## 0. 与路线图的差异（已确认，2026-12-05）

路线图第 2 节约定“每个业务里程碑的第一项是本切片的需求与契约细化”，但现行 M3 表的 M3-01 直接是设置首页，缺少契约首项；另外存量页面没有多语言资源（见第 2 节现状），M2 还有一批“留作后续复测”的真实桌面与性能项无处安放。本计划建议把 M3 从 4 项调整为 7 项：

| 现行路线图编号 | 本计划编号 | 变化 |
| --- | --- | --- |
| （无） | M3-01 契约细化 | 新增，与 M1-01、M2-01 同类，只写文档 |
| （M3-01 的一部分） | M3-02 多语言基础与存量文案资源化 | 新增拆分；若用户决定首期只做简体中文，本项取消 |
| M3-01 | M3-03 设置首页、外观、语言 | 顺延 |
| M3-02 | M3-04 终端设置与终端按键 | 顺延 |
| M3-03 | M3-05 连接日志、排障、关于 | 顺延 |
| M3-04 | M3-06 连接韧性 | 顺延 |
| （无） | M3-07 真实桌面回归与 M2 性能复测 | 新增，承接 M2 遗留；用户也可选择不纳入、留到 M6-02 |

**用户 2026-12-05 已确认**：M3 拆为 M3-01 至 M3-07；M3-07 纳入 M3；首期语言为简体中文 + 英文 + 跟随系统。路线图 M3 表与设计稿对应表、PRD（第 54、102、250 行）、数据库设计第 3、6 节、技术设计第 169 行已同步新编号。

## 1. 目标、范围与授权

- 目标：用户能在设置里切换主题与语言、调整终端字体与快捷键行、查看脱敏连接日志、运行排障检查、查看关于信息；应用切后台、断网、桌面重启、网络切换后能按设计恢复，且不重复发送输入。
- 范围：HM-F15（设置、外观、终端设置与按键、语言、排障、关于、连接日志）；HM-F02 中由 M1 推迟的后台/网络切换韧性（PRD 第 102 行）；设计稿 B1-15 至 B1-21。
- 不包含：
  - 通知设置与通知开启引导（B1-14，M5）；推送注销（M5）
  - 聊天、语音、浏览器设置（HM-F06、HM-F07、HM-F13，P1/P2）；设置首页如何展示这些入口在 M3-01 确认
  - Relay 连接与路径切换（M4）；M3 的韧性只覆盖直连
  - 应用内更新检查（Android `orca:appUpdate:*`，分发渠道未定，归 M6）
- 已确认前置：M2 验收（A-M2-05，2026-12-05）；M1 验收；设备令牌 Asset 可访问级别已裁决为 `DEVICE_UNLOCKED`（数据库设计第 3 节，2026-12-04），这是 M3-06 的输入：锁屏时读不到令牌，锁屏期间不重连。

## 2. 前置资料与现状

| 资料 | 路径与版本 | 本里程碑用途 |
| --- | --- | --- |
| M1、M2 计划与验收 | [PLAN-M1.md](PLAN-M1.md)、[PLAN-M2.md](PLAN-M2.md) | 主机连接、重连、终端字号键、M2 遗留复测项 |
| PRD | [PRD.md](../PRD.md) HM-F02、HM-F15、第 54/102/250 行 | 首期语言、后台与网络切换（M1 推迟项） |
| 端侧存储 | [数据库设计.md](../数据库设计.md) 第 3、5、6 节 | 偏好清单（标注为 M3 定）、连接日志清理、日志脱敏 |
| 技术设计 | [技术设计.md](../技术设计.md) 第 4、5、10 节 | 重连与后台宽限（第 169 行）、安全隐私、门禁 |
| 决策 | [decisions.md](../decisions.md) D-002、D-004 | P2 只画入口；终端字号键与 `orca:terminalFontStyle` 留 M3 |
| 设计稿 | [docs/design/](../design/README.md) B1-15 至 B1-21；第 4 节待定文案；第 5 节问题 4 | 布局、状态、令牌、文案 |
| Android 参照 | `../../mobile/src/settings/`、`src/diagnostics/`、`src/diagnostics/connection/`、`src/terminal/preferences/settings/`、`src/terminal/shortcuts/settings/`、`src/i18n/` | 行为事实来源 |

已核实的现状（2026-12-05）：

| 事实 | 依据 | 对 M3 的影响 |
| --- | --- | --- |
| 鸿蒙工程资源只有 `base/`、`dark/`，没有语言限定目录；`base/element/string.json` 只有 4 条；业务代码没有引用 `app.string`；70 个 `.ets` 文件中约 628 行含中文字面量 | `entry/src/main/resources/`、`entry/src/main/ets/` | 做英文就必须先把 M0–M2 页面文案资源化，工作量单列为 M3-02 |
| Android 支持 11 种语言（de、en、es、fr、ja、ko、pt、ru、tr、zh、zh-Hant），另有“跟随系统” | `mobile/src/i18n/locales/`、`ui-language-preference.ts` | 首期语言需用户确认；PRD 建议简体中文 + 英文 |
| Android“发送诊断报告”POST 到 `https://orca.dev/v1/feedback` | `mobile/src/diagnostics/connection-diagnostics-submission.ts:3` | 属于 Orca 生产服务；本项目规则默认禁止访问，需用户裁决 |
| Android 排障的“互联网”检查请求 `https://dns.google/resolve` | `mobile/src/diagnostics/use-troubleshoot-diagnostics.ts:106` | 第三方请求；可改用系统网络状态，需裁决 |
| Android 连接日志有持久化存储与脱敏（`orca.mobile.connection-log.v*`） | `src/diagnostics/connection/persisted-connection-log-store.ts`、`connection-log-redaction.ts` | 鸿蒙尚无连接日志；M3-05 实现，M3-06 用它取证 |
| `HostConnectionManager` 已有指数退避（1 s 起、上限 30 s）；`EntryAbility.onForeground/onBackground` 只打日志；没有网络变化监听 | `features/hosts/HostConnectionManager.ets:325-327`、`entryability/EntryAbility.ets:86-93` | M3-06 在现有退避上补前后台、锁屏、网络切换、桌面重启处理 |
| 首页齿轮目前进入 `DevToolsPage`（M1-02） | `features/home/HomeFrame.ets` | M3-03 改为设置首页；开发自检页的去向在 M3-01 确认，发布前清理归 M6 |

## 3. 任务清单

| 编号 | 目标与范围 | 前置 | 交付物 | 验收要点 | 状态 |
| --- | --- | --- | --- | --- | --- |
| M3-01 | 需求与契约细化：HM-F15 各页的流程/状态/异常；偏好清单与键；多语言方案；连接日志事件、脱敏与保留；排障检查项；诊断报告去向；关于页内容；前后台/锁屏/网络切换/桌面重启的恢复规则；M3 设计问题与待定文案确认 | M2 验收 | PRD HM-F15 与 HM-F02 韧性部分、API.md（排障与韧性用到的方法）、数据库设计第 3/5/6 节、技术设计第 4/5 节、本文件更新；D-005 采纳 | 只读文档即可实施 M3-02 至 M3-06；每条结论注明 Android 源码依据或鸿蒙 SDK 声明；用户确认 | 已验收（2026-12-05） |
| M3-02A | 多语言基础设施与样板资源化：`orca:uiLanguage`、base/en_US 资源骨架、`AppI18n`（setAppPreferredLanguage/setLanguage/资源读取）、DevTools 语言切换；5 个代表页面/组件资源化 | M3-01 | `core/i18n/AppI18n.ets`、`base/en_US/element/string.json`、DevTools、HostWorkspaces/Agents/PairingMessages/TerminalEngineView 样板 | 中英切换即时生效并持久；样板页面无硬编码；构建/单测通过；全量剩余文件清单明确 | 已验收（2026-12-05） |
| M3-02B | 存量页面全量资源化：剩余文件中文替换、92 个新增文案英文、逐页英文/中文/320 vp 截图 | M3-02A | 剩余页面资源引用、英文资源、逐页截图与测试 | 70 个文件全部处理；首期语言无遗漏；B1-07/B1-15 英文稿比对；构建/测试通过 | 已验收（2026-12-05，边缘页面视觉遗留至 M3-03/后续复测） |
| M3-03 | 设置首页、外观（跟随系统/浅色/深色）、语言；首页齿轮改进设置 | M3-01、M3-02A | 设置首页、外观与语言页、偏好读写 | 切换主题与语言即时生效，重启后保持；与 B1-15（含英文版）、B1-16 各状态稿比对一致 | 已验收（2026-12-05） |
| M3-04 | 终端设置（字体、字号、预览）与终端按键（显示/隐藏、排序、自定义） | M3-03 | B1-17、B1-18 页面；`orca:terminalFontStyle` 与按键配置持久化；与 M2 会话页联动 | 修改后在会话页生效并持久；与 M2 字号弹层同源不冲突；与 B1-17（含未配对空态）、B1-18（含排序态）比对一致 | 已验收（2026-12-05） |
| M3-05 | 连接日志（持久化、脱敏、按主机筛选）、排障（检查项与常见问题详情）、关于 | M3-03 | 连接日志存储与页面、排障页、关于页、脱敏单测 | 日志不含令牌、公钥全文、配对码、路径中的用户名（单测覆盖）；排障各状态可复现；与 B1-19、B1-20、B1-21 各状态稿比对一致 | 已验收（2026-12-05；视觉/脱敏单测遗留后续复测） |
| M3-06 | 连接韧性：前后台切换、锁屏、断线重连、桌面重启、网络切换（直连） | M3-05 | 生命周期与网络监听接入、重连策略调整、韧性测试 | 切后台 30 秒和 2 分钟、断网恢复、桌面重启、Wi-Fi 切换后按 M3-01 规则恢复；重连期间不重复发送终端输入；连接日志能看到对应事件；需用户真实桌面 | 已验收（2026-12-05；2 分钟/锁屏/网络切换/真实桌面遗留至 M3-07） |
| M3-07 | 真实桌面回归与 M2 性能复测：M1/M2 留作后续复测的项集中验证 | M3-06 | 复测记录与证据；发现的问题按缺陷单独处理 | 1 MB 回放、30 分钟持续输出与内存趋势有实测数据；真实桌面 agent 继续、标签创建/关闭/批量关闭、PTY 视口与字号联动、长按复制、中文 IME 组合逐项有结论 | 已验收（2026-12-06；用户接受 Mock 性能数据，真实桌面项作为后续复测） |

## 4. 依赖与汇合点

- 顺序：M3-01 → M3-02 → M3-03 → M3-04 → M3-05 → M3-06 → M3-07，逐项放行，不并行。
- M3-02 放在设置页之前：设置页的新文案直接写进资源，避免做两遍。
- M3-04 依赖 M2 的 `TerminalEngineView` 字号/字体接口与 `orca:terminalTextScale`；M2-05 字号弹层的“字体/更多设置”入口在 M3-04 接通。
- M3-06 依赖 M3-05 的连接日志作为观测手段；依赖 M2-04 的“断线不缓存重放、未知投递不自动重试”规则（PRD HM-F04 第 145 行），本里程碑不改该规则。
- 交给 M5：设置首页的通知入口位置；交给 M6：开发自检页清理、应用更新检查、协议拦截页更新渠道。

## 5. 交付边界

- 不新增 ohpm 依赖；系统能力（多语言、主题、网络状态、生命周期）用 SDK 自带 API，具体 API 与 `@since` 在 M3-01 核实。
- 不访问 Orca 生产服务（含 `orca.dev/v1/feedback`），除非用户在 M3-01 明确授权并限定范围。
- 不申请长时后台运行权限或长时任务，除非 M3-01 提出且用户批准（涉及上架审核与耗电）。
- 不修改 `../../mobile/` 与共享协议。
- 连接日志、截图与测试数据不得包含设备令牌、主机公钥全文、配对码、真实路径中的用户名。

## 6. 质量门禁

- 继承 [技术设计.md](../技术设计.md) 第 10 节：G-BUILD、G-LINT（仅 IDE）、G-TEST、G-PROTO。
- M3-01 文档审查；M3-02 起每项交付前跑 G-BUILD 与本地单测。
- 页面任务（M3-03 至 M3-05）逐状态截图并与设计稿并排比对，浅/深两版及已画出的英文版。
- 脱敏规则、偏好读写、语言/主题持久化、重连状态机以本地单测覆盖（测试先行）。
- M3-06、M3-07 以用户真实桌面为准，Mock 只用于可复现的断线/重启场景；不以 Mock 成功代替真实桌面结论。
- 设备 hypium 仍待签名；签名落地前沿用设备自检页取证，并标注“hypium 待签名”。

## 7. 风险与未决问题

| 风险 / 问题 | 影响 | 建议（M3-01 确认） |
| --- | --- | --- |
| 首期语言 | 决定 M3-02 是否存在及工作量（约 628 行中文字面量） | 简体中文 + 英文（PRD 原建议）；其余 9 种后续 |
| 诊断报告发送到 Orca 生产地址 | 违反默认禁令；B1-21 有提交中/失败两个状态稿 | 首期改为本地生成脱敏报告并“复制/系统分享”，作为设计偏差记录；如要直发，需用户授权测试范围 |
| 排障互联网检查依赖第三方 `dns.google` | 额外第三方请求、隐私 | 改用系统网络状态 API 判断；保留“已配对主机可达性”检查（WebSocket 拨测） |
| 鸿蒙后台策略：应用切后台后网络会被冻结 | 后台无法维持连接 | 不做后台保活；回到前台时立即检查并重连；锁屏期间令牌不可读，解锁后再连 |
| 网络切换（Wi-Fi/移动数据/地址变化） | 旧连接半开，重连延迟 | 监听系统网络变化，变化时主动断开并重连，而不是等超时 |
| 重连与终端输入 | 重连后重复发送 | 沿用 M2 规则：断线不缓存重放，未知投递保留草稿不自动重试；M3-06 加回归测试 |
| 运行时切换语言/主题的 API 行为 | 可能需要重建页面或重启 | M3-01 用 SDK 声明核实，M3-02/M3-03 实测；必要时提示“重启后生效”并报偏差 |
| 设置首页的 P1/P2 入口（聊天、语音、浏览器、通知） | 范围膨胀或与设计稿不一致 | 按 D-002：P2 隐藏或显示“后续版本支持”；通知入口 M5 前不可进入；以设计稿 B1-15 为准逐项确认 |
| 开发自检页入口 | 齿轮改为设置后自检页不可达 | 设置内放一个仅开发构建可见的入口，M6 清理 |
| M2 遗留复测项 | M5 依赖 M2 验收的真实性 | 纳入 M3-07；或留到 M6-02（风险是问题发现更晚） |

## 8. 批准记录

| 批准标识 | 内容与范围 | 依据和时间 | 限制 | 影响任务 |
| --- | --- | --- | --- | --- |
| A-M3-PLAN | 确认 PLAN-M3 与路线调整（M3-01 至 M3-07、M3-07 纳入、首期语言简中 + 英文 + 跟随系统）；放行 M3-01 | 用户经提示词确认（2026-12-05） | 只放行 M3-01（文档/契约）；M3-02 起未放行；M3-01 不改工程/不加依赖 | M3-01 |
| A-M3-02A | 选择拆分 M3-02；放行 M3-02A（多语言基础设施与样板资源化） | 用户 2026-12-05 回复“A，按建议拆分 M3-02A” | 只放行 M3-02A；M3-02B 未放行；不新增 ohpm 依赖 | M3-02A |
| A-M3-07 | 验收 M3-07；接受 Mock 性能数据 | 用户 2026-12-06 回复“验收 M3-07，接受 Mock 性能数据” | 真实桌面项作为后续复测；M3 完成 | M3-07 |

## 9. M3-01 精确执行说明（放行后）

- 目标：让 M3-02 至 M3-06 可以按文档直接实施，不再临时决定偏好键、语言、日志、排障、报告去向或恢复规则。
- 产出：
  1. [PRD.md](../PRD.md) HM-F15：设置首页、外观、语言、终端设置、终端按键、排障、关于、连接日志的入口、流程、状态、异常与验收；HM-F02 韧性：前后台、锁屏、断线、桌面重启、网络切换的恢复规则与验收（含 30 秒/2 分钟场景）。
  2. [数据库设计.md](../数据库设计.md)：偏好清单（外观、`orca:uiLanguage`、`orca:terminalFontStyle`、终端按键配置及其它 M3 用到的键），键名、值格式、默认值、迁移；连接日志的存储位置、条数/大小上限、保留期、移除主机时的清理。
  3. 多语言方案：首期语言、资源目录结构、运行时切换与“跟随系统”的 SDK API 与限制、M3-02 资源化范围清单（按文件列出）。
  4. 连接日志：事件类型清单、字段、脱敏规则（对照 Android `connection-log-redaction.ts`），哪些模块写日志。
  5. 排障与报告：检查项及判定、常见问题详情内容来源、诊断报告去向（见第 7 节，用户裁决）。
  6. 关于页：显示的版本信息来源、外部链接清单（隐私政策、支持）及打开失败处理；不含更新检查。
  7. 设计问题与文案：design/README 第 5 节问题 4（设置首页 P1/P2 入口）、第 4 节 B1-21 文案、开发自检页入口；B1-17/B1-18 与 M2 字号弹层的关系。
- 每条结论注明 Android 源码依据（文件路径与符号/行号）或鸿蒙 SDK 声明；无法核实的明确标注。
- 验证：未参加讨论的实现者只读 PRD/API/数据库设计/本文件即可确定状态、异常与验收；自查写入第 10 节。
- 完成条件：用户确认 M3-01 的文档更新。

## 10. 审查、质量门禁与异常记录

| 任务 | 产物与范围 | 自查 / 独立审查 | 发现与严重性 | 修复与证据 | 轮次 | 用户需确认 | 状态 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| M3-01 | PRD HM-F15/HM-F02 韧性、API 2.9.3 自动恢复行、数据库设计 §3.1、本文件 §13、D-005 采纳 | 自查（执行 agent，2026-12-05）：逐项对照 Android settings/diagnostics/i18n/shortcuts 源码与鸿蒙 SDK 声明；抽查资源化清单；表格/链接/编码检查；用户验收（2026-12-05） | 无阻断；条件性通过项已由用户按建议确认（D-005 A；设置 P1/P2 保留提示；语言三项；B1-17 本地设置保留；开发自检调试可见；B1-21 本地复制/分享） | 本文件 §13；PRD/API/DB/技术设计/decisions 已更新 | 0 | 已验收 | 已验收（2026-12-05） |
| M3-02 | 资源化清单与拆分评估 | 执行 agent（2026-12-05）：`entry/src/main/ets` 中文扫描；Android en/zh 词条对照；SDK 多语言 API 核实 | 70 文件/628 行/183 唯一字符串/234 处；91 个有 Android 英文对应，92 个需新增翻译；已由用户确认拆为 M3-02A/M3-02B | 本文件 §13；M3-02A 已交付 | 0 | 已拆分 | 已拆分（M3-02A、M3-02B 已验收） |
| M3-02A | `AppI18n`、资源骨架、DevTools、5 个样板文件 | 用户验收（2026-12-05）；设备中英/系统切换、重启持久化、Agents 英文截图 | 无阻断 | `evidence/m3-02a/` | 0 | 已验收 | 已验收（2026-12-05） |
| M3-02B | 剩余 10 个页面/模型、144 条资源、动态模板与 HomeFrame 刷新 | 自查（执行 agent，2026-12-05）：本地 78/78；G-BUILD exit 0；Home/Host/Session/Agents 英文截图；UI 中文残留扫描（仅调试 demo） | 无阻断；英文文案为人工初稿，Pairing/Edit/Onboarding/Protocol 视觉待复测 | `evidence/m3-02b/`；en_US/base 221 条 | 1 | 亲测（主页面英文、中文回切、边缘页面） | 已验收（2026-12-05） |
| M3-03 | `SettingsPage.ets`、`AppAppearance.ets`、B1-15/B1-16 设置/外观页 | 自查（执行 agent，2026-12-05）：本地 78/78；G-BUILD exit 0；设备设置/外观页、浅/深主题、语言切换与持久化截图；用户验收 | 无阻断。首页齿轮进设置；设置首页分组/行；外观三态主题即时生效并持久；语言三选一即时切换；用量百分比持久；开发自检入口长按可达。**未验证/偏差**：逐状态视觉比对未完成；关于版本值留 M3-05；P1/P2 提示；图标近似。 | 证据 `docs/plans/evidence/m3-03/` | 0 | 已验收 | 已验收（2026-12-05） |
| M3-04 | `TerminalSettingsPage.ets`、`TerminalPreferences.ets`、SessionPage 快捷键/字体联动 | 自查（执行 agent，2026-12-05）：本地 78/78；G-BUILD exit 0；终端设置/按键页设备截图；用户验收 | 无阻断；按键联动/视觉遗留后续复测 | 证据 `docs/plans/evidence/m3-04/` | 0 | 已验收 | 已验收（2026-12-05） |
| M3-05 | 待实施 | — | — | — | — | — | 未放行 |
| M3-06 | `HostConnectionManager` 生命周期/网络监听、EntryAbility、连接日志 | 自查（执行 agent，2026-12-05）：本地 78/78；G-BUILD exit 0；设备 30 秒后台→前台恢复 ONLINE；连接日志含重复连接事件；用户验收 | 无阻断；2 分钟/锁屏/网络切换/真实桌面遗留 M3-07 | 证据 `docs/plans/evidence/m3-06/` | 0 | 已验收 | 已验收（2026-12-05） |
| M3-07 | 真实桌面回归与 M2 性能复测 | 执行 agent（2026-12-05）：Mock 1 MB/30 分钟性能；用户验收（2026-12-06） | 用户接受 Mock 数据：1 MB dispatch 52 ms、30 分钟 6995 writes/446,570 chars、PSS +27.6 MB（20 分钟后趋平）；无崩溃。**遗留**：真实桌面 agent/标签/PTY/复制/IME 与真实 30 分钟宿主输出作为后续复测，不阻塞 M3 | 证据 `docs/plans/evidence/m3-07/`（perf-1mb、perf30-end、perf30-memory.csv） | 0 | 已验收 | 已验收（2026-12-06） |

### M3-01 自查结论（只读交接）

- **M3-02**：可实施。资源目录、`$r` 使用、三选一语言、`setAppPreferredLanguage`/`setLanguage` 的 @since 与限制、70 个文件的资源化分类均已给出；运行时是否需重建/重启的唯一未知项已标为 M3-02 实测并允许“重启后生效”偏差。
- **M3-03**：可按推荐默认实施。主题三态、语言三项、用量百分比、持久化键与 SDK 已给出；设置首页 P1/P2 行与 B1-16 语言项数量需用户确认（不阻断页面骨架，但影响视觉比对）。
- **M3-04**：可按推荐默认实施。字体/字号/行距/字重、按键布局/自定义键、同源字号键与按主机 `get/setAutoRestoreFit` 已定义；B1-17 无主机空态需确认（建议保留本地设置）。
- **M3-05**：正常/加载/空/复制报告/排障检查可实施；**报告发送/分享状态取决于 D-005 a，互联网检查取决于 D-005 b**。用户确认 A 后实现无歧义。
- **M3-06**：状态机、30 s/2 min、锁屏、断网、桌面重启、网络变化与验收已写入 PRD；**后台/保活策略取决于 D-005 c**，按建议 A 可直接实施。
- **M3-07**：复测范围与验收已明确，待 M3-06 后执行。
- 结论：除 D-005 a/b/c 与上述设计选择外，未参加讨论的实现者只读 PRD/API/数据库设计/本文件即可确定页面状态、异常、偏好键、日志脱敏与验收；待裁决项已集中在 §13.4，未以假设替代用户决定。

### M3-07 真实桌面复测清单（等待执行）

- [ ] M2 agent 继续：从会话页发送真实回复，确认 agent 继续输出。
- [ ] 会话标签：真实桌面创建终端、切换、关闭、关闭其他/左/右、批量关闭确认。
- [ ] PTY/显示模式：手机尺寸/桌面尺寸、字号/字体/行距，确认会话页即时生效。
- [ ] 长按选择/复制：系统剪贴板内容正确。
- [ ] 中文 IME：候选词组合、提交、退格、粘贴。
- [ ] 断线/重连：Wi-Fi 切换、桌面重启、锁屏 30 秒/2 分钟；不重复输入、草稿保留。
- [ ] 连接日志：真实事件、脱敏、复制报告。
- [x] 1 MB 回放：Mock 设备 1 MB 写入 dispatch 52 ms、无卡死；PSS 单次 206,231 kB。
- [x] 30 分钟持续输出：Mock 引擎 1800s / 6995 writes / 446,570 chars，完成无崩溃；PSS 194,879→222,438 kB（20 分钟后趋平），单次采样。
- [ ] B1-11/B1-12/B1-13/B1-15/B1-16/B1-17/B1-18/B1-19/B1-20/B1-21 逐状态截图比对。

**阻塞说明**：当前可用主机为 Mock Server 6769（固定测试数据），不是用户真实 Orca 桌面；不以 Mock 成功代替真实桌面结论，也不伪造性能/内存数据。

## 11. 恢复入口与账本

### 下次会话先读

- 当前里程碑：M3 进行中；M3-01 已验收，M3-02 已放行进行中；M3-03 起未放行。
- 当前任务：M3-04（终端设置/终端按键）已交付待用户确认，状态见第 10 节。
- 文件基线：Git `main`，基线 `cecdf92`；M0–M2 改动尚未提交。
- 待用户处理：**M4 规划/首项放行**；M3-07 真实桌面项后续复测；英文文案校对；签名落地。

| 时间 | 任务与状态变化 | 文件 / 交接产物 | 验证与证据 | 亲测状态与用户反馈 | 候选下一任务 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-05 | 建立 PLAN-M3 草案；待确认 | 本文件；`PLAN-ROADMAP.md` 与 `CLAUDE.md` 状态行 | 依据 M2 验收记录、路线图 M3 表、PRD HM-F15、设计稿 B1-15 至 B1-21、Android settings/diagnostics/i18n 源码、鸿蒙工程现状 | — | M3-01（未放行） |
| 2026-12-05 | 确认 PLAN-M3 与路线调整；放行 M3-01 | 本文件第 0、3、8、10、11 节；路线图、CLAUDE | 用户经提示词确认（A-M3-PLAN） | — | M3-01 进行中；M3-02 未放行 |
| 2026-12-05 | M3-01 交付：HM-F15/HM-F02 韧性契约、M3 偏好/日志、多语言方案与资源化清单、排障/关于/设计裁决、D-005 提议 | `docs/PRD.md`、`docs/API.md`、`docs/数据库设计.md`、`docs/技术设计.md`、`docs/decisions.md`、本文件 §13 | 本地文档自查、链接/表格/编码检查；Android 源码与 SDK 声明逐项引用 | 待用户审阅 | M3-02 未放行 |
| 2026-12-05 | M3-01 验收；D-005/设计建议采纳；M3-02 放行 | 本文件第 3、8、10、11 节；PRD/API/DB/decisions | 用户回复“按建议来，确认 M3-01，放行 M3-02” | — | M3-02 进行中；M3-03 未放行 |
| 2026-12-05 | M3-02 范围评估：70 文件/628 行/183 唯一字符串；建议拆分 02A/02B；暂停实施待确认 | 本文件第 10、11 节 | 扫描统计与 Android 词条对照；无代码改动 | — | M3-02 阻塞；M3-03 未放行 |
| 2026-12-05 | 用户选择拆分；放行 M3-02A | 本文件第 3、10、11 节；路线图、CLAUDE | 用户回复“A，按建议拆分 M3-02A” | — | M3-02A 进行中；M3-02B 未放行 |
| 2026-12-05 | M3-02A 交付：AppI18n、资源骨架、DevTools 语言切换、5 个样板文件 | `core/i18n/AppI18n.ets`、`base/en_US/string.json`、`DevToolsPage.ets`、`HostWorkspacesPage.ets`、`AgentsTab.ets`、`PairingMessages.ets`、`TerminalEngineView.ets`、`EntryAbility.ets` | 编译成功；设备中英切换/重启持久化/Agents 英文截图；证据 `docs/plans/evidence/m3-02a/` | 待用户亲测 | M3-02B 未放行 |
| 2026-12-05 | M3-02A 验收；M3-02B 放行 | 本文件第 3、10、11 节；路线图、CLAUDE | 用户回复“按建议来，验收 M3-02A，放行 M3-02B” | — | M3-02B 进行中；M3-03 未放行 |
| 2026-12-05 | M3-02B 交付：剩余页面/模型资源化、144 条英文、HomeFrame 刷新 | 本文件、`resources/*/element/string.json`、HomeFrame/HostEdit/HostEndpoint/Protocol/Onboarding/Pairing/Session/WorktreeModels、证据 `docs/plans/evidence/m3-02b/` | 本地 78/78；G-BUILD exit 0；Home/Host/Session/Agents 英文截图；中文残留仅调试 demo | 待用户亲测 | M3-03 未放行 |
| 2026-12-05 | M3-02B 验收；M3-03 放行 | 本文件第 3、10、11 节；路线图/CLAUDE | 用户回复“按建议来，验收 M3-02B，放行 M3-03” | — | M3-03 进行中；M3-04 未放行 |
| 2026-12-05 | M3-03 交付：设置首页、外观/语言、主题即时/持久化 | `features/settings/SettingsPage.ets`、`core/settings/AppAppearance.ets`、HomeFrame 路由、资源 | 本地 78/78；G-BUILD exit 0；设备设置/外观/中英/浅深截图 | 待用户亲测 | M3-04 未放行 |
| 2026-12-05 | M3-03 验收；M3-04 放行 | 本文件第 3、10、11 节；路线图/CLAUDE | 用户回复“按建议来，验收 M3-03，放行 M3-04” | — | M3-04 进行中；M3-05 未放行 |
| 2026-12-05 | M3-04 交付：终端设置/按键、偏好、会话联动 | `features/settings/TerminalSettingsPage.ets`、`core/settings/TerminalPreferences.ets`、SessionPage/TerminalEngineView、证据 `docs/plans/evidence/m3-04/` | 本地 78/78；G-BUILD exit 0；设置/按键页截图 | 待用户亲测 | M3-05 未放行 |
| 2026-12-05 | M3-04 验收；M3-05 放行 | 本文件第 3、10、11 节；路线图/CLAUDE | 用户回复“按建议来，验收 M3-04，放行 M3-05” | — | M3-05 进行中；M3-06 未放行 |
| 2026-12-05 | M3-05 交付：排障/连接日志/关于、日志脱敏与事件接入 | `core/diagnostics/ConnectionLogStore.ets`、`features/diagnostics/TroubleshootPage.ets`、`ConnectionLogPage.ets`、`features/settings/AboutPage.ets`、`HostConnectionManager`、`EntryAbility`、证据 `docs/plans/evidence/m3-05/` | 本地 78/78；G-BUILD exit 0；排障/日志/关于截图 | 待用户亲测 | M3-06 未放行 |
| 2026-12-05 | M3-05 验收；M3-06 放行 | 本文件第 3、10、11 节；路线图/CLAUDE | 用户回复“按建议来，验收 M3-05，放行 M3-06” | — | M3-06 进行中；M3-07 未放行 |
| 2026-12-05 | M3-06 交付：前后台/网络监听、锁屏错误语义、恢复日志 | `HostConnectionManager.ets`、`EntryAbility.ets`、PairingRuntime、证据 `docs/plans/evidence/m3-06/` | 本地 78/78；G-BUILD exit 0；30 秒后台恢复、连接日志截图 | 待用户亲测 | M3-07 未放行 |
| 2026-12-05 | M3-06 验收；M3-07 放行 | 本文件第 3、10、11 节；路线图/CLAUDE | 用户回复“按建议来，验收 M3-06，放行 M3-07” | — | M3-07 进行中（等待真实桌面） |
| 2026-12-05 | M3-07 阻塞：无真实桌面，未伪造复测/性能结果 | 本文件第 10 节清单 | 环境仅 Mock 6769；构建/单测基线 78/78 | — | M3-07 等待真实桌面 |
| 2026-12-05 | M3-07 Mock 性能项：1 MB 写入 dispatch 52 ms、无卡死、PSS 206,231 kB | 证据 `docs/plans/evidence/m3-07/perf-1mb.jpeg`；`TerminalProbePage` 性能按钮 | 设备 Mock；单次采样 | — | M3-07 仍待真实桌面/30 分钟 |
| 2026-12-05 | M3-07 Mock 30 分钟持续输出完成 | `TerminalProbePage` 持续输出按钮；`docs/plans/evidence/m3-07/perf30-memory.csv`、`perf30-end.jpeg` | 1800s、6995 writes、446,570 chars；PSS 194,879→222,438 kB，20 分钟后趋平；无崩溃 | — | M3-07 真实桌面仍阻塞 |
| 2026-12-06 | M3-07 验收；M3 完成 | 本文件第 3、10、11 节；路线图/CLAUDE | 用户回复“验收 M3-07，接受 Mock 性能数据” | — | M3 全部验收；M4 未放行 |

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

完成条件：纳入 M3 的任务全部验收；门禁有实际证据；偏好、日志与韧性契约已按实际结果回写。

## 13. M3-01 契约细化结论（2026-12-05）

### 13.1 多语言（M3-02）

- 首期语言（用户 2026-12-05 确认）：**简体中文 + 英文 + 跟随系统**；简体中文为默认/回退。其余 Android 语言不在首期。
- 资源目录：
  - `entry/src/main/resources/base/element/string.json`：简体中文默认值与回退（现有 4 条保留；新增业务 key 用 `app.string.<name>`）。
  - `entry/src/main/resources/en_US/element/string.json`：英文；英文缺失键回退 base（中文）。
  - `dark/element/color.json` 等主题目录不变；语言与主题正交。
  - 页面统一 `$r('app.string.<name>')`；禁止在 `.ets` 里新增中文字面量（除开发自检页）。
- 运行时切换（SDK 依据：`@ohos.i18n.d.ts`、`ApplicationContext.d.ts`）：
  - `i18n.System.setAppPreferredLanguage(language)` **@since 11**；SDK 注释说明资源在应用启动时按首选语言加载，设置偏好**冷启动生效**。用于持久化系统侧偏好。
  - `ApplicationContext.setLanguage(language)` **@since 11**，主线程、窗口已创建且页面已加载；用于当前会话切换。调用后刷新根页面/语言 revision。**M3-02 必须实测 ArkUI 资源是否立即重解析**；若必须冷启动，显示“重启后生效”并记偏差，不伪造即时。
  - `i18n.System.getSystemLanguage()` / `getSystemLanguages()` **@since 9**；用于“跟随系统”与当前语言名。
  - 系统语言变化：`ApplicationContext.on('environment')` **@since 9** 或 `UIAbility.onConfigurationUpdate`；若应用已显式 `setLanguage`，SDK 说明系统语言变化不一定触发回调；M3-02 需实测并定义回前台/重启兜底。
  - 不支持的系统语言回退英文；资源缺失回退 base/英文。
- 主题（M3-03）：`ApplicationContext.setColorMode` **@since 11**；`COLOR_MODE_NOT_SET` 跟随系统、`LIGHT`/`DARK` 显式；`orca:appearance` 每次启动读取并应用，启动页遮住首帧。系统深浅变化由 `onConfigurationUpdate`/环境监听刷新系统栏与页面。
- M3-02 资源化范围：下表按文件列出 `entry/src/main/ets` 中含中文字面量的文件（2026-12-05 统计；共 70 个文件、628 行）：

| 文件（相对 `entry/src/main/ets`） | 中文字面量行 | M3-02 处理 |
| --- | --- | --- |
| `entry/src/main/ets/core/crypto/b64.ets` | 6 | 不资源化：注释/日志/内部错误；UI 层按错误码映射 |
| `entry/src/main/ets/core/crypto/bytes.ets` | 3 | 不资源化：注释/日志/内部错误；UI 层按错误码映射 |
| `entry/src/main/ets/core/crypto/legacy-e2ee.ets` | 9 | 不资源化：注释/日志/内部错误；UI 层按错误码映射 |
| `entry/src/main/ets/core/crypto/nacl/Nacl.ets` | 16 | 不资源化：注释/日志/内部错误；UI 层按错误码映射 |
| `entry/src/main/ets/core/crypto/placeholder.ets` | 2 | 不资源化：注释/日志/内部错误；UI 层按错误码映射 |
| `entry/src/main/ets/core/crypto/random.ets` | 4 | 不资源化：注释/日志/内部错误；UI 层按错误码映射 |
| `entry/src/main/ets/core/crypto/v2-framing.ets` | 8 | 不资源化：注释/日志/内部错误；UI 层按错误码映射 |
| `entry/src/main/ets/core/crypto/v2-key-schedule.ets` | 7 | 不资源化：注释/日志/内部错误；UI 层按错误码映射 |
| `entry/src/main/ets/core/crypto/v2-transcript.ets` | 6 | 不资源化：注释/日志/内部错误；UI 层按错误码映射 |
| `entry/src/main/ets/core/crypto/vectors/LegacyVectors.ets` | 7 | 不资源化：注释/日志/内部错误；UI 层按错误码映射 |
| `entry/src/main/ets/core/store/AssetDeviceTokenStore.ets` | 7 | 不资源化：注释/日志/内部错误；UI 层按错误码映射 |
| `entry/src/main/ets/core/store/DeviceTokenStore.ets` | 4 | 不资源化：注释/日志/内部错误；UI 层按错误码映射 |
| `entry/src/main/ets/core/store/HostCatalogStore.ets` | 11 | 不资源化：注释/日志/内部错误；UI 层按错误码映射 |
| `entry/src/main/ets/core/store/HostProfile.ets` | 11 | 不资源化：注释/日志/内部错误；UI 层按错误码映射 |
| `entry/src/main/ets/core/store/KeyValueStore.ets` | 3 | 不资源化：注释/日志/内部错误；UI 层按错误码映射 |
| `entry/src/main/ets/core/store/placeholder.ets` | 2 | 不资源化：注释/日志/内部错误；UI 层按错误码映射 |
| `entry/src/main/ets/core/store/PreferencesKeyValueStore.ets` | 3 | 不资源化：注释/日志/内部错误；UI 层按错误码映射 |
| `entry/src/main/ets/core/store/V2HostLatch.ets` | 14 | 不资源化：注释/日志/内部错误；UI 层按错误码映射 |
| `entry/src/main/ets/core/transport/direct-rpc-client.ets` | 12 | 不资源化：注释/日志/内部错误；UI 层按错误码映射 |
| `entry/src/main/ets/core/transport/handshake-machine.ets` | 5 | 不资源化：注释/日志/内部错误；UI 层按错误码映射 |
| `entry/src/main/ets/core/transport/handshake-policy.ets` | 5 | 不资源化：注释/日志/内部错误；UI 层按错误码映射 |
| `entry/src/main/ets/core/transport/handshake-types.ets` | 8 | 不资源化：注释/日志/内部错误；UI 层按错误码映射 |
| `entry/src/main/ets/core/transport/latch-gate-adapter.ets` | 2 | 不资源化：注释/日志/内部错误；UI 层按错误码映射 |
| `entry/src/main/ets/core/transport/legacy-handshake.ets` | 4 | 不资源化：注释/日志/内部错误；UI 层按错误码映射 |
| `entry/src/main/ets/core/transport/placeholder.ets` | 2 | 不资源化：注释/日志/内部错误；UI 层按错误码映射 |
| `entry/src/main/ets/core/transport/protocol-version.ets` | 6 | 不资源化：注释/日志/内部错误；UI 层按错误码映射 |
| `entry/src/main/ets/core/transport/rpc-envelope.ets` | 7 | 不资源化：注释/日志/内部错误；UI 层按错误码映射 |
| `entry/src/main/ets/core/transport/rpc-request-tracker.ets` | 5 | 不资源化：注释/日志/内部错误；UI 层按错误码映射 |
| `entry/src/main/ets/core/transport/testing/MockServerFixture.ets` | 4 | 不资源化：注释/日志/内部错误；UI 层按错误码映射 |
| `entry/src/main/ets/core/transport/testing/V2HandshakeSelfTest.ets` | 6 | 不资源化：注释/日志/内部错误；UI 层按错误码映射 |
| `entry/src/main/ets/core/transport/v2-handshake.ets` | 3 | 不资源化：注释/日志/内部错误；UI 层按错误码映射 |
| `entry/src/main/ets/entryability/EntryAbility.ets` | 1 | 不资源化：注释/日志/内部错误；UI 层按错误码映射 |
| `entry/src/main/ets/features/agents/AgentsTab.ets` | 19 | 资源化：页面/提示/状态文案 |
| `entry/src/main/ets/features/home/HomeDemoData.ets` | 7 | 不资源化：开发自检/演示数据（M6 清理或不发布） |
| `entry/src/main/ets/features/home/HomeFrame.ets` | 48 | 资源化：页面/提示/状态文案 |
| `entry/src/main/ets/features/hosts/HostConnectionManager.ets` | 13 | 资源化：页面/提示/状态文案 |
| `entry/src/main/ets/features/hosts/HostEditPage.ets` | 20 | 资源化：页面/提示/状态文案 |
| `entry/src/main/ets/features/hosts/HostEndpoint.ets` | 25 | 资源化：页面/提示/状态文案 |
| `entry/src/main/ets/features/hosts/HostRemoval.ets` | 5 | 资源化：页面/提示/状态文案 |
| `entry/src/main/ets/features/hosts/HostStatus.ets` | 3 | 资源化：页面/提示/状态文案 |
| `entry/src/main/ets/features/hosts/HostWorkspacesPage.ets` | 22 | 资源化：页面/提示/状态文案 |
| `entry/src/main/ets/features/hosts/ProtocolBlockPage.ets` | 15 | 资源化：页面/提示/状态文案 |
| `entry/src/main/ets/features/onboarding/OnboardingPage.ets` | 16 | 资源化：页面/提示/状态文案 |
| `entry/src/main/ets/features/onboarding/SessionViewPreference.ets` | 3 | 不资源化：仅注释 |
| `entry/src/main/ets/features/pairing/CameraPermission.ets` | 2 | 资源化：页面/提示/状态文案 |
| `entry/src/main/ets/features/pairing/DirectPairingConnector.ets` | 3 | 资源化：页面/提示/状态文案 |
| `entry/src/main/ets/features/pairing/HostIdentity.ets` | 3 | 资源化：页面/提示/状态文案 |
| `entry/src/main/ets/features/pairing/PairCodeSheet.ets` | 8 | 资源化：页面/提示/状态文案 |
| `entry/src/main/ets/features/pairing/PairConfirmPage.ets` | 12 | 资源化：页面/提示/状态文案 |
| `entry/src/main/ets/features/pairing/PairingIntake.ets` | 3 | 资源化：页面/提示/状态文案 |
| `entry/src/main/ets/features/pairing/PairingMessages.ets` | 12 | 资源化：页面/提示/状态文案 |
| `entry/src/main/ets/features/pairing/PairingOffer.ets` | 8 | 资源化：页面/提示/状态文案 |
| `entry/src/main/ets/features/pairing/PairingRuntime.ets` | 2 | 不资源化：仅注释 |
| `entry/src/main/ets/features/pairing/PairingService.ets` | 8 | 资源化：页面/提示/状态文案 |
| `entry/src/main/ets/features/pairing/PairScanPage.ets` | 22 | 资源化：页面/提示/状态文案 |
| `entry/src/main/ets/features/terminal/SessionPage.ets` | 60 | 资源化：页面/提示/状态文案 |
| `entry/src/main/ets/features/terminal/TerminalEngineView.ets` | 8 | 资源化 toast；demo 文案移调试页 |
| `entry/src/main/ets/features/worktrees/WorktreeModels.ets` | 11 | 资源化：页面/提示/状态文案 |
| `entry/src/main/ets/features/worktrees/WorktreeStore.ets` | 2 | 不资源化：仅注释 |
| `entry/src/main/ets/pages/CryptoProbePage.ets` | 10 | 不资源化：开发自检/演示数据（M6 清理或不发布） |
| `entry/src/main/ets/pages/DevToolsPage.ets` | 9 | 不资源化：开发自检/演示数据（M6 清理或不发布） |
| `entry/src/main/ets/pages/Index.ets` | 2 | 不资源化：开发自检/演示数据（M6 清理或不发布） |
| `entry/src/main/ets/pages/ProbePage.ets` | 6 | 不资源化：开发自检/演示数据（M6 清理或不发布） |
| `entry/src/main/ets/pages/StorageProbePage.ets` | 15 | 不资源化：开发自检/演示数据（M6 清理或不发布） |
| `entry/src/main/ets/pages/TerminalProbePage.ets` | 21 | 不资源化：开发自检/演示数据（M6 清理或不发布） |
| `entry/src/main/ets/pages/TransportProbePage.ets` | 4 | 不资源化：开发自检/演示数据（M6 清理或不发布） |
| `entry/src/main/ets/shared/placeholder.ets` | 2 | 不资源化：注释/占位实现 |
| `entry/src/main/ets/ui/MaterialUtil.ets` | 2 | 不资源化：注释/占位实现 |
| `entry/src/main/ets/ui/placeholder.ets` | 2 | 不资源化：注释/占位实现 |
| `entry/src/main/ets/ui/TabIcons.ets` | 2 | 不资源化：注释/占位实现 |

- 说明：`core/*` 的多数中文是算法注释/内部错误；UI 层通过 `PairingMessages`/`ProtocolBlockPage` 等映射，不直接展示，故不逐条资源化。`pages/*Probe*`、`DevToolsPage` 仅开发自检，不进入首期用户界面，M6 清理；`HomeDemoData` 为演示数据。M3-02 实施时若发现任何用户可见字符串落在“不资源化”组，必须移入资源并更新本表。

### 13.2 连接日志：事件、字段与脱敏（M3-05）

- 存储/上限/清理见 [数据库设计.md](../数据库设计.md) §3.1；每主机/应用 200 条，detail ≤2 KiB，整体 ≤256 KiB；落盘前脱敏。
- 条目字段：`id`（唯一字符串）、`ts`/`firstTs`（毫秒）、`level`（`info|success|warn|error`）、`code`（事件码）、`message`（短句，不超 512 字符）、`detail?`（结构化细节，≤2 KiB）、`path?`（`lan|tailscale`；M4 再增 relay）、`repeatCount?`（折叠次数）。不存 hostId 在条目内（存储键已按主机隔离）。
- 事件码（M3 直连；Relay 码保留 M4）：
  - 生命周期：`app-foreground`、`app-backgrounded`、`network-changed`、`network-unavailable`。
  - 连接：`client-session-started`、`connect-started`、`direct-connected`、`socket-closed`、`retry-scheduled`、`connect-timeout`、`handshake-timeout`、`liveness-timeout`、`suspended-dial`、`protocol-blocked`。
  - 安全/凭据：`authentication-rejected`、`token-unavailable`、`token-rejected`。
  - 主机/配对：`pairing-started`（可选）、`host-removed`。
  - 兼容 Android `ConnectionDiagnosticCode`（`connection-log-types.ts`）并为本项目新增 `app-foreground/app-backgrounded/network-unavailable/token-unavailable/protocol-blocked`；新增码必须写入本表。
- 写入模块：`HostConnectionManager`（连接/重试/状态）、连接 socket 层（关闭/超时/鉴权）、`EntryAbility`（前后台）、网络监听（M3-06）、主机移除流程（M3-05 清理）、配对服务（可选）。**不写**终端输出、输入内容、完整 URL 路径、令牌、公钥、配对码。
- 脱敏（对照 `mobile/src/diagnostics/connection-log-redaction.ts`，并追加 M3 要求）：
  - 键值/赋值：`deviceToken|resumeToken|authorization|credential|token|publicKeyB64`（含 JSON/引号/未闭合变体）→ `[redacted]`；`Bearer` 值一并替换。
  - 查询参数：`?token=|credential=|resumeToken=|deviceToken=` → `[redacted]`。
  - URL userinfo：`wss?://user:pass@host` → `wss?://[redacted]@host`。
  - 追加：`pairingCode|pairCode|配对码` 的值；`/Users/<name>`、`/home/<name>`、`C:\Users\<name>` 中的用户名 → `[user]`；主机公钥全文（含 base64 片段）→ `[redacted-key]`。
  - **落盘前脱敏**，报告生成时再次脱敏；日志内容不得含终端输出/输入。
- 报告：本地生成（见 §13.3），不默认联网；复制/分享内容与页面一致。

### 13.3 排障检查项、报告与关于（M3-05）

- 排障检查（与 B1-19 状态一一对应）：
  1. **已配对主机**：读取 Preferences 主机列表；≥1 pass（显示台数），0 fail（提示扫码配对），读取失败 warn（“无法读取主机数据”）。
  2. **系统网络**：`connection.getDefaultNet()`（@since 8）+ `getNetCapabilities`（@since 8；需 `ohos.permission.GET_NETWORK_INFO`）判断 `NET_CAPABILITY_INTERNET`；无默认网 fail，权限/API 失败 warn。**不请求 dns.google**（D-005）。
  3. **主机可达性**：逐台对 endpoint 建 WebSocket，4 s 超时（Android `host-reachability.ts`）；open pass，error/timeout fail；Tailscale 地址显示检查 Tailscale；只探测，不完成加密握手。
- 状态：idle→running（可取消）→done（全通过/问题数）；无主机 empty；读取失败 warn；单主机失败 error；离开页面取消运行。检查结果不写入连接日志（或仅写不含敏感值的事件，按 M3-05 决定）。
- 报告（本地）：应用版本/平台、协议版本、主机名（脱敏）、endpoint 主机、状态/重连次数/最近连接、可能原因/下一步、最近事件；单条 ≤2 KiB、整体 ≤64 KiB（沿用 Android `connection-diagnostics-report.ts` / `connection-diagnostics-submission.ts`）；不含 token/hash/终端内容。**发送/分享去向待 D-005 裁决**；推荐复制 + 系统分享，不 POST `https://orca.dev/v1/feedback`。
- 常见问题详情内容：沿用 Android `troubleshoot-common-issues.tsx` 的 7 组（Wi-Fi/子网、端口防火墙、桌面未运行、超时、Tailscale、其他 VPN、通知），按当前 endpoint 端口生成防火墙条目；鸿蒙平台说明需按实际系统文案核对。详情页为静态步骤列表，无网络请求。
- 关于页：版本 `bundleManager.getBundleInfoForSelf(GET_BUNDLE_INFO_DEFAULT)`（@since 9）读取 `versionName`/`versionCode`；链接 `https://orca.dev`、`https://github.com/stablyai/orca`、`https://x.com/orca_build`；`UIAbilityContext.openLink`（@since 12）；失败提示“无法打开链接，请重试”。不含更新检查（M6）。
- 设置首页隐私/支持链接：`https://orca.dev/privacy`、`https://github.com/stablyai/orca/issues`；失败同样提示。

### 13.4 设计问题、文案与已采纳口径（2026-12-05）

1. **B1-21 报告去向（D-005 a，已采纳 A）**：本地生成脱敏报告 + 复制/系统分享，不访问 Orca 生产地址；`向 Orca 发送报告` 改 `分享报告`，`submitting/sent/failed` 改为复制/分享结果，记设计偏差。
2. **B1-19 互联网检查（D-005 b，已采纳 A）**：系统网络状态，不用 `dns.google`；保留主机 WebSocket 可达性。
3. **后台策略（D-005 c，已采纳 A）**：不申请长时后台/保活；回前台立即检查重连；网络变化主动断开重连；锁屏令牌不可读时不重连；遵循 PRD HM-F02 韧性规则。
4. **设置首页 P1/P2 入口**：设计稿显示通知/语音/聊天/浏览器全部行。建议按 D-002 保留行但禁用/提示“后续版本支持”（通知 M5，聊天/语音/浏览器 P1/P2）；不打开空白页。已采纳：保留行并以“后续版本支持”提示，不隐藏。
5. **开发自检页入口**：齿轮改为设置后，建议设置首页底部增加仅调试构建可见的“开发自检”行；发布构建不显示；M6 删除。已采纳：设置首页底部、仅调试构建可见。
6. **B1-17/B1-18 与 M2 字号弹层**：同一 `orca:terminalTextScale`；B1-13 只改字号，B1-17 增加字体/行距/字重；两处写入需同一 `subscribe`/刷新，禁止双份 key。按主机“离开应用时”用 `terminal.get/setAutoRestoreFit`（API.md 2.9.3），不是手机偏好。
7. **B1-16 语言项数量**：设计稿含 8 种语言；首期只显示系统/English/简体中文，属有意偏差，需在 design/README 第 3 节记偏差。
8. **B1-17 无主机空态**：建议保留字体/字号编辑与示例预览，仅“离开应用时”主机区显示“配对电脑后可设置”，避免把本地设置锁死；已采纳：本地字体/字号编辑保留，按主机区显示“配对电脑后可设置”。
9. **B1-21 复制/分享文案**：已采纳：按钮“复制报告”+“分享报告”，页脚保留“已脱敏…”；`submitting/error` 仅用于复制/分享失败。
10. **外部链接与版本**：关于/隐私/支持链接固定清单；版本从 `bundleManager` 读取；打开失败提示；不检查应用更新（M6）。

### 13.5 源码与 SDK 依据

- Android：`mobile/src/settings/mobile-settings-menu-items.ts`、`appearance-settings-screen.tsx`、`ui-language-settings-section.tsx`、`about-screen.tsx`；`src/diagnostics/connection-log-redaction.ts`、`connection/connection-log-types.ts`、`connection-log-buffer.ts`、`persisted-connection-log-store.ts`、`use-troubleshoot-diagnostics.ts`、`troubleshoot-common-issues.tsx`、`connection-diagnostics-report.ts`、`connection-diagnostics-submission.ts`；`src/terminal/preferences/settings/TerminalFontSettings.tsx`、`src/terminal/shortcuts/settings/TerminalShortcutSettings.tsx`、`terminal-accessory-layout.ts`、`terminal-custom-keys.ts`。
- SDK：`@ohos.i18n.d.ts`（`System.setAppPreferredLanguage` @since 11、`getSystemLanguage` @since 9）；`ApplicationContext.d.ts`（`setLanguage` @since 11、`setColorMode` @since 11、`on('environment')` @since 9）；`@ohos.net.connection.d.ts`（`getDefaultNet`/`getNetCapabilities` @since 8、`on` 网络事件 @since 8；`GET_NETWORK_INFO`）；`@ohos.bundle.bundleManager.d.ts`（`getBundleInfoForSelf` @since 9）；`UIAbilityContext.d.ts`（`openLink` @since 12）；`UIAbility.d.ts`（`onForeground/onBackground`）。
- 未核实：`ApplicationContext.setLanguage` 后 ArkUI 是否立即重解析 `$r` 资源；`setColorMode` 是否跨重启保留（M3-02/03 实测）；网络监听 `register` 的具体 @since 以 SDK 声明为准；`terminal.getAutoRestoreFit/setAutoRestoreFit` 的宿主端实现/权限需 M3-04 真实桌面验证。


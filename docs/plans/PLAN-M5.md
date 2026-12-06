# M5 实施计划：通知与状态提醒（HM-F05）

> 状态：**v0.5，2026-12-06；M5-01、M5-02 已验收；D-007 已采纳；M5-03 按 R-05/D-007 不执行；M5 里程碑完成。**
> 负责人：用户（R-05 结论确认、审批与放行）；主会话 agent（编写提示词、复核交付）；外部执行 agent（按提示词执行）。
> 全项目路线：[PLAN-ROADMAP.md](../PLAN-ROADMAP.md)。本文件只细化 M5，不另抄总路线。
> 被迁移代码 `../../mobile/`、orca 主仓与 `../spikes/` 只读；本目录为 Git 仓库。

## 0. 与路线图的核对

沿用 [PLAN-ROADMAP.md](../PLAN-ROADMAP.md) 第 2 节既有编号（`M5-01` 至 `M5-03`），不改动编号：

- `M5-01`：推送方案落盘与通知契约细化（仅文档，不改业务代码/工程配置/依赖）
- `M5-02`：通知开启引导、通知设置页（B1-14）、前台连接内状态提醒与点击跳转
- `M5-03`：Push Kit 注册、令牌上报、远程推送接收与点击跳转（**条件任务：仅 R-05 通过且具备 AGC/签名条件时执行**；若 R-05 不通过，按 D-002 明确记为“不执行/留后续”，不伪造远程推送）

## 1. 目标、范围与授权

- **目标**：当已配对主机上的 agent 进入“需要用户输入/授权”或“任务完成/失败”状态时，用户能及时收到清晰提醒并一键进入对应会话；同时提供符合设计稿 B1-14 / B1-02 的通知引导、系统通知权限接入、投递偏好开关与测试通知能力。
- **范围**：
  - HM-F05（通知开启引导、通知设置、投递规则、测试通知、前台状态提醒与本地通知、点击跳转至会话）；设计稿 B1-14（通知开启引导 / 通知设置）与 B1-02 步骤 2（补齐系统通知授权）。
  - 双轨交付策略（依据 [decisions.md](../decisions.md) D-002）：
    - **无论 R-05 结果如何（M5-02 必做）**：完成系统通知权限授权（Notification Kit）、通知引导与设置页（B1-14）、基于当前已连主机（直连或 Relay）的前台状态边沿检测提醒（应用内提醒横幅 / 本地系统通知 + 桌面角标）、“测试通知”本地验证、以及点击提醒直达目标主机工作区会话（含主机离线/凭据失效回退）。
    - **仅当 R-05 通过时（M5-03 条件执行）**：接入 Push Kit 获取 Push Token、对接桌面端 `notifications.registerPush` / `notifications.unregisterPush` / `notifications.testPush`、移除主机时先注销推送、处理后台远程推送点击跳转与撤回（dismiss）。
- **不包含**：
  - 独立的应用内历史通知收件箱（见第 2 节与 [design/README.md](../design/README.md) 第 5 节问题 2：Android 亦无收件箱，历史通知由系统通知中心承载；本项在 M5-01 交用户正式确认）。
  - 后台长时保活 WebSocket 模拟推送（明确禁止：违反 D-005 后台策略，且不得伪造后台推送）。
  - 桌面端/云网关源码改动（默认禁止修改 `../../src/` 与网关；仅当 R-05 通过且用户另行书面授权时，才由独立任务处理主仓契约变更）。
  - Chat UI / Bots 访问审批卡片跳转（HM-F06 / HM-F14，留后续里程碑；M5 跳转统一落到工作区会话页或主机页）。
- **前置依赖与强制确认**：
  - 已完成前置：M0–M4 均已验收（[PLAN-M4.md](PLAN-M4.md)）；逻辑连接层（直连 + Relay）与会话页路由（`SessionPage`）已就绪。
  - **待用户裁决（M5-01 关键输入）**：R-05 推送网关结论（Orca 云推送网关是否计划支持鸿蒙 Push Kit，以及是否允许改主仓推送平台枚举）、设计问题 2（不另建应用内通知收件箱）。

## 2. 前置资料与现状

| 资料 | 路径与版本 | 本里程碑用途 |
| --- | --- | --- |
| 路线图与前序计划 | [PLAN-ROADMAP.md](../PLAN-ROADMAP.md)、[PLAN-M1.md](PLAN-M1.md)、[PLAN-M2.md](PLAN-M2.md)、[PLAN-M4.md](PLAN-M4.md) | 会话页路由、逻辑连接层、引导占位、移除主机钩子 |
| 决策记录 | [decisions.md](../decisions.md) D-002、D-005 | R-05 不通过时 HM-F05 降级为前台状态提醒、不伪造推送；不做后台长时保活 |
| 设计稿与问题 | [design/README.md](../design/README.md) B1-02、B1-14、第 5 节问题 2 | 通知开启引导与通知设置页 6 态（normal/optin/loading/empty/submitting/error）及收件箱形态问题 |
| 协议与存储 | [API.md](../API.md)、[数据库设计.md](../数据库设计.md) 第 3、5 节 | 推送注册/注销/测试 RPC（M5-01 补齐）、通知偏好键、移除主机清理顺序 |
| 技术设计 | [技术设计.md](../技术设计.md) 第 2.2、7、10 节 | R-05 风险、Push Kit / Notification Kit 选型、质量门禁（含 G-HYGIENE / G-CI） |
| Android / 共享协议参照（只读） | `../../src/shared/notifications/mobile-push-contract.ts`、`../../mobile/src/notifications/`、`../../mobile/src/settings/notification-settings-screen.tsx` | 推送平台枚举、过滤规则、路由解析、查看时抑制、测试通知、去重与撤回语义 |

已核实的现状（2026-12-06，依据主仓只读源码、当前鸿蒙工程与 API 26 SDK 声明）：

| 事实 | 依据 | 对 M5 的影响 |
| --- | --- | --- |
| **主仓推送契约目前不含鸿蒙平台**：`MOBILE_PUSH_PLATFORMS = ['ios', 'android'] as const`，且云推送网关契约（`cloud/packages/push-contract`）不在本仓库内 | `../../src/shared/notifications/mobile-push-contract.ts:1-11` | **R-05 核心事实**：在不改桌面端与云网关的前提下，鸿蒙无法直接复用 `notifications.registerPush` 做后台远程推送；M5-01 必须给出明确 R-05 结论（降级方案 vs 网关扩展前提） |
| **Notification Kit（本地通知/权限/角标）API 在 SDK 中完整可用，无需签名或云网关**：`requestEnableNotification(context)`（@since 10）、`isNotificationEnabled()`（@since 11）、`publish`/`cancel`/`cancelAll`/`cancelGroup`（@since 9）、`setBadgeNumber`（@since 10） | `@kit.NotificationKit.d.ts`、`@ohos.notificationManager.d.ts:116-886` | **M5-02 零外部阻塞**：可在当前未签名工程与模拟器上完整验证通知权限弹窗、系统关闭态提示、本地状态通知、测试通知、角标与点击跳转 |
| **Push Kit（远程推送）强依赖 AGC 应用身份与正式签名**：`pushService.getToken()`（@since 4.0.0(10)）在未开通 Push 权益或非正式身份时报 `1000900010` / `1000900012` / `1000900014` | `@kit.PushKit.d.ts`、`@hms.core.push.pushService.d.ts:78-100` | 即使 R-05 网关通过，M5-03 的真实 Push Token 获取仍需 M6-01 级的正式 `bundleName`、签名与 AGC Push 权益配置，模拟器通常不支持真实远程下发 |
| **Android 通知页无历史收件箱**：`notification-settings-screen.tsx` 实为“总开关 + 投递规则（仅电脑离开 / 仅需输入 / 声音 / 查看当前会话时抑制）+ 测试通知”；偏好键为 `orca:notificationDeliveryPreferences` 与总开关 | `mobile/src/settings/notification-settings-screen.tsx`、`notification-delivery-preferences.ts:5-18`、[design/README.md](../design/README.md) 第 5 节问题 2 | 与设计稿 B1-14 完全一致；建议采纳设计问题 2 建议，不另建应用内收件箱 |
| **鸿蒙 B1-02 步骤 2 与 B1-15 通知入口均为占位**：`OnboardingPage.ets:46-55` 点开启/跳过均直接延时结束；`SettingsPage.ets` 点“通知”仅提示“后续版本支持” | `entry/src/main/ets/features/onboarding/OnboardingPage.ets:46-55`、`features/settings/SettingsPage.ets` | M5-02 直接接通这两处入口，补齐持久化与系统权限同步（从系统设置返回前台自动刷新状态） |
| **前台状态数据源与跳转目标已就绪**：`WorktreeStore.ets` 通过 `LogicalRpcClient`（直连/Relay 透明）每 3 s 刷新跨主机工作区与 agent 状态；`HomeFrame.ets` 已具备 `SessionParam` 会话路由 | `features/worktrees/WorktreeStore.ets`、`features/home/HomeFrame.ets`、`features/terminal/SessionPage.ets` | M5-02 可基于 `WorktreeStore` 的状态边沿变化（`working → waiting/permission/blocked` 或 `working → done/failed`）驱动前台状态提醒与本地通知，首次加载基线不误报 |
| **移除主机链路尚未调用推送注销**：`HostRemoval.ets` 当前清理主机/Relay 资产与日志 | `entry/src/main/ets/features/hosts/HostRemoval.ets`、[数据库设计.md](../数据库设计.md) 第 5 节 | 若 M5-03 执行，需在 `HostRemoval.ets` 前置 `notifications.unregisterPush`（超时/离线不阻断本地移除）；M5-02 也需在移除主机时撤回该主机的本地未读通知并清理内存状态基线 |

## 3. 任务清单

| 编号 | 目标与范围 | 前置 | 交付物 | 验收要点 | 状态 |
| --- | --- | --- | --- | --- | --- |
| M5-01 | 推送方案落盘与通知契约细化：记录 R-05 结论并定稿 HM-F05 优先级与执行分支（走 M5-02 前台提醒收尾，还是继续 M5-03 远程推送）；补齐 PRD HM-F05（B1-14 / B1-02 步骤 2 各状态、前台状态提醒触发/抑制/去重/点击跳转规则、异常处理与验收）、API.md §2.11（`notifications.registerPush` / `unregisterPush` / `testPush` 及 R-05 缺口说明）、数据库设计 §3.3（通知开关与投递偏好键、默认值、迁移与移除主机清理）、技术设计（Notification Kit / Push Kit 选型与 R-05 落盘）；确认设计问题 2（无收件箱）与必要决策 D-007 | M4 验收；用户确认本计划并给出 R-05 方向 | 更新 [PRD.md](../PRD.md)（HM-F05）、[API.md](../API.md)（§2.11）、[数据库设计.md](../数据库设计.md)（§3.3）、[技术设计.md](../技术设计.md)（第 2.2/7 节）、本文件 §13；必要时新增 D-007 提议 | 只读文档即可实施 M5-02（及条件性 M5-03）；R-05 结论、D-002 降级边界与设计问题 2 均有明确书面裁决；每条结论注明 Android 源码或鸿蒙 SDK 依据；用户确认 | 已验收（2026-12-06） |
| M5-02 | 通知开启引导、通知设置（B1-14）、前台状态提醒与点击跳转：实现通知偏好存储与系统通知权限服务（`NotificationKit`）；接通 B1-02 步骤 2 系统授权与持久化；实现 B1-14 通知设置页（总开关、投递规则开关、系统禁用引导、测试通知、加载/空/提交/错误态）并接入设置首页入口；实现前台连接内状态变化检测器（边沿触发、去重、查看当前会话抑制、`onlyWhenAgentNeedsInput` 过滤、应用内横幅 + 本地系统通知 + 角标同步）；实现点击通知（含 `WantAgent` 经 `EntryAbility`）直达目标主机工作区会话及主机移除/凭据异常回退 | M5-01 验收 | `core/notifications/`（权限/偏好/状态变化检测/本地通知发布与路由）、`features/notifications/`（B1-14 页面）、`OnboardingPage` / `SettingsPage` / `HomeFrame` / `EntryAbility` / `HostRemoval` 集成、多语言资源（`base`/`en_US`）、本地单测（状态边沿检测、抑制、去重、路由解析、偏好读写）与设备截图证据 | 本地单测、G-HYGIENE、G-BUILD、G-CI 全过；B1-14 与 B1-02 步骤 2 与设计稿浅/深两版逐状态比对一致；开启通知后，模拟或真实桌面 agent 进入“需要我/完成”在前台立即收到提醒，当前正在查看同一会话时不重复提醒，点击提醒进入对应会话；关闭系统通知权限时正确显示禁用引导；测试通知可触发并验证 | 已验收（2026-12-06） |
| M5-03 | Push Kit 注册、令牌上报、后台推送点击跳转与注销（**条件任务：仅 R-05 通过、主仓/网关支持鸿蒙平台且具备 AGC 签名条件时放行**）：接入 `@kit.PushKit` 获取与监听 `tokenUpdate`；实现 `notifications.registerPush` / `unregisterPush` / `testPush` 与租约续期；处理后台点击推送冷/热启动进入对应会话与远程 dismiss 撤回；在移除主机流程中接入注销 | M5-02 验收；**R-05 通过**；AGC Push 权益与签名就绪 | `core/notifications/PushKitRegistration.ets`、RPC 注册/续期/注销/测试、真机后台推送证据 | 真机切后台或杀进程后收到 agent 完成 / 需要输入远程推送，点击直达对应会话；移除主机后不再收到该主机推送；若 R-05 不通过，本任务记为“跳过（按 D-002 降级）”，不伪造验收 | 不执行（R-05 不通过，D-007） |

## 4. 依赖与汇合点

- **顺序**：`M5-01 → M5-02 → (条件) M5-03`，逐项验收并明确放行，不并行启动。
- **向上承接**：
  - 复用 M1 的 `OnboardingPage`（B1-02 步骤 2 占位）、`HostRemoval`、`HomeFrame` 导航栈与 `EntryAbility` 的 `onCreate` / `onNewWant` 路由分发。
  - 复用 M2 的 `SessionPage`（`SessionParam`）作为通知点击的目标会话落点，并向通知抑制器上报当前正在查看的 `(hostId, worktreeId)`。
  - 复用 M3 的 `SettingsPage`（B1-15“通知”行）、`AppI18n`（新增文案同步写入 `base`/`en_US`，并通过 `check-ci-hygiene.mjs` 键一致性校验）与 `PreferencesKeyValueStore`。
  - 复用 M4 的 `LogicalRpcClient` 与 `WorktreeStore`，使前台状态提醒天然兼容直连与 Relay 两种路径。
- **向下交接**：
  - 交给 M6：通知权限说明与隐私声明写入 [发布清单.md](../发布清单.md)；若 R-05 未通过而跳过 M5-03，在 M6 发布说明中明确标注“当前版本提供前台状态提醒与本地通知，后台云推送待网关支持”。

## 5. 交付边界

- **不新增 ohpm 依赖**：本地通知与权限使用系统 `@kit.NotificationKit`，远程推送（仅 M5-03）使用系统 `@kit.PushKit`。
- **不修改 `../../mobile/`、`../../src/` 与云推送网关**：除非 R-05 明确通过且用户单独书面授权改动主仓 `mobile-push-contract.ts` 及桌面端注册校验。
- **严禁伪造推送与后台保活**：R-05 不通过时严格按 D-002 交付前台状态提醒与本地通知，不在文案或 UI 中宣称“支持离线/后台云推送”，不申请长时后台任务保活 WebSocket。
- **隐私与日志**：Push Token（若启用 M5-03）、设备令牌、终端敏感内容不得写入连接日志、普通 hilog 或测试夹具；本地通知正文只展示脱敏的机器名、工作区名与状态摘要，不泄漏终端命令与凭据。

## 6. 质量门禁

- 继承 [技术设计.md](../技术设计.md) 第 10 节与 [CLAUDE.md](../../CLAUDE.md) 第 8 节：`G-BUILD`、`G-TEST`、`G-HYGIENE`、`G-CI`（[.github/workflows/ci.yml](../../.github/workflows/ci.yml)）、`G-LINT`（仅 IDE）。
- **M5-01**：文档交接自查（未参与讨论的实现者只读 PRD / API / 数据库设计 / 本计划即可实施 M5-02），UTF-8 无 BOM、相对链接、Markdown 表格列数检查通过。
- **M5-02**：
  - 本地单测先行覆盖：状态边沿检测（首次基线不误报、`working → waiting/done/failed` 触发、重复轮询去重）、查看中抑制（`suppressWhileViewing`）、`onlyWhenAgentNeedsInput` 过滤、路由解析（正常会话 / 未知主机忽略 / 凭据缺失跳重配 / 暂不可用回首页）、偏好读写与损坏回退。
  - 必须通过 `HM-TOKENS`、`HM-HYGIENE`、`HM-TEST`（`hvigorw test` + `assert-test-result.mjs`）、`HM-BUILD` 与 GitHub Actions `G-CI`。
  - 设备验证与设计稿比对：B1-14 全部状态（`normal`/`optin`/`loading`/`empty`/`submitting`/`error`）与 B1-02 步骤 2 浅/深两版截图比对；真实/Mock 状态变化触发本地通知并点击跳转验证。
- **M5-03（仅 R-05 通过时）**：必须以带正式签名的真机后台实测为准，不以模拟器或本地通知代替远程推送验收。

## 7. 风险与未决问题

| 风险 / 问题 | 影响 | 建议（待用户确认 / M5-01 裁决） |
| --- | --- | --- |
| **R-05：Orca 推送网关是否支持鸿蒙 Push Kit，及是否授权改动主仓平台枚举**（核心分支） | 决定 M5-03 是否执行，以及 HM-F05 在首期是“完整后台推送”还是按 D-002 降级为“前台状态提醒 + 本地通知” | 请用户明确 R-05 现状：① 若网关暂不支持鸿蒙（或本期不改主仓/网关），则按 D-002 确认 R-05 不通过，M5 交付 M5-01 + M5-02（前台提醒与本地通知），M5-03 正式标为跳过留后续；② 若网关已支持或计划同步扩展，则说明对接接口与授权范围 |
| **设计问题 2：通知页是否另建应用内历史通知收件箱**（[design/README.md](../design/README.md) 第 5 节） | 影响 B1-14 架构与是否需要持久化通知列表 | 建议采纳设计稿与 Android 现状一致的方案：**不另建应用内通知收件箱**，B1-14 为通知总开关 + 投递规则 + 测试通知页，历史提醒由系统通知中心承载 |
| **R-05 不通过时，B1-14 中 `onlyWhenDesktopAway` 与“测试通知”语义偏差** | `onlyWhenDesktopAway` 依赖桌面端推送网关判断桌面空闲；`notifications.testPush` 依赖已注册远程推送路由 | **M5-01 已定**：`notifications.subscribe` 提供 `desktopAway`，流模式可用；旧宿主降级模式禁用该行并提示“当前主机不支持桌面离开检测”；测试通知使用本地 `publish`（不调用 `testPush`），不欺骗用户 |
| **WorktreeStore 3 s 轮询与首次加载误报** | 直接对当前快照弹提醒会导致每次启动/重连把已有 `waiting`/`done` 工作区全部弹一遍 | 状态变化检测器必须维护每主机每工作区的上一次基线快照：首次加载或重连首帧只建基线不触发提醒，仅当状态发生有效边沿跃迁（如 `working → waiting/permission/blocked/done/failed`）时才提醒 |
| **系统通知权限被拒绝后的跳转体验** | HarmonyOS `requestEnableNotification` 拒绝一次后不可重复弹窗，需引导去系统设置 | M5-01 核实 `UIAbilityContext.startAbility` 跳系统应用通知设置页的 Want 参数；回前台时通过 `isNotificationEnabled()` 自动刷新开关态 |
| **本地通知点击唤起（`WantAgent`）的冷启动与热启动路由** | 模拟器上点击系统通知拉起 `EntryAbility` 时，可能走 `onCreate` 或 `onNewWant`，且主机列表/连接可能尚未初始化完成 | 采用与 `orca://pair` 深链接相同的待消费路由队列模式（`PairingIntake` 思路）：先入队目标 `{ hostId, worktreeId }`，待 `HomeFrame` 完成主机目录加载后再消费并跳转 |
| **M5-03 对 M6-01 正式签名与 AGC 权益的反向依赖** | `pushService.getToken()` 在模板包名/未签名环境下必报 `1000900010` / `1000900012` | 若 R-05 通过，需提前安排正式 `bundleName`、签名与 AGC Push 开通，或将 M5-03 真机验证挂钩到 M6-01 签名落地后 |

## 8. 批准记录

| 批准标识 | 内容与范围 | 依据和时间 | 限制 | 影响任务 |
| --- | --- | --- | --- | --- |
| A-M5-PLAN | 确认 PLAN-M5；R-05 按 D-002 降级（网关暂不支持鸿蒙）；设计问题 2 采纳“不另建应用内收件箱”；只放行 M5-01 | 用户 2026-12-06 回复“可以执行M5计划了” | M5-01 仅文档；M5-02 起未放行；M5-03 条件任务不执行；不访问生产推送网关 | M5-01 |
| A-M5-01 | 确认 M5-01 与 D-007；放行 M5-02 | 用户 2026-12-06 回复“按建议来，确认 M5-01 和 D-007，放行 M5-02” | M5-02 仅前台提醒/本地通知/通知设置；M5-03 条件任务不执行；真实设备验证待回填 | M5-02 |

## 9. M5-01 精确执行说明（放行后）

- **目标**：定稿 R-05 结论与 HM-F05 完整契约，使 M5-02（及条件性 M5-03）可只读权威文档直接实施，不临时决定权限流、提醒触发条件、偏差文案或偏好键。
- **只写文档，不写业务代码、不改工程配置、不新增 ohpm 依赖、不访问生产推送网关**。
- **产出**：
  1. [技术设计.md](../技术设计.md) 更新：
     - 第 7 节 `R-05` 写入用户确认的正式结论与证据；
     - 第 2.2 节“推送/通知”行落盘 Notification Kit（`@ohos.notificationManager` 各 API 与 `@since`）及 Push Kit（`@kit.PushKit` 前置限制）。
  2. [PRD.md](../PRD.md) 增补 HM-F05 完整需求契约：
     - B1-02 步骤 2（首次引导通知步骤）与 B1-14（通知设置）的入口、6 态表现、异常与验收；
     - 前台连接内状态提醒规则：触发状态边沿、首次加载不误报、去重、查看当前会话抑制、`onlyWhenAgentNeedsInput` 与声音过滤、角标更新规则、测试通知行为、点击通知冷/热启动跳转与主机移除/凭据异常回退；
     - 若 R-05 不通过，明确记录 B1-14 的降级偏差（文案不宣称后台云推送、`onlyWhenDesktopAway` 处置）。
  3. [API.md](../API.md) 增补 §2.11（通知与推送契约对照）：
     - 对照 `mobile-push-contract.ts` 记录 `notifications.registerPush`、`notifications.unregisterPush`、`notifications.testPush` 参数/结果/错误码，以及鸿蒙平台枚举现状与 R-05 结论。
  4. [数据库设计.md](../数据库设计.md) 增补 §3.3（通知偏好存储）：
     - 总开关与引导完成标记键（对齐 Android `orca:pushNotificationsEnabled` 语义：`null`=未引导、`true`/`false`=用户选择）；
     - 投递偏好键 `orca:notificationDeliveryPreferences`（JSON 字段、默认值、损坏回退）；
     - 移除主机时清理对应主机通知状态基线与本地已发通知（及条件性推送注销）。
  5. 如涉及 R-05 降级策略与 B1-14 偏差取舍，按模板在 [decisions.md](../decisions.md) 新增 `D-007` 提议（未经用户确认不得标“已采纳”）。
- **验证**：未参与讨论的实现者只读 PRD / API / 数据库设计 / 技术设计 / 本文件即可确定 M5-02 的全部状态、偏好、触发逻辑、路由回退与验收；自查结论写入第 10 节。
- **完成条件**：用户审阅并确认 M5-01 文档产出与 R-05/D-007 裁决。

## 10. 审查、质量门禁与异常记录

| 任务 | 产物与范围 | 自查 / 独立审查 | 发现与严重性 | 修复与证据 | 轮次 | 用户需确认 | 状态 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| M5-01 | PRD HM-F05、API §2.11、数据库设计 §3.3、技术设计 §2.2/§4.9/§7、decisions D-007、本文件 §13 | 自查（执行 agent，2026-12-06）；用户 2026-12-06 验收 | 无阻断。D-007 已采纳；通知流/WantAgent/权限/角标需 M5-02 设备验证 | 见 §13 | 0 | — | 已验收（2026-12-06） |
| M5-02 | `core/notifications`（策略/偏好/本地通知/路由）、`features/notifications`（B1-14/状态边沿/协调器）、B1-02/Settings/HomeFrame/EntryAbility/Session/HostRemoval 集成、352 条多语言键、3 个测试文件 | 自查（执行 agent，2026-12-06）；用户 2026-12-06 验收（本地门禁） | 无阻断。设备验证与视觉比对留后续复测 | 见 §14 | 0 | — | 已验收（2026-12-06） |
| M5-03 | 条件任务（依赖 R-05） | — | — | — | — | — | 不执行（R-05 不通过，D-007） |

## 11. 恢复入口与账本

### 下次会话先读

- 当前里程碑：M5 完成（M5-01、M5-02 已验收；M5-03 按 R-05/D-007 不执行）；M0–M4 已全部验收（2026-12-06）。
- 当前任务：无进行中任务；M6 发布准备未规划/未放行。
- 文件基线：Git `main` 提交 `ad96b2a`（M5 已提交并推送）；工作区干净。
- 待用户处理：M5 里程碑确认；M6 规划放行；是否提交 M5 改动。

| 时间 | 任务与状态变化 | 文件 / 交接产物 | 验证与证据 | 亲测状态与用户反馈 | 候选下一任务 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-06 | 建立 PLAN-M5 草案；待确认 | 本文件；[PLAN-ROADMAP.md](../PLAN-ROADMAP.md) 与 [CLAUDE.md](../../CLAUDE.md) 状态行 | 依据 M4 验收记录、D-002/D-005、设计稿 B1-02/B1-14、主仓 `mobile-push-contract.ts` 与 `mobile/src/notifications/`、API 26 NotificationKit/PushKit SDK 声明核实 | — | M5-01（未放行） |
| 2026-12-06 | 用户确认 PLAN-M5、放行 M5-01（A-M5-PLAN） | 本文件第 3、8、10、11 节 | 用户回复“可以执行M5计划了”；R-05 按 D-002 降级、设计问题 2 采纳建议 | — | M5-01 进行中；M5-02 未放行 |
| 2026-12-06 | M5-01 交付：R-05 结论与通知契约 | PRD HM-F05、API §2.11、数据库设计 §3.3、技术设计 §2.2/§4.9/§7、decisions D-007、本文件 §13 | 链接/表格/UTF-8 自查；未改代码/配置/依赖，未访问推送网关 | — | M5-01 待确认；M5-02 未放行 |
| 2026-12-06 | 用户确认 M5-01 与 D-007，放行 M5-02（A-M5-01） | 本文件第 3、8、10、11 节；decisions D-007 已采纳 | 用户回复“按建议来，确认 M5-01 和 D-007，放行 M5-02” | — | M5-02 进行中 |
| 2026-12-06 | M5-02 交付：通知引导/设置、前台提醒、点击路由 | `core/notifications`、`features/notifications`、B1-02/Settings/HomeFrame/EntryAbility/Session/HostRemoval 集成、多语言资源、3 个测试文件、本文件 §14 | 本地 170/170、G-HYGIENE、G-BUILD exit 0；无设备连接 | 设备未测 | M5-02 待确认；M5 里程碑待验收 |
| 2026-12-06 | 用户验收 M5-02（本地门禁）并进入 M5 里程碑验收 | 本文件第 3、10、11、15 节；路线图/CLAUDE | 用户回复“B，验收 M5-02，进入 M5 里程碑验收” | 设备验证留后续复测 | M5 完成；M6 未放行 |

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

完成条件：M5-01、M5-02（及 R-05 通过时的 M5-03）全部验收；质量门禁（含 G-HYGIENE / G-CI）与设备/设计稿比对有实际证据；R-05 结论与通知契约已回写权威文档。

## 13. M5-01 契约细化结论（2026-12-06）

### 13.1 R-05 结论

- **事实**：`src/shared/notifications/mobile-push-contract.ts` 的 `MOBILE_PUSH_PLATFORMS` 仅 `['ios','android']`；云推送网关契约不在本仓库；用户未提供网关支持鸿蒙的计划或修改主仓/网关的书面授权。
- **结论**：R-05 按 **D-002 降级**——当前版本不接入远程推送。M5 交付 **M5-02 前台连接内状态提醒 + 本地系统通知 + 通知设置**；**M5-03 不执行**，保留为条件任务，待网关支持鸿蒙且用户另行授权后再规划。不得在 UI/文案/发布说明中宣称后台或离线云推送，不申请长时后台保活。
- **影响**：HM-F05 从“P0 远程推送”调整为“P1 前台提醒 + 本地通知”；M6 发布说明需注明后台云推送待网关支持。

### 13.2 通知来源与触发规则

- **首选来源：桌面通知流** `notifications.subscribe`（权限 `workspace`，手机在 allowlist 内）：
  - 参数 `{includeDesktopSuppressed:true}`；事件 `ready{subscriptionId,epoch}`、`notification`、`dismiss`、`end`。
  - `notification` 字段：`source`（`agent-task-complete`/`terminal-bell`/`test`/`plugin`）、`agentState`、`title`、`body`、`worktreeId?`、`paneKey?`、`executionHost?`、`notificationId?`、`notificationSeq?`、`notificationEpoch?`、`desktopAllowed?`、`desktopAway?`、`attentionKey?`、`emittedAt?`。
  - 该流同时覆盖终端 bell 与 plugin，且提供桌面抑制/离开信息；M5-02 优先使用它。
- **降级来源：`WorktreeStore` 状态边沿**（旧宿主不提供通知流或订阅失败时）：
  - 每 3 s 快照；首次加载建立基线，不因已有等待/完成状态误报。
  - `needs-input`：agent 从其他状态进入 `waiting`/`blocked`/`needs-input`；`finished`：从 `working` 进入 `done`/`failed`。
  - 降级模式没有 `desktopAway` 信号，`onlyWhenDesktopAway` 不生效；B1-14 对应行显示“当前主机不支持桌面离开检测”并禁用（见 D-007）。
- **过滤**（对齐 `allowsMobilePushDelivery`）：
  1. `desktopAllowed === false` → 丢弃；
  2. `onlyWhenDesktopAway === true` 且 `desktopAway === false` → 丢弃（仅流模式）；
  3. `onlyWhenAgentNeedsInput === true` 且来源 `agent-task-complete` 且映射状态不是 `needs-input` → 丢弃；
  4. `suppressWhileViewing === true` 且当前正在查看同一 `(hostId, worktreeId)`（`paneKey` 存在时一并比较）→ 丢弃；
  5. 声音开关只影响本地通知的 sound，不影响是否投递。
- **去重/冷却**：以 `notificationEpoch + notificationSeq`（无 seq 时用 `notificationId`）去重；同一 `attentionKey ?? worktreeId ?? 'global'` 5 s 内只投递一次（`NOTIFICATION_COOLDOWN_MS=5000`，最多保留 50 个 key）。`dismiss` 事件按同一身份取消本地通知。
- **角标**：本地通知发布后按当前已连接主机的 `needsYou` 总数 `setBadgeNumber`；关闭通知/移除主机/无主机时清零。M5-03 不执行，故无远程推送角标。
- **测试通知**：B1-14 使用本地 `publish` 生成测试通知（不依赖 RPC）；`notifications.testPush` 仅在 M5-03 启用时使用。
- **前台提醒形态**：以本地系统通知为主，不额外叠加应用内横幅（设计稿未定义横幅，避免同一事件双重提醒）；应用内仅更新角标与设置页状态。
- **点击跳转**：本地通知携带 `WantAgent` 参数 `{hostId, worktreeId, paneKey?, executionHost?}`；`EntryAbility.onCreate`/`onNewWant` 解析后延迟到 UI 就绪再导航到 `Session`；主机离线/凭据失效 → 主机页错误态；主机已移除 → 首页并提示。冷启动与热启动共用同一路由函数。

### 13.3 页面状态与文案（B1-02 / B1-14）

- **B1-02 步骤 2**：入口为首次引导；`normal`（说明 + 开启/跳过）、`submitting`（请求系统权限/保存）、`error`（保存失败）；开启调用 `requestEnableNotification(context)`，系统拒绝时显示引导但不阻断完成引导；跳过写入 `disabled`；两种选择都写入 `orca:pushNotificationsEnabled`。
- **B1-14** 六态：`normal`（已开启 + 投递规则）、`optin`（未开启，展示开启引导）、`loading`（读取偏好/权限）、`empty`（关闭后收起投递规则）、`submitting`（测试通知发送中）、`error`（系统通知被禁用或保存失败）。行：总开关、`onlyWhenDesktopAway`、`onlyWhenAgentNeedsInput`、`sound`、`suppressWhileViewing`、系统禁用提示 + 打开系统设置、测试通知。
- **R-05 偏差**：不建应用内历史收件箱（系统通知中心承载）；隐藏 Android “7 天未打开后暂停推送”的 footer（本地通知无此机制）；`onlyWhenDesktopAway` 在降级模式禁用并提示；文案不出现“后台/离线推送”。
- **权限**：`requestEnableNotification(context)`（@since 10）、`isNotificationEnabled()`（@since 11）、`openNotificationSettings(context)`（@since 13）；从系统设置返回前台后重新读取权限与开关。

### 13.4 偏好、清理与隐私

- 键：`orca:pushNotificationsEnabled`（字符串 `unset|enabled|disabled`，默认 `unset`）；`orca:notificationDeliveryPreferences`（JSON 四布尔，默认 `onlyWhenDesktopAway=true`、`onlyWhenAgentNeedsInput=false`、`sound=true`、`suppressWhileViewing=true`；损坏回退默认）；`orca:notificationWatermark.v1.<hostId>`（`{epoch,seq}`，用于 `getMissedSince` 去重，不把补发事件当新通知展示）。
- 移除主机：取消该主机的本地通知（按 WantAgent 参数或已投递映射）、删除 watermark/内存基线、更新角标；M5-03 启用时再前置 `notifications.unregisterPush`。
- 隐私：通知标题/正文只使用桌面事件已裁剪的文本或本地生成的机器名/工作区名/状态摘要；不包含终端命令、令牌、公钥或配对码。

### 13.5 API 与权限

- `notifications.subscribe` / `unsubscribe` / `getMissedSince`：权限 `workspace`；手机可用。
- `notifications.reportDesktopPresence` / `pushCoverage`：仅桌面 runtime 调用，手机不使用。
- `notifications.registerPush` / `testPush` / `unregisterPush`：权限 `pairing-admin`，仅 `clientKind=mobile` 且有 `pairedDeviceId`；平台枚举当前无 `harmonyos`，M5-03 条件不满足。
- 详细参数/结果/错误见 [API.md](../API.md) §2.11。

### 13.6 自查

- 自查结论：**条件性通过**。未参与讨论的实现者只读 PRD HM-F05、API §2.11、数据库设计 §3.3、技术设计 §2.2/§4.9/§7 与本文件，可确定 M5-02 的来源选择、触发/过滤/去重/抑制/角标/路由、B1-02/B1-14 状态、偏好键与移除清理。
- 仍需 M5-02 设备验证：`notifications.subscribe` 真实事件、WantAgent 冷/热启动、`requestEnableNotification`/系统设置返回、本地通知取消与角标、状态边沿降级。
- D-007 已采纳（2026-12-06）；若后续网关支持鸿蒙，需重新规划 M5-03 并更新文案/发布说明。

## 14. M5-02 交付记录（2026-12-06）

### 14.1 交付范围

- **`core/notifications/NotificationPolicy.ets`**：投递偏好、事件/撤回/路由解析、`desktopAllowed`/`onlyWhenDesktopAway`/`onlyWhenAgentNeedsInput`/`suppressWhileViewing` 过滤、5 s 冷却 + `epoch:seq` 去重、稳定本地通知 ID。
- **`core/notifications/NotificationPreferences.ets`**：`orca:pushNotificationsEnabled`（`unset|enabled|disabled`）、`orca:notificationDeliveryPreferences`、`orca:notificationWatermark.v1.<hostId>`、`orca:notificationDelivered.v1.<hostId>`；损坏回退。
- **`core/notifications/LocalNotifications.ets`**：Notification Kit 权限/打开系统设置/发布/取消/角标；`SOCIAL_COMMUNICATION`（有声）与 `OTHER_TYPES`（静音）槽位；WantAgent 路由参数。
- **`core/notifications/NotificationRouter.ets`**：EntryAbility 冷/热启动路由缓存与 HomeFrame 消费。
- **`features/notifications/StateEdgeDetector.ets`**：旧宿主降级状态边沿（首次基线、needs-input/finished、去重）。
- **`features/notifications/NotificationCoordinator.ets`**：桌面通知流优先 + 降级状态边沿、过滤/去重/抑制/角标/已投递 ID、移除主机清理、测试通知。
- **`features/notifications/NotificationSettingsPage.ets`**：B1-14 六态（normal/optin/loading/empty/submitting/error）、总开关、四项投递规则、系统禁用引导、测试通知。
- **集成**：B1-02 步骤 2（请求权限 + 持久化）、Settings 通知入口、HomeFrame 通知点击路由（Session/主机页/主机不存在提示）、EntryAbility Want 解析、SessionPage 查看会话抑制、HostRemoval 后清理本地通知。
- **多语言**：base/en_US 新增通知相关键（351 条一致）；B1-02 `m3_073` 文案改为前台提醒，移除后台推送承诺。
- **测试**：`NotificationPolicy`（5 例）、`NotificationPreferences`（4 例）、`StateEdgeDetector`（7 例）。

### 14.2 验证

| 项 | 结果 |
| --- | --- |
| 本地单测 | `Tests run: 170, Failure: 0, Error: 0, Pass: 170`；checker exit 0 |
| G-HYGIENE | 通过：352 条多语言键一致、484 文本、52 SVG、无敏感文件 |
| G-BUILD | exit 0，`BUILD SUCCESSFUL`；新增通知文件无 ArkTS 错误 |
| 设备/真实桌面 | **未执行**：当前无连接设备；权限弹窗、本地通知、角标、WantAgent 冷/热启动、真实通知流/降级均未设备验证 |

### 14.3 未验证与偏差

1. **设备验证缺口**：`requestEnableNotification`/系统设置返回、本地通知发布/取消/角标、WantAgent 冷/热启动、`notifications.subscribe` 真实事件与 `getMissedSince`、状态边沿降级。
2. **视觉比对**：B1-14 六态与 B1-02 步骤 2 未逐状态截图；实现按设计稿结构与令牌，但未做浅/深/320 vp 比对。
3. **B1-02 文案偏差**：`m3_073` 改为“已连接时提醒；当前版本不包含后台云推送”，与 Android 推送文案不同（D-007）。
4. **测试通知**：本地 `publish`；未调用 `notifications.testPush`（M5-03 条件不执行）。
5. **`onlyWhenDesktopAway`**：仅桌面通知流提供 `desktopAway` 时生效；降级模式禁用该行并提示。
6. **通知槽位**：有声/静音用 `SOCIAL_COMMUNICATION`/`OTHER_TYPES` 近似，未在真机验证声音差异。
7. **点击路由**：`paneKey`/`executionHost` 已携带，但 SessionPage 当前只按 `worktreeId` 打开默认会话，未精确到 pane；Want 参数在点击时是否完整透传需设备验证。
8. **前台限定**：通知流与本地提醒只在应用前台连接期间工作；后台/杀进程不推送（D-005），不得宣称后台提醒。
9. **单例生命周期**：`NotificationCoordinator` 由 `PairingRuntime` 创建并随应用生命周期存在，`stop()` 未调用；无多实例切换场景。

## 15. M5 里程碑验收记录（2026-12-06）

### 15.1 任务状态

| 任务 | 结果 | 验收依据 |
| --- | --- | --- |
| M5-01 | 已验收（2026-12-06） | 用户确认契约与 D-007；文档链接/表格/UTF-8 与 G-HYGIENE |
| M5-02 | 已验收（2026-12-06） | 本地 170/170、G-BUILD 0、G-HYGIENE；用户选择以本地门禁验收，设备验证留后续复测 |
| M5-03 | **不执行**（R-05 不通过，D-007） | 网关平台枚举无鸿蒙；未接入 Push Kit；不伪造远程推送 |

**M5 状态：完成**（按 D-002/D-007 的降级范围：前台提醒 + 本地通知 + 通知设置；无远程推送）。

### 15.2 最终门禁

- 本地单测：`Tests run: 170, Failure: 0, Error: 0, Pass: 170`；checker exit 0。
- G-BUILD：exit 0，`BUILD SUCCESSFUL`。
- G-HYGIENE：352 条多语言键一致、484 文本、52 SVG、无敏感文件。
- 设备/真实桌面：**未执行**（本轮无连接设备）。

### 15.3 已接受遗留项（不阻塞 M5）

1. 设备验证：通知权限弹窗/系统设置返回、本地通知发布/取消/角标、WantAgent 冷/热启动参数透传、真实 `notifications.subscribe` 与 `getMissedSince`、状态边沿降级。
2. 视觉比对：B1-14 六态与 B1-02 步骤 2 未逐状态截图；仅代码侧按设计稿结构与令牌实现。
3. 前台限定：通知流/本地提醒只在应用前台连接期间工作；后台/杀进程不推送（D-005）。
4. `onlyWhenDesktopAway` 仅流模式生效；降级模式禁用并提示。
5. 点击路由：`paneKey`/`executionHost` 已携带，SessionPage 目前只按 `worktreeId` 打开默认会话。
6. 测试通知为本地 `publish`；`notifications.testPush` 未使用（M5-03 不执行）。
7. 有声/静音槽位用 `SOCIAL_COMMUNICATION`/`OTHER_TYPES` 近似，未真机验证声音差异。

### 15.4 后续

- **M6（发布准备）未规划/未放行**：包名、签名、版本、图标、权限与隐私声明、全量回归与视觉验收、分发渠道。
- M5 改动已提交并推送（`ad96b2a`，2026-12-06）。

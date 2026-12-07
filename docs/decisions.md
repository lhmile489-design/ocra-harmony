# 重要决策记录

> 状态：D-001 至 D-009 已采纳（详见各条确认依据）。
> 仅记录以后需要解释“为什么这样选”的重要取舍，不追求记录数量。

少量决策可直接写在 PRD 或技术设计的相应章节；无需为了本文件存在而虚构决策。

## 使用规则

- 提议、已采纳、已否决、已替代分开，不把草案自动升级为结论。
- 采纳后更新相关权威正文，再记录原因、代价和影响。
- 被替代的记录保留历史并指向替代项，不继续作为隐藏的现行规则。
- 不保存完整对话、真实密钥或无关实现流水。
- 本文不是 agent 自主裁决的授权。记录为“建议”或“裁决”不能替代用户确认，也不能自行接受阻断风险。
- 质量门禁例外统一在技术设计维护批准、范围、责任人与到期条件；此处只引用原因，避免重复维护批准状态。

## 单条模板

### 待编号：决策标题

- 日期与状态：待填写。
- 背景与需要解决的问题：待填写。
- 已知事实、约束与不确定性：待填写。
- 备选方案及主要利弊：待填写。
- 结论与确认依据：待填写；未确认时保持提议状态。
- 原因、代价、适用条件与后续风险：待填写。
- 受影响的文档、接口、数据、代码、Skills 或计划：待填写。
- 正文同步情况、替代关系：待填写。

## 决策记录

### D-001：鸿蒙版迁移路线

- 日期与状态：2026-12-01，**已采纳**（路线 C 混合）。
- 确认依据：用户 2026-12-01 指示“方案你来选”，授权 agent 选定迁移方案；用户可随时推翻，推翻时按本记录回溯受影响资料。
- 背景与需要解决的问题：Android 版规模大（约 3242 个源文件、617 个可调用 RPC 方法），且已有“桌面下发移动 Web 页面包 + 原生壳”的机制；需要决定鸿蒙版怎么迁移。
- 已知事实与约束：用户要求 UI 与 Android 版基本一致，但界面组件使用鸿蒙组件（如沉浸光感悬浮 Tab）；设计稿将由另一个 agent 按 DESIGN.md 绘制。
- 备选方案：
  - A 全原生：所有页面含终端渲染全部用 ArkUI 重写。终端仿真器原生重写成本高、与桌面 xterm 行为难以一致，否决。
  - B 原生壳 + ArkWeb 页面包：页面由桌面下发的 Web 页面承载，无法使用 HDS 组件，也无法按鸿蒙设计稿绘制，与用户要求冲突，首期否决；作为后续长尾页面的可选手段保留。
  - C 混合：采纳。
- 结论：
  - 所有页面骨架、导航、列表、表单、弹层、设置用 ArkTS + ArkUI，系统级容器优先用 HDS 组件（HdsNavigation、HdsNavDestination、HdsTabs）并接入沉浸光感，不支持的设备按 DESIGN.md 降级。
  - 仅以下内容用 ArkWeb 承载：终端渲染（复用 Android 版的 xterm.js 终端引擎思路）、Mermaid / KaTeX 等富渲染块。
  - 首期不接入桌面下发的移动 Web 页面包；是否用于后续长尾页面另行决策。
  - 连接、加密、存储、推送注册全部在 ArkTS 侧实现，与现网桌面协议兼容。
- 原因：满足“原生鸿蒙 + 鸿蒙组件 + 与安卓版一致”的要求；终端这类高复杂度且与桌面强一致的部分复用 Web 引擎，降低风险。
- 代价与风险：页面需逐个用 ArkUI 重写，工作量随范围线性增长；ArkWeb 终端体验、加密兼容性仍需验证（技术设计 R-01、R-02、R-03）。若 R-01 加密无法在 ArkTS 侧兼容实现，本决策需重新评估。
- 受影响资料：技术设计第 2 节、DESIGN.md、PRD 第 4 节、CLAUDE.md Skills 索引、路线图。
- 正文同步情况：已同步技术设计、DESIGN.md、CLAUDE.md（2026-12-01）。

### D-002：首期范围

- 日期与状态：2026-12-01，**已采纳**。
- 确认依据：同 D-001 的用户授权。
- 结论：首期交付 PRD 中的 HM-F01 至 HM-F05、HM-F15、HM-F16。HM-F05 推送依赖 R-05：若推送网关不能支持鸿蒙平台，HM-F05 降为 P1，首期以前台连接内的状态提醒代替，不伪造推送。
- 设计范围比实施范围宽一档：设计稿同时覆盖 P1 页面，便于后续里程碑直接取用；P2 只画入口与空态。
- 原因：先保证“配对 → 看状态 → 回复 agent”的核心闭环，再按切片补齐对等功能。
- 受影响资料：PRD 第 4 节、DESIGN.md 第 10 节页面清单、路线图。

### D-003：状态管理与工程目录约定

- 日期与状态：2026-12-02，**已采纳**（M0-01 提出；用户 2026-12-02 回复“5 项决策都按你的建议来，放行 M0-02”，确认包括本决策在内的全部建议）。
- 背景与需要解决的问题：M0-03 起要建正式工程骨架，必须定状态管理模型（ArkUI V1 / V2 装饰器）与模块/目录约定，否则编码规范无法执行。
- 已知事实与约束：
  - SDK（API 26）同时提供 V1（@Component/@State/@Link/@Provide，@since 7）与 V2（@ComponentV2/@Local/@Param/@Event/@ObservedV2/@Trace，@since 12；AppStorageV2/PersistenceV2 @since 12）；两套装饰器不得在同一组件内混用；跨数据互操作只有 API 19+ 的 `UIUtils.makeV1Observed` / `enableV2Compatibility`。
  - 项目技能 `harmonyos-immersive-light` 的 HDS 示例统一用 V2；`harmonyos-arkui-app-architecture` 的架构示例是 V1，两者不同源。
  - HDS 组件（`@kit.UIDesignKit`）声明确认与状态管理无绑定；HdsNavigation/HdsNavDestination @since 5.1.0(18)、HdsTabs @since 6.0.0(20)。
  - 工程为单一 `phone` 形态、空模板起步，无多包复用诉求。
- 备选方案及主要利弊：
  - A V1：生态示例多、团队更熟；但 HDS 示例（V2）不可直接复用，且官方后续投入在 V2。
  - B V2（建议）：HDS 示例同源、新工程无迁移成本；代价是部分旧教程/示例不适用，需要本项目的 V2 编写约定。
  - 模块：单 entry HAP + 目录分层（建议）vs 拆 HAR/HSP（多包复用与按需加载才需要，首期无诉求）。
- 结论（已采纳）：状态管理用 **V2 装饰器**；工程保持 **单 `entry` HAP**，以 `core/`（crypto、transport、store）+ `features/` + `ui/` + `shared/` 目录分层与依赖方向约束边界（详见技术设计第 3 节）；共享 TS 按 ArkTS 语法手动移植，文件头注明来源。
- 原因：HDS 示例即 V2，新工程无历史包袱，避免 V1/V2 混用陷阱；单包 + 目录分层足以支撑首期，拆包留到 M6 前按实际诉求评估。
- 代价与风险：V1 示例不能直接抄；HDS+V2 组合需 M0-03 用占位页编译验证；若后续要拆 HAR，目录已按层分好，迁移成本可控。
- 受影响资料：技术设计第 2.2 节（状态管理、共享 TS 复用行）、第 3 节；CLAUDE.md 第 6 节（M0 技能）；M0-03 起的编码约定。
- 正文同步情况：技术设计第 2.2、3 节已按已采纳状态更新（2026-12-02）。

### D-004：M2 终端范围与流量/输入策略（已采纳）

- 日期与状态：2026-12-05，**已采纳**（随 M2-01 验收，用户 2026-12-05 确认）。
- 范围：M2 只做终端会话与终端标签；Chat（HM-F06）、Quick Commands（HM-F12）与终端设置完整页（M3）不在 M2。
- 结论：
  - 会话标签以 `session.tabs.list/subscribe` 为准，M2 只展示 `type==='terminal'`；空态“新建终端”用 `session.tabs.createTerminal`，不调用裸 `terminal.create`。
  - 批量关闭当前/其他/左侧/右侧终端标签纳入 M2：客户端选中终端标签后逐项 `session.tabs.close`，确认/停止确认后执行；不使用 `terminal.closeAll`（会关闭整个工作区终端）。聊天切换隐藏（HM-F06）；桌面/手机显示模式用 `terminal.setDisplayMode` 在 M2 实现。
  - 输出流 **不声明** `terminal.subscribe.capabilities.outputAck`：原生 ArkWeb bridge 无 `onParsed`，Android 同为 legacy；若宿主 credit 策略要求 ack，后续单独提案。
  - `rpc.staged-reply.v1` 与 `transport.compressed-frames.v1` 不在 M2 声明；terminal/session 列表预期单帧，`reply_staged`/`reply_too_large` 报错；M2-05 先做未压缩 1 MB/30 分钟实测，证据不足再另行提案。
  - 字号键 `orca:terminalTextScale`（十进制 scale；手机默认 13px/1.0、平板 15px；8–26px 整点）；`orca:terminalFontStyle` 留 M3。
  - Mock 只支持 session.tabs/terminal 的 list/subscribe/send/unsubscribe；创建/关闭/改名/清空/ack/openInputSession/视口/显示模式必须在用户真实桌面验证。
- 原因：复用 Android 已验证的 session tab + terminal stream 语义，避免引入不必要的 staged reply/压缩复杂度；批量关闭不依赖桌面新方法；Mock 不可验证的能力明确留给真实桌面。
- 受影响资料：PRD HM-F04、API 2.9、数据库设计终端字号行、PLAN-M2、技术设计终端行。
- 正文同步情况：PRD/API/数据库设计/PLAN-M2/技术设计已按采纳结论写入（2026-12-05）。
- 实现备注：M2-05 结论：原生 ArkWeb bridge 会丢弃 `write` 的 `onParsed`，Android 同样不启用 `outputAck`；M2 的 `terminal.subscribe` **不声明 outputAck**，宿主走 legacy 流。M2-05 以未压缩 legacy 路径做稳定性实测；若真实宿主 credit 策略要求 ack，另行提案页面级解析回执，不伪造 ack。

### D-005：M3 诊断报告去向、互联网检查与后台韧性策略（已采纳）

- 日期与状态：2026-12-05，**已采纳**（用户 2026-12-05 确认 M3-01 并按建议 A 接受）。
- 背景与需要解决的问题：Android 的“向 Orca 发送报告”会 POST 到 `https://orca.dev/v1/feedback`（`mobile/src/diagnostics/connection-diagnostics-submission.ts:3`），排障“互联网”检查请求 `https://dns.google/resolve`（`mobile/src/diagnostics/use-troubleshoot-diagnostics.ts:106`）；本项目规则禁止访问 Orca 生产服务，且不希望引入第三方依赖。鸿蒙后台网络会被系统冻结，需要确定重连与锁屏策略。
- 已知事实与约束：
  - 诊断报告已完成脱敏且有 64 KiB 上限（`connection-diagnostics-report.ts`、`connection-diagnostics-submission.ts`）；Android 仅在用户点击后发送。
  - 连接日志脱敏覆盖 deviceToken/resumeToken/authorization/credential/token/publicKeyB64、URL userinfo（`connection-log-redaction.ts`）；M3-01 追加配对码与路径用户名。
  - 网络 API：`connection.getDefaultNet`/`getNetCapabilities`（`@ohos.net.connection`，`@since 8/9`；需 `ohos.permission.GET_NETWORK_INFO`）；无需 dns.google。
  - 生命周期：`UIAbility.onForeground/onBackground` 已存在；设备令牌 `DEVICE_UNLOCKED`，锁屏可能读不到（数据库设计 §3）。
- 选项与建议：
  - **诊断报告（建议 A）**：首期只本地生成脱敏报告，提供“复制报告”和系统分享，不发起任何网络请求；B1-21 的“向 Orca 发送报告”改为“分享报告/复制报告”，`submitting/sent/failed` 改为复制/分享结果，按设计偏差记录。B 直发 Orca 需用户明确授权并限定测试范围；C 隐藏发送入口。
  - **互联网检查（建议 A）**：用系统默认网络 + `NET_CAPABILITY_INTERNET` 判定；检查失败/权限缺失用 warn。B 保留 dns.google 请求需用户明确授权；C 删除该检查。
  - **后台策略（建议 A）**：不申请长时后台任务/保活；回前台立即检查并重连，网络变化主动断开重连；锁屏令牌不可读时不重连。B 申请长时任务/后台保活（上架审核、耗电与被系统终止风险）。
- 原因：避免未经授权访问 Orca 生产服务与第三方；与 M2“断线不缓存重放、未知投递保留草稿、不自动重试”一致；鸿蒙后台冻结下保活不可依赖。
- 影响：B1-21 状态/文案、排障页联网判定、M3-06 韧性实现、隐私与上架说明。
- 正文同步情况：PRD HM-F15/HM-F02 与 PLAN-M3 已按建议 A 回写（2026-12-05）。


### D-006：Relay 凭据分键存储与配对自动竞速（已采纳，2026-12-06）

- 日期与状态：2026-12-06，**已采纳**（M4-01 契约细化提出；用户 2026-12-06 验收 M4-01 时确认本方案与“自动竞速、无手动路径开关”）。
- 背景与问题：M4 需在鸿蒙 Asset 单条 Value ≤ 1024 B（M0-05 实测）的约束下保存 Android `MobileRelayCredentialBundle` 的 `deviceToken`、`current`/`grace`/`pending` resume token、invite token 与 journal；Android 单条 JSON 满载约 700–900 B，直接照搬可能因 JSON/编码开销越界。
- 已知事实：Asset 单条 1024 B 成功、1536 B 起报 401；Preferences 单条上限 16 MB 且无秘密存储保证；`DEVICE_UNLOCKED` 锁屏读失败；Relay token 为 43 字符 base64url；Android overlay/journal 均为非秘密元数据。
- 采纳内容：
  - **秘密 token 分键存 Asset**：current/grace/pending、pairing journal 的 device/invite/pending resume、direct-upgrade pending 各一别名，单条目标 ≤256 B；
  - **非秘密元数据存 Preferences**：版本/hash/expiresAt/reqId/hostId/relay endpoint、journal metadata、overlay；token 不进入 Preferences/日志；
  - **配对自动竞速**：直连与 Relay 并行，直连优先、不增加手动开关（已由用户 2026-12-06 确认）；
  - overlay 最后发布，凭据与 overlay 必须成对；移除主机按“意图→overlay→元数据→Asset→主机→日志”的顺序清理。
- 原因：满足 Asset 硬上限、保留崩溃恢复/幂等安装与安全清理；避免把大 JSON 写入系统凭据存储。
- 代价与风险：读写跨两个存储，需保证成对与恢复顺序；锁屏时只能暂停；M4-02 必须补单测/设备自检。
- 受影响资料：数据库设计 §3.2、API §2.10、M4-02/M4-03、PLAN-M4。
- 正文同步情况：数据库设计 §3.2 与 API §2.10 已按本方案写入（2026-12-06）；用户 2026-12-06 验收 M4-01 时确认，状态改为已采纳。

### D-007：R-05 降级与通知交付边界（已采纳，2026-12-06）

- 日期与状态：2026-12-06，**已采纳**（用户 2026-12-06 确认 M5-01 与 D-007，并放行 M5-02）。
- 背景与问题：M5 需要确定在 Orca 云推送网关不支持鸿蒙平台时，通知功能交付到什么程度，以及 B1-14 的投递规则、文案与“无收件箱”如何落地。
- 已知事实：
  - `src/shared/notifications/mobile-push-contract.ts` 的 `MOBILE_PUSH_PLATFORMS` 仅 `['ios','android']`；云推送网关契约不在本仓库；用户未提供网关支持鸿蒙的计划或主仓/网关改动授权。
  - Notification Kit（`@ohos.notificationManager`）权限/发布/取消/角标/打开系统设置 API 在 API 26 可用，无需正式签名或云网关；Push Kit `getToken` 依赖 AGC 应用身份、Push 权益与正式签名（错误 1000900010/12/14）。
  - 桌面 `notifications.subscribe`（权限 `workspace`）对手机可用，事件含 `desktopAllowed`/`desktopAway`/`notificationEpoch`/`Seq`、`terminal-bell`/`plugin` 来源；旧宿主可能不支持。
  - Android 通知设置无应用内历史收件箱；偏好键 `orca:notificationDeliveryPreferences` 与总开关，投递规则四项。
- 提议：
  - **R-05 降级**：M5 只交付 M5-02 前台连接内状态提醒 + 本地系统通知 + 通知设置；M5-03（Push Kit 注册/远程推送）为条件任务，**当前不执行**；不伪造后台/离线推送，不申请长时后台保活。
  - **通知来源**：优先 `notifications.subscribe`；旧宿主/订阅失败降级为 `WorktreeStore` 状态边沿（首次加载建基线）。
  - **无应用内收件箱**：历史通知由系统通知中心承载；B1-14 为开关 + 投递规则 + 测试通知。
  - **`onlyWhenDesktopAway`**：仅桌面通知流提供 `desktopAway` 时生效；降级模式禁用该行并提示“当前主机不支持桌面离开检测”。
  - **B1-14 偏差**：隐藏 Android “7 天未打开后暂停推送” footer（本地通知无此机制）；文案不出现“后台/离线推送”；测试通知使用本地 `publish`，不调用 `notifications.testPush`。
  - **角标**：本地按已连接主机 `needsYou` 总数 `setBadgeNumber`；关闭/移除/无主机清零。
  - **偏好**：`orca:pushNotificationsEnabled`（`unset|enabled|disabled`）、`orca:notificationDeliveryPreferences`（四布尔默认 true/false/true/true）、`orca:notificationWatermark.v1.<hostId>`（epoch/seq，补发只去重不展示）。
- 原因：在网关缺位时仍交付用户可用的提醒闭环（前台 + 本地通知 + 点击直达），避免伪造远程推送与后台保活；与 D-002/D-005 一致。
- 代价与风险：应用未打开/后台时收不到通知；`onlyWhenDesktopAway` 在旧宿主降级模式不可用；后续网关支持鸿蒙时需重新规划 M5-03 并更新文案/发布说明。
- 受影响资料：PRD HM-F05、API §2.11、数据库设计 §3.3、技术设计 §2.2/§4.9/§7、PLAN-M5。
- 正文同步情况：上述章节已按本方案写入（2026-12-06）；用户 2026-12-06 确认 M5-01 与 D-007，状态改为已采纳。

### D-008：M6 发布渠道、正式应用身份、签名/CD、调试隔离与验收口径（已采纳，2026-12-06 修订）

- 日期与状态：2026-12-06，**已采纳**（用户 2026-12-06 授权拍板，并在申请 AGC 发布证书后确认按建议修订；用户可随时推翻）。
- 背景与需要解决的问题：M0–M5 已全部完成，进入 M6 发布准备前需定稿分发渠道、包名/名称/图标/版本号、签名与 CD 策略、7 个开发探针页的 Release 处置、真机冒烟与 7 天轮换窗口验证口径，以及 `backup_config.json` 与目录名拼写。随后用户已在 AGC 完成发布证书申请（`ocra-prodRelease.p7b` 绑定 `com.example.ocraharmony`、`type: release`、`app-distribution-type: app_gallery`，有效期 2026-12-06 至 2029-12-06），需将包名与分发/签名方案与已申请证书对齐。
- 已知事实与约束：
  - 已申请的 AGC 发布证书材料已安全迁移至仓库外目录 `E:\WebApp\orca-harmony-keys\`（`.gitignore` 与 `tools/check-ci-hygiene.mjs` 已加固 `/docs/key/` 禁入库守卫）。
  - HarmonyOS 签名强校验 `AppScope/app.json5` 的 `bundleName` 与 `.p7b` 的 `bundle-name`（`com.example.ocraharmony`）一致；且 `release` + `app_gallery` Profile 产出正式发布 `.app`/`.hap`（供 AGC 邀测或 AppGallery 分发），**不能直接用于 `hdc install` 调试安装或运行 `hvigorw onDeviceTest`**，设备调试与 `onDeviceTest` 需另配 Debug 调试签名。
  - `AppScope/app.json5` 当前为 `vendor: "example"`、`versionCode: 1000000`、`versionName: "1.0.0"`、`buildVersion: "1"`，`app_name: "ocraHarmony"`；`AppScope/resources/base/media/` 现有分层图标为 12-01 DevEco 默认模板资源，非 Orca 图标。
  - 构建产物已自动生成 `BuildProfile.ets`（含 `DEBUG`、`BUILD_MODE_NAME` 等常量）；`module.json5` 实际仅声明 3 项静态权限（`INTERNET`、`GET_NETWORK_INFO`、`CAMERA`），通知为运行时 `NotificationKit` 授权；`backup_config.json` 当前 `allowToBackupRestore: true`；R-05 已按 D-007 降级为无后台云推送。
  - 当前尚未连接物理鸿蒙真机；Relay 线上凭据默认 30 天有效期，自然测试无法进入 7 天轮换窗口。
- 采纳内容：
  1. **分发渠道与双轨签名**：首期基于已申请的 AGC `app_gallery` Release 证书走 **AGC 邀测 / 内部测试分发**（产出正式签名 `.app`/`.hap`，后续补齐公网隐私 URL/商店素材/资质后可直接提审 AppGallery）；同时为模拟器/真机调试与 `hvigorw onDeviceTest` 配套本地 **Debug 调试签名**（DevEco 自动签名或 AGC Debug Profile）。B1-22 协议拦截页更新文案/链接按 AGC 分发口径编写。
  2. **应用身份与版本**：`bundleName` 沿用已申请证书绑定的 **`com.example.ocraharmony`**（避免重申证书且保留既有测试包数据兼容；若未来正式上架 AppGallery 需更换品牌域名包名，另行在 AGC 新建应用并迁移）、`vendor: "orca"`、应用显示名 **`Orca`**、`versionName: "1.0.0"`、`versionCode: 1000000`、`buildVersion: "1"`（后续发版 `versionCode` 与 `buildVersion` 递增）；本地目录名 `ocraHarmony` 首期保持不变。
  3. **应用图标**：基于 `../../mobile/assets/icon.png` 重做 `AppScope/resources/base/media/` 的 Orca 分层图标，替换 DevEco 默认模板图。
  4. **签名存放与 CD**：所有证书与密钥材料存放于仓库外 `E:\WebApp\orca-harmony-keys\`，严禁入库；M6-01 在本地验证 Release 签名构建（`assembleHap` / `assembleApp`）与 Debug 调试签名构建（解锁 `onDeviceTest`）；M6-03 落地受控 GitHub Actions CD（`.github/workflows/release.yml`，Secrets 动态注入、`if: always()` 清理临时证书、仅受保护 Tag `v*` 或手动触发）。
  5. **探针页隔离**：使用 `BuildProfile.DEBUG` 在 Release 中隐藏 `SettingsPage` 长按进 `DevTools` 入口且不暴露 7 个探针路由；保留源文件与 `MockServerFixture` 供 Debug 使用，不物理删除。
  6. **备份与权限**：`backup_config.json` 改为 `allowToBackupRestore: false`（对齐 Android `allowBackup: false`）；隐私声明与发布清单按实际“3 静态权限 + 1 运行时通知”口径逐项对应。
  7. **M6-02 验证口径**：以带 Debug 签名的模拟器 + 真实 Orca 桌面为必选基线，若有真机则追加真机冒烟、无真机则真机专项书面豁免延后；Relay 7 天轮换窗口采用本地单测 + 注入短有效期测试凭据验证；视觉验收按“全 22 页四条件 + 专项抽样（320 vp/无材质/英文）”两层执行。
- 原因：直接复用已申请好的 AGC 发布证书，避免重复申请与包名不匹配导致的签名失败，同时用双轨签名（Release 走 AGC 分发 + Debug 跑 `onDeviceTest`/本地联调）保证安全合规与全量回归可执行。
- 代价与风险：`com.example.ocraharmony` 含 `example` 前缀，适合当前 AGC 内部测试与首期验证，未来若公开上架 AppGallery 建议另建品牌包名应用；本地与 CI 需分别妥善保管 Release 与 Debug 签名凭据。
- 受影响资料：PLAN-M6、PLAN-ROADMAP 第 3 节、CLAUDE.md、M6-01 至 M6-03、`发布清单.md`、`.gitignore`、`tools/check-ci-hygiene.mjs`。
- 正文同步情况：已同步 `docs/plans/PLAN-M6.md` v0.3、`docs/PLAN-ROADMAP.md`、`.gitignore` 与 `tools/check-ci-hygiene.mjs`（2026-12-06）。

### D-009：暂停 M6-03 发布签收，转向 M7 全量功能对等（P1 + P2）与 UI/验证策略（已采纳，2026-12-07）

- 日期与状态：2026-12-07，**已采纳**（依据用户 2026-12-07 指示：暂停 M6-03 发布验收与 AGC 分发，优先在 M7 补齐 P1/P2 全部能力）。
- 背景与需要解决的问题：M0–M5 已全部完成，M6-01 已验收，M6-02 已完成常规交付（G-LINT 0 defects、`onDeviceTest` 15/15、批次 1 视觉与英文校对），M6-03 已备齐 `.github/workflows/release.yml`、最终 AGC Release 签名包（HAP/APP + SHA-256）、`发布清单.md` 预填与 `回退方案.md`（提交 `c7e1ab0`，CI 全绿）。在当前阶段继续投入 AGC 上传、真实桌面/真机收口前，用户选择先补齐 Android 版剩余 P1（5 组）与 P2（4 组）功能，使产品功能完整后再恢复发布签收；同时需明确批次 2/3 无 PNG 设计稿时的 UI 实施依据与 M7 期间的验证口径。
- 已知事实、约束与不确定性：
  - 既有 M6-03 发布准备产物与仓库外双轨签名配置均已成型，可原样保留不丢弃，待 M7 完成后恢复签收。
  - `docs/design/README.md` 明确“批次 2、3 按要求未启动”（仅批次 1 `B1-01` 至 `B1-22` 有 PNG 设计稿）；旧 `docs/PLAN-ROADMAP.md` §4 曾误写“设计稿批次 2 已覆盖”，存在文档冲突必须修正。
  - P1/P2 覆盖约 617 个移动端 allowlist RPC 中的绝大部分能力，需先补齐 `rpc.staged-reply.v1`、二进制业务帧分发、`clientCapabilities` 协商与扩展 Mock 夹具；语音（`HM-F07`）需新增 `ohos.permission.MICROPHONE`，且 API 26 `CoreSpeechKit` 仅支持中文离线识别。
  - 外部执行 agent 只按放行编号逐项执行，不自行编写计划、契约或任务定义。
- 采纳内容：
  1. **M6-03 暂停（功能优先）**：暂缓 AGC 上传、覆盖升级验证、真实桌面/B1-14 真机复测与首期发布签收；M6 保持“未签收”状态，完整保留 `c7e1ab0` 的 `release.yml`、签名 HAP/APP 与 SHA-256、发布清单与回退方案。
  2. **P1/P2 纳入 M7（按 P1 → P2 顺序）**：将 P1 5 组（`HM-F06` Chat UI、`HM-F08` 源码管理、`HM-F09` 文件、`HM-F10` 新建工作区、`HM-F12` Quick Commands）与 P2 4 组（`HM-F07` 语音、`HM-F11` 账号与用量、`HM-F13` 浏览器视图、`HM-F14` 任务/自动化/Agent 历史/MCP/Bots）纳入 M7，按可独立验证小任务串行实施（详见 [PLAN-M7.md](plans/PLAN-M7.md)）。
  3. **M7 UI 依据与偏差记录**：不等待绘制批次 2/3 PNG 设计稿；所有 M7 新增/扩展页面以 **`../../mobile/` Android 源码页面结构与交互 + `DESIGN.md` 第 3 节令牌与 HDS 组件映射** 作为实施依据，且每完成一个页面必须在 `PLAN-M7.md` §10 与 `docs/design/README.md` §6 逐页登记相对 Android 版的鸿蒙适配偏差。
  4. **质量门禁与验证口径**：M7 全程严格保留 `G-BUILD`、`G-TEST`（本地单测 + 断言脚本）、`G-HYGIENE`（设计令牌、中英对齐、UTF-8 无 BOM、敏感文件守卫）、`G-LINT`（DevEco 26.2 CLI 0 defects）与 `G-CI`；暂缓真机、真实桌面联调与 AGC 分发，以 `src/shared/rpc-contract/` 严格校验单测 + 扩展 Mock 夹具 + 模拟器自检保障每项可独立验证，且严禁以 Mock/模拟器冒充真实桌面或真机通过。
  5. **M7 专项技术裁决（2026-12-07 用户回复“决策使用你建议的即可”确认，`A-M7-PLAN`）**：① 保留 `M7-01` 为只读 DTO/SDK/Mock 缺口核查（不写计划不改代码）；② `HM-F07` 语音以桌面 RPC 流式转写为主路径，中文场景可选接入 `CoreSpeechKit` 并在失败时自动以内存 PCM 回放桌面；③ `M7-03B` 沿用 M2 xterm.js 方案将只读 Mermaid/KaTeX 资产打包入 `rawfile/` 供 ArkWeb 离线沙箱渲染；④ `M7-08` 新增 `ohos.permission.MICROPHONE`（`when: inuse`）并同步更新隐私声明与发布清单；⑤ `HM-F14e` Bots 拆为 `M7-11E`（核心）与 `M7-11F`（设置/5 连接器/Webhooks/分享）按序推进。
- 原因：在已有稳定可编译/可签名首期基线上，集中推进核心功能对等，避免在尚未具备 Chat/Git/Files 等高频能力时反复消耗上架与真机收口周期；同时借自动化门禁与逐页偏差台账守住工程质量与视觉一致性。
- 代价与风险：M7 周期较长且期间缺少真实桌面/真机端到端回归，可能积累细微协议 schema 或设备硬件（如麦克风/高帧率解码）偏差，须在 M7 结束后恢复 M6-03 前集中安排真实桌面与真机复测；新增 `MICROPHONE` 权限时须同步更新隐私声明与发布清单。
- 受影响资料：`docs/plans/PLAN-M7.md`、`docs/PRD.md`、`docs/PLAN-ROADMAP.md`、`docs/design/README.md`、`docs/plans/PLAN-M6.md`、`CLAUDE.md`。
- 正文同步情况：已同步上述全部 6 份文档与 `PLAN-M7.md` v0.2（2026-12-07）；`M7-01` 及全部 M7 任务保持未放行，待用户明确放行首项后执行。

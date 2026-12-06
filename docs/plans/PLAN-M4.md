# M4 实施计划：Relay 连接路径（HM-F01 Relay 部分、HM-F02 路径切换）

> 状态：**v1.0，2026-12-06；M4-01、D-006、M4-02A、M4-02B、M4-03A、M4-03B 全部验收；M4 里程碑完成。**
> 负责人：用户（审批、生产服务访问授权与放行）；主会话 agent（编写提示词、复核交付）；外部执行 agent（按提示词执行）。
> 全项目路线：[PLAN-ROADMAP.md](../PLAN-ROADMAP.md)。本文件只细化 M4，不另抄总路线。
> 被迁移代码 `../../mobile/`、orca 主仓与 `../spikes/` 只读；本目录为 Git 仓库。

## 0. 与路线图的核对

沿用 [PLAN-ROADMAP.md](../PLAN-ROADMAP.md) 第 2 节既有编号（`M4-01` 至 `M4-03`），不改动编号：

- `M4-01`：Relay 需求与契约细化（仅文档，不改业务代码/工程配置/依赖）
- `M4-02`：Relay 配对、凭据持久化与 `wss://` 会话连接
- `M4-03`：直连与 Relay 的路径选择、自动切换、回切与恢复

若 `M4-01` 契约细化完成后评估 `M4-02` 或 `M4-03` 单项工作量过大，再按规则向用户提议拆分为连续子项（如 `M4-02A/B`），不擅自调整。

- 2026-12-06：经用户批准（A-M4-02-SPLIT），`M4-02` 拆为 `M4-02A`（Relay 协议/凭据/journal/overlay 存储内核与本地单测，无网络、无 UI）与 `M4-02B`（外层链路、Director、配对竞速与安装、resume 连接、设备与真实 Relay 验证）。路线图编号保持 `M4-02`，不新增里程碑。

## 1. 目标、范围与授权

- **目标**：用户可在无法局域网直连时，使用包含 Relay 信息的配对码 / 二维码 / 深链接完成配对并经 Orca Relay（`wss://` + E2EE v2）连接桌面；在局域网直连与 Relay 之间可自动竞速、故障切换与直连回切，切换过程不丢失主机记录、凭据与已打开的终端会话上下文。
- **范围**：
  - HM-F01 的 Relay 配对部分（`relay` offer 解析校验、直连/Relay 候选竞速、Director 解析、`pairing.provisionRelay` 与 `pairing.getEndpoints` 凭据安装/确认、崩溃恢复 journal）。
  - HM-F02 的多路径连接管理（Relay 外层 `relay-auth`/`relay-hello`/`relay-moved` + 内层 E2EE v2 会话、逻辑客户端抽象与会话迁移、直连不可达自动切 Relay、网络恢复/周期探测回切直连、租约续期与凭据轮换）。
  - 既有页面的 Relay 状态呈现与兼容：B1-03/04/05（配对）、B1-06/07/09/10/11（主机连接路径标签 `Orca Relay` / `直连 · LAN` / `Direct · Tailscale` 与断线恢复态）、B1-19/B1-21（排障与连接日志脱敏覆盖 Relay 凭据与事件）。无新增独立设计稿。
- **不包含**：
  - 桌面转发的“远程 Orca 服务器 / Delegated Phone Devices”（`mobile.desktop-relay.v1`、`mobileRelay.hosts.list`），与 Orca 云 Relay 属于不同能力，留后续规划。
  - 推送通知与后台唤醒（HM-F05，归 M5）。
  - 移动 Web 页面包（R-04，按 D-001 首期不接入）与 P1/P2 功能（Chat UI、文件、源码管理等）。
  - 手机端 Orca 账号登录页（见第 2 节已核实事实：登录仅在桌面端完成，手机端使用配对 offer 中的 `inviteToken` 与安装后的 `resumeToken`）。
- **前置依赖与强制授权**：
  - 已完成前置：M0–M3 均已验收（[PLAN-M3.md](PLAN-M3.md)）。
  - **待用户授权（阻断项）**：项目规则（[CLAUDE.md](../../CLAUDE.md) 第 5 节）默认禁止访问 Orca 生产服务（`relay.onorca.dev` 及 `*.relay.onorca.dev`）。在确认本计划并放行 `M4-01` 时，需用户明确裁决联调与验收环境授权范围（见第 7 节）。

## 2. 前置资料与现状

| 资料 | 路径与版本 | 本里程碑用途 |
| --- | --- | --- |
| 路线图与前序计划 | [PLAN-ROADMAP.md](../PLAN-ROADMAP.md)、[PLAN-M1.md](PLAN-M1.md)、[PLAN-M3.md](PLAN-M3.md) | 既有直连配对、主机目录、连接日志、韧性基线与 M3 遗留项 |
| 协议对照 | [API.md](../API.md) 第 2.3、2.5、2.7 节 | E2EE v2（含 `transport:'relay'`/`relayHostId`）、配对 offer、能力协商 |
| 端侧存储 | [数据库设计.md](../数据库设计.md) 第 2、3、5 节 | Asset 1024 B 上限实测、`DEVICE_UNLOCKED` 裁决、Relay overlay 与清理意图 |
| 技术设计 | [技术设计.md](../技术设计.md) 第 2.2、4、5、7 节 | `@kit.NetworkKit` WebSocket/HTTP 限制、v2 锁定与拒绝降级、质量门禁 |
| 决策与设计稿 | [decisions.md](../decisions.md) D-001/D-002/D-005、[design/README.md](../design/README.md) 第 4/5 节 | 问题 1（配对不加手动路径开关，沿用自动竞速）、`Orca Relay` 文案口径 |
| Android / 共享协议参照（只读） | `../../src/shared/remote-runtime/pairing/mobile-relay-pairing-offer.ts`、`../../src/shared/remote-runtime/relay/*`、`../../mobile/src/pairing/mobile-relay-*.ts`、`../../mobile/src/transport/relay/*`、`../../mobile/src/transport/encryption/mobile-relay-e2ee-link.ts`、`../../mobile/src/transport/connection/stable-logical-rpc-client.ts`、`../../mobile/src/host-credentials/mobile-relay-credential-bundle.ts`、`../../mobile/src/host-catalog/mobile-relay-host-overlay-store.ts` | Relay 协议、凭据生命周期、路径竞速与切换的行为事实来源 |

已核实的现状（2026-12-06，依据主仓只读源码与当前鸿蒙工程）：

| 事实 | 依据 | 对 M4 的影响 |
| --- | --- | --- |
| **手机端无 Orca 账号 OAuth 登录**：登录仅发生在桌面端（桌面登录后接入 Relay 并签发含 `relay` 块的配对 offer）；手机端凭 `inviteToken` 经 `wss://<cell\|director>/v1/connect/<relayHostId>` 连接，安装持久 `resumeToken` 后以 `POST <directorUrl>/v1/resolve` 解析 cell 并恢复会话 | `../../docs/site/content/docs/mobile.mdx:42`、`mobile/src/pairing/mobile-relay-invite-director.ts`、`mobile/src/transport/relay/mobile-relay-resume-director.ts`（`mobile/src/` 无 `login.onorca.dev` / `auth.onorca.dev` 引用） | M4 不需要设计或实现手机端 OAuth 登录页；但仍须用户授权在测试期间访问其桌面所绑定的 Orca Relay 服务（或指定自建/本地测试 Relay） |
| **Relay 强制使用 E2EE v2**：`relay` offer 强制 `e2eeFraming: 2`、规范 32 字节 Base64 `publicKeyB64`、`scope !== 'runtime'`；外层先走 `relay-auth`/`relay-hello`（`invite` 或 `resume`），通过后再走内层 E2EE v2 握手（`context.transport='relay'` + `context.relayHostId`）；token auth 必须为精确三键 | `mobile-relay-pairing-offer.ts:47-105`、`mobile-relay-e2ee-link.ts:62-96`、[API.md](../API.md) 第 2.3 节 | 不支持 legacy 降级；`v2-handshake.ets` 当前硬编码仅接受 4 键 `direct` context（`v2-handshake.ets:120-128`），M4-02 须扩展为同时支持 `relay` 5 键 context；`v2-transcript.ets:13-19,119-151` 已预留 `relayHostId` TLV 编码 |
| **鸿蒙现有配对解析未解开 `relay` 对象**：`PairingOffer.ets:39` 仅记录布尔 `hasRelay`，未校验 8 字段、`inviteExpiresAt` 有效期（≤10 分钟 + 30 秒时钟偏斜）或 `relayHostId` | `entry/src/main/ets/features/pairing/PairingOffer.ets:32-41`、`mobile-relay-pairing-fixtures.ts` | M4-02 需完整移植 `PairingOffer` 的 relay 校验并复制 `mobile-relay-pairing-fixtures.ts` 向量进本地单测 |
| **Asset Store 单条 Value 上限 ≤ 1024 B**：M0-05 实测 1024 B 成功、1536 B 起报 401；Android 的 `MobileRelayCredentialBundle` 把 `deviceToken` + `current`/`grace`/`pending`/`invite` 序列化为单条 JSON 存钥匙串，满载时约 700–900 B，接近上限 | [数据库设计.md](../数据库设计.md) 第 3 节、`mobile/src/host-credentials/mobile-relay-credential-bundle.ts:22-48` | **高风险**：不能照搬单条 JSON 写入 Asset；M4-01 必须设计凭据拆分/紧凑存储方案（如仅秘密 token 分键落 Asset，非秘密 hash/version/expiresAt 落 Preferences），并设定字节上限测试 |
| **鸿蒙 `HostConnectionManager` 仅持有单 `DirectRpcClient`**：尚无逻辑客户端层（对应 Android `StableLogicalRpcClient`）管理 `lan`/`tailscale`/`relay` 切换、活动订阅迁移（`migrateTo`）与路径标签发布 | `entry/src/main/ets/features/hosts/HostConnectionManager.ets:46-61`、`mobile/src/transport/connection/stable-logical-rpc-client.ts` | M4-03 需引入逻辑连接层，确保直连↔Relay 切换时不丢主机记录、不重复发送终端输入、工作区/终端订阅平滑重建 |
| **HTTP 解析可用系统原生 API**：`POST <directorUrl>/v1/resolve` 需要 HTTPS POST、响应体 16 KiB 上限、5 s/10 s 超时与 `Retry-After` 解析 | `@ohos.net.http.d.ts`（`http.createHttp()`，`@since 6`）、`mobile-relay-resume-director.ts:6-110` | 可直接用 `@kit.NetworkKit` 的 `http` 与 `webSocket`，**无需新增 ohpm 依赖** |
| **现有连接日志与主机移除尚未覆盖 Relay 资产**：`ConnectionLogStore` 尚未对 `inviteToken`/`resumeToken`/`newResumeTokenHash` 做专项单测；`HostRemoval.ets` 尚未清理 Relay overlay、Relay 凭据包与 pairing/upgrade journal | `entry/src/main/ets/features/hosts/HostRemoval.ets`、[数据库设计.md](../数据库设计.md) 第 5 节 | M4-01 须补齐 Relay 日志脱敏规则与移除清理顺序；M4-02/03 补齐脱敏单测与清理测试 |
| **Mock Server 6769 仅支持直连 legacy**，无 Relay Cell / Director 模拟 | [PLAN-M2.md](PLAN-M2.md) 第 7 节、`../../mobile/scripts/mock-server.ts` | 单元测试与本地契约测试须自建本地 Fake/Mock Relay Socket 与 Director 夹具；端到端真实联通须依赖用户真实桌面 + 授权的 Relay 服务 |

## 3. 任务清单

| 编号 | 目标与范围 | 前置 | 交付物 | 验收要点 | 状态 |
| --- | --- | --- | --- | --- | --- |
| M4-01 | Relay 需求与契约细化：配对 offer 与竞速规则；外层协议（`relay-auth`/`relay-hello`/`relay-moved`/关闭码 4401–4503）与内层 E2EE v2 `relay` 上下文；`pairing.provisionRelay` / `pairing.getEndpoints` 与凭据轮换；Director `POST /v1/resolve`；Asset 1024 B 限制下的 Relay 凭据与 overlay/journal 存储设计；直连↔Relay 切换、回切与锁屏/断线规则；连接日志事件与脱敏；确认生产 Relay 授权与测试边界 | M3 验收；用户确认本计划并授权测试边界 | 更新 [PRD.md](../PRD.md)（HM-F01 Relay、HM-F02 路径切换）、[API.md](../API.md)（2.10 Relay 协议与 RPC）、[数据库设计.md](../数据库设计.md)（Relay 凭据/overlay/journal 与移除清理）、[技术设计.md](../技术设计.md)（逻辑连接层与 HTTP 选型）、本文件 §13；必要时新增 D-006 提议 | 只读文档即可实施 M4-02/M4-03；每条结论注明 Android/shared 源码或鸿蒙 SDK 依据；Asset 凭据分储方案容量留足余量；授权边界写入第 8 节；用户确认 | 已验收（2026-12-06） |
| M4-02 | Relay 配对与 `wss://` 连接：移植 `PairingOffer` relay 校验与夹具测试；扩展 `V2HandshakeCrypto` 支持 `transport:'relay'` + `relayHostId`；实现 `MobileRelayE2eeLink`（外层 `relay-auth`/`relay-hello`/`relay-moved`）、Director WebSocket/HTTPS 解析、Relay 凭据存储与 `pairing-journal`、`pairing.provisionRelay`/`pairing.getEndpoints` 安装确认、配对候选竞速（直连优先平局胜出）与 Relay `wss://` RPC 会话（含订阅与流式帧）；补齐 Relay 日志脱敏与主机移除清理 | M4-01 验收 | `core/transport` Relay 链路与 v2 扩展、`core/store` Relay overlay/凭据存储、`features/pairing` Relay 配对与竞速、本地单测（含 `mobile-relay-pairing-fixtures`、状态机、脱敏、存储清理）与设备自检/真实配对证据 | 本地单测与 G-BUILD 全过；用 Relay 配对码（含关闭局域网直连或仅 Relay 可达场景）完成配对并建立 `wss://` 会话；重启应用无需重配即可通过 `resumeToken` 重连；移除主机后凭据/overlay 清理干净且日志无明文令牌 | 拆分执行：M4-02A 已交付待确认；M4-02B 未放行 |
| M4-03 | 直连与 Relay 的路径选择、切换与恢复：引入 `StableLogicalRpcClient` 逻辑连接层接入 `HostConnectionManager`；实现直连不可达自动切 Relay、已连直连主机的 Relay 后台升级（`direct-upgrade`）、在 Relay 期间周期/网络到达探测回切直连（迟滞防抖 `DirectReturnProbe`）、租约到期/凭据轮换、与 M3-06 前后台/锁屏/网络切换协同；更新主机菜单/状态栏路径标签（`Orca Relay` / `直连 · LAN` / `Direct · Tailscale`）与排障/连接日志展示 | M4-02 验收 | 逻辑连接层、路径切换与回切控制器、UI 路径标签与连接日志集成、切换/断线不重发输入单测与设备/真实桌面验收证据 | 直连不可达时自动切至 Relay 且工作区/终端可用；直连恢复后按迟滞规则平滑回切；切换后主机记录不重复、不丢凭据、不重发终端输入；B1-09/B1-10/B1-11/B1-21 路径与状态表现符合设计稿与偏差记录 | 未放行 |

### 3.1 M4-02 拆分（A-M4-02-SPLIT，2026-12-06）

| 编号 | 范围 | 交付物 | 验收要点 | 状态 |
| --- | --- | --- | --- | --- |
| M4-02A | Relay 协议/存储内核（无网络、无 UI）：offer `relay` 校验与 `relayHostId` 派生；v2 `relay` 五键上下文；`relay-hello`/`relay-moved`/凭据/`getEndpoints` 严格解析；凭据/journal/overlay/升级元数据存储；日志脱敏；移除清理；本地单测 | [relay-contract.ets](../../entry/src/main/ets/core/relay/relay-contract.ets)、纯哈希/字节工具、[RelayCredentialStore.ets](../../entry/src/main/ets/core/store/RelayCredentialStore.ets)、`AssetRelaySecretStore`、PairingOffer/v2/日志/移除扩展、4 个单测文件 | 本地单测与 G-BUILD 全过；损坏 JSON fail-closed；秘密不进 Preferences/日志；移除清理成对 | 已验收（2026-12-06） |
| M4-02B | Relay 网络与配对集成：外层 `wss` 链路（`relay-auth`/`relay-hello`/`relay-moved`）、Director WS/HTTPS、Relay RPC 与订阅、配对竞速、`provisionRelay`/`getEndpoints` 安装、resume 连接、设备与真实 Relay 验证 | `core/transport` Relay 链路、`features/pairing` 集成、DevTools/设备自检、真实配对证据 | 用 Relay 配对码完成配对并建立 `wss://` 会话；重启后 resume 重连；4401/4404/4409/4503 与 reason 实测；不以 Mock 代替真实 Relay | 已验收（2026-12-06，用户报告配对成功） |


### 3.2 M4-03 拆分（A-M4-03-SPLIT，2026-12-06）

| 编号 | 范围 | 交付物 | 验收要点 | 状态 |
| --- | --- | --- | --- | --- |
| M4-03A | 逻辑连接层与自动回退（无新增 UI）：`LogicalRpcClient`；直连失败自动切 Relay；订阅/会话迁移；在途请求不重放；路径快照 | `core/transport/logical-rpc-client.ets`、`rpc-client-contract.ets`、`HostConnectionManager` 重构、调用方类型与运行时装配、本地单测 | 本地单测与 G-BUILD 全过；切换后订阅重建；在途请求以投递未知失败；终端输入不重发 | 已验收（2026-12-06） |
| M4-03B | 路径体验与韧性：直连升级 Relay、回切探测/迟滞、租约/轮换、B1 路径标签与排障/日志、真实桌面验收 | 升级/回切/轮换控制器、UI 路径标签、连接日志与排障展示、设备/真实桌面证据 | 直连恢复后平滑回切；切换不丢记录/凭据；B1-09/10/11/21 路径与状态符合设计稿 | 已验收（2026-12-06） |

## 4. 依赖与汇合点

- **顺序**：`M4-01 → M4-02 → M4-03`，逐项验收并明确放行，不并行启动。
- **向上承接**：
  - 复用 M0 的 `core/crypto`（X25519、XSalsa20-Poly1305、HKDF、v2 framing、v2 transcript 已含 `relayHostId`）、`V2HostLatch`（Relay 鉴权成功后同样写 v2 锁）与 `AssetDeviceTokenStore` / `PreferencesKeyValueStore`。
  - 复用 M1 的 `PairingService`、`HostCatalogStore`、`HostRemoval`、`ProtocolBlockPage` 与 `HostConnectionManager`。
  - 复用 M2 的流式订阅（`session.tabs.subscribe`、`terminal.subscribe`）与“断线不缓存重放、投递未知保留草稿不自动重试”输入语义（M4 切换路径时严格保持，不得在 `migrateTo` 中静默重发终端输入）。
  - 复用 M3 的 `ConnectionLogStore`（扩展 Relay 脱敏键与路径事件）、`AppI18n`（新增文案直接进 `base`/`en_US` 资源，不再引入硬编码中文）及前后台/网络监听钩子。
- **向下交接**：
  - 交给 M5：逻辑连接层保持与主机/工作区/会话路由解耦，使 M5 通知与前台状态提醒无需感知当前走直连还是 Relay。
  - 交给 M6：生产 Relay 域名与隐私声明汇总入 [发布清单.md](../发布清单.md)；如 M4 仍存在依赖真机的网络切换验证项，显式记入 M6-02。

## 5. 交付边界

- **不新增 ohpm 依赖**：`wss://` 用 `@kit.NetworkKit` 的 `webSocket`，Director `POST /v1/resolve` 用 `@kit.NetworkKit` 的 `http`，加密复用现有 `core/crypto`。
- **不修改 `../../mobile/`、`../../src/` 与共享协议**；只读参考。
- **未经用户明确授权，绝不访问 Orca 生产 Relay 服务**（包括 `M4-01` 文档阶段禁止向 `relay.onorca.dev` 发任何探测请求）。
- **不申请长时后台权限 / 后台保活**：沿用 D-005 后台策略，Relay 同样只在应用前台维持连接，锁屏期间因 `DEVICE_UNLOCKED` 令牌不可读不触发重连或误判 auth-failed。
- **隐私与日志**：`inviteToken`、`resumeToken`、`pendingResumeToken`、`deviceToken`、`publicKeyB64` 全文、配对码严禁进入日志、截图、单测证据或提交物。

## 6. 质量门禁

- 继承 [技术设计.md](../技术设计.md) 第 10 节：G-BUILD、G-LINT（仅 IDE）、G-TEST、G-PROTO。
- **M4-01**：文档交接自查（未参与讨论的实现者只读 PRD/API/数据库设计/本计划即可实施 M4-02/M4-03），链接、表格、UTF-8 无 BOM 检查通过。
- **M4-02 / M4-03**：每次交付前必须通过本地单测（含新增 Relay 协议向量、外层关闭码处理、Director `Retry-After`、凭据分储与清理、逻辑迁移不重发输入、日志脱敏）与 `G-BUILD`。
- **真实联调与 Mock 边界**：本地 Fake Relay 仅用于确定性覆盖错误码（4401/4404/4408/4409/4429/4503）、Director 迁移、竞速平局与断线切换；**真实配对与跨网联通必须以用户授权的真实 Orca 桌面 + Relay 实测为准，不以 Mock 成功替代真实 Relay 验收**。
- **设计稿核对**：B1-03/05/09/10/11/19/21 中涉及 `Orca Relay` 路径标签、状态横幅与中英文文案的变化须截图复核，保持浅/深主题与中/英文一致。
- 设备 hypium 仍待签名；签名落地前沿用本地单测 + 模拟器/真机真实运行取证，并标注“hypium 待签名”。

## 7. 风险与未决问题

| 风险 / 问题 | 影响 | 建议（待用户确认 / M4-01 裁决） |
| --- | --- | --- |
| **访问 Orca 生产 Relay 服务的授权范围**（阻断项） | 项目规则默认禁止访问生产服务；没有授权则 M4-02/03 只能做本地单测与 Fake Relay，无法完成真实端到端验收 | 请用户明确：① 允许联调时连接用户本人已登录桌面对应的 Orca Relay（仅限用户自用账号与主机，不写入任何真实令牌/主机信息到仓库）；② 或由用户提供自建/本地测试 Relay 地址 |
| **Asset Store 单条 Value 上限 ≤ 1024 B**（M0-05 实测） | Android 整包 JSON 存 `MobileRelayCredentialBundle` 可能逼近或超过 1024 B 导致写入报 401（配对或轮换失败） | M4-01 设计分键存储：秘密字段（`current.token`、`grace.token`、`pending.token`、`invite.token`）按独立 Asset 别名存，或与非秘密元数据（`hash`/`version`/`expiresAt`/`reqId` 存 Preferences）分离，确保单条 Asset 值恒 < 256 B |
| **鸿蒙 `webSocket` 关闭码与 `closeReason` 透传差异** | Relay 外层依赖 4401/4404/4408/4409/4429/4503 关闭码及 `attach-timeout` 原因字符串区分宿主离线、切 cell 与凭据被拒；鸿蒙 `on('close')` 对 4xxx 码和 reason 的透传行为需核实 | M4-01 查 SDK 声明；M4-02 在设备自检用本地 WS 服务端发送 4401/4404/4409 + reason 实测确认 |
| **配对 UI 是否增加“Relay / 局域网”手动开关** | [design/README.md](../design/README.md) 第 5 节问题 1 尚未正式落定 | 建议采纳设计稿建议：沿用 Android 自动竞速（直连与 Relay 并行，同时成功直连优先），不在 B1-03/05 增加手动开关 |
| **配对阶段 `pairing-journal` 崩溃恢复与直连升级范围** | Android 完整实现了崩溃恢复 journal、租约后台轮换、直连→Relay 自动升级与孤儿 overlay 清理，代码面较复杂 | M4-01 逐项核对哪些为协议强必需（如 `reqId` 幂等、`installStatus` 核对、单次轮换与清理），哪些可简化但不能破坏安全边界，写入契约并交用户确认 |
| **`pairing.getDirectEndpoints` 与直连回切** | 已在 [数据库设计.md](../数据库设计.md) §6 注明需在 M4 前核对权限与 Relay 场景下行为 | M4-01 核对经 Relay 连接桌面时调用 `pairing.getDirectEndpoints` 是否被允许用于刷新局域网候选地址并触发 `DirectReturnProbe` |
| **锁屏下 `DEVICE_UNLOCKED` 与 Relay 租约/重连交互** | 锁屏期间 Asset 不可读，无法读取 `resumeToken` / `deviceToken` | 沿用 D-005 策略：锁屏期间不发起 Relay 重连或轮换，不误判为 `auth-failed`/撤销配对；解锁回前台后立即恢复并按需续期 |
| **桌面转发的远程服务器（`mobile.desktop-relay.v1`）** | 名称中同样含 `relay`，容易与 Orca 云 Relay 混淆导致范围膨胀 | 明确排除在 M4 之外，后续单独规划 |
| **设备无真机时 Wi-Fi ↔ 移动网络切换覆盖不足** | 模拟器难以完整模拟公网跨网与真实蜂窝/Wi-Fi 切换回切 | 优先使用用户可用真机亲测 M4-03；若仅模拟器，则在模拟器用断网/改不可达 LAN 地址模拟回退与恢复，并如实标注真机切换待 M6-02 复测 |

## 8. 批准记录

| 批准标识 | 内容与范围 | 依据和时间 | 限制 | 影响任务 |
| --- | --- | --- | --- | --- |
| A-M4-PLAN | 确认 PLAN-M4；生产 Relay 联调授权为用户本人桌面 + Orca Relay；配对页保留自动竞速；只放行 M4-01 | 用户 2026-12-06 回复确认（AskUserQuestion） | 只放行 M4-01（文档/契约）；M4-02 起未放行；不访问生产 Relay、不写真实凭据 | M4-01 |
| A-M4-01 | 确认 M4-01 文档与 D-006（Relay 凭据分键存储）；放行 M4-02 | 用户 2026-12-06 回复“按建议来，确认 M4-01 和 D-006，放行 M4-02” | M4-02 仅限用户本人桌面 + Orca Relay 联调；M4-03 未放行；真实令牌/主机信息不入库、不入日志 | M4-02 |

## 9. M4-01 精确执行说明（放行后）

- **目标**：让 M4-02 与 M4-03 可只读权威文档直接实施，不再临时决定 Relay 协议字段、凭据存储、错误语义、切换策略或授权边界。
- **只写文档，不写业务代码、不改工程配置、不新增 ohpm 依赖、不访问生产服务**。
- **产出**：
  1. [PRD.md](../PRD.md) 更新：
     - HM-F01 增补 Relay 配对场景（配对码/扫码/深链接含 `relay` 块、直连与 Relay 竞速、仅 Relay 可达、invite 过期/被拒、25 s 预算与取消）。
     - HM-F02 增补多路径连接、直连↔Relay 自动切换与回切、直连升级 Relay、路径标签与断线/锁屏/网络切换下的恢复规则与验收标准。
  2. [API.md](../API.md) 增补 §2.10（Relay 连接与配对协议）：
     - `PairingOffer.relay` 完整 schema 与校验约束（含 `relayHostId` 校验与 `publicKeyB64` 规范 Base64）。
     - WebSocket 连接 URL（`/v1/connect/<relayHostId>`）、外层 `relay-auth` / `relay-hello` / `relay-moved` 帧与关闭码（4401/4404/4408/4409/4429/4503 及 `attach-timeout`）。
     - 内层 E2EE v2 `context`（`transport:'relay'` + `relayHostId`）与精确三键 `e2ee_auth`。
     - Director 解析：配对期 WebSocket move（`mobile-relay-invite-director.ts`）与恢复期 HTTPS `POST /v1/resolve`（16 KiB 上限、5 s/10 s 超时、`Retry-After`）。
     - RPC 契约：`pairing.provisionRelay`、`pairing.getEndpoints`（`installReqId` / `resumeConfirmReqId`）、租约续期/轮换语义，以及经 Relay 调用 `pairing.getDirectEndpoints` 的权限核实。
  3. [数据库设计.md](../数据库设计.md) 增补 §3.2（Relay 数据与凭据存储）：
     - 针对鸿蒙 Asset 1024 B 实测上限的 Relay 凭据拆分存储设计（键名、最大字节估算、`DEVICE_UNLOCKED`、无 `IS_PERSISTENT`）。
     - Relay 路由覆盖（`orca:mobile-relay:host-overlays:v2`）、配对恢复日志（`pairing-journal`）与直连升级日志的键、结构、fail-closed 校验与移除主机时的原子/意图清理顺序。
  4. [技术设计.md](../技术设计.md) 更新：
     - `@kit.NetworkKit` 的 `http` 选型、SDK `@since` 声明与 `webSocket` 4xxx 关闭码/reason 核实结论。
     - `StableLogicalRpcClient` 逻辑连接层、路径切换迟滞与订阅重建边界（不重复发送终端输入）。
  5. 连接日志与脱敏：补齐 Relay 专有事件清单、脱敏字段（`inviteToken`、`resumeToken`、`pendingResumeToken`、`newResumeTokenHash`、URL 参数等）与 M4-02 必须落地的单测清单。
  6. 待用户裁决项汇总（如有重要取舍按模板写入 [decisions.md](../decisions.md) 为 `D-006` 提议态，未经确认不标“已采纳”）。
- **验证**：未参与讨论的实现者只读 PRD / API / 数据库设计 / 技术设计 / 本文件即可确定 M4-02 与 M4-03 的状态、异常与验收；自查结论写入第 10 节。
- **完成条件**：用户审阅并确认 M4-01 文档产出与授权记录。

## 10. 审查、质量门禁与异常记录

| 任务 | 产物与范围 | 自查 / 独立审查 | 发现与严重性 | 修复与证据 | 轮次 | 用户需确认 | 状态 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| M4-01 | PRD HM-F01/F02、API §2.10、数据库设计 §3.2、技术设计 §4.8、decisions D-006 提议、本文件 §13 | 自查（执行 agent，2026-12-06）：链接/表格/UTF-8 检查；未访问生产服务、未改代码 | 无阻断。Relay offer/安装/外层/内层/Director/存储/路径/日志契约已写；D-006 分储仍为提议；真实 Relay 行未验证。 | 用户 2026-12-06 确认 M4-01 与 D-006 | 0 | — | 已验收（2026-12-06） |
| M4-02 | 拆分执行：M4-02A、M4-02B 已验收 | — | — | — | — | — | 已完成（拆分） |
| M4-02A | `core/relay` 契约、`core/crypto` 纯 SHA-256/字节工具、`core/store` Relay 凭据/journal/overlay/升级存储、PairingOffer/v2 上下文/脱敏/移除扩展、4 个单测文件 | 自查（执行 agent，2026-12-06）；用户 2026-12-06 验收 | 无阻断；真实宿主/Relay 与设备侧 SHA-256 一致性留 M4-02B | 111/111、checker exit 0、G-BUILD exit 0；见 §14 | 0 | — | 已验收（2026-12-06） |
| M4-02B | `core/relay` socket/link/RPC/director、`features/pairing` 竞速/安装/恢复、`features/hosts` resume、RelayProbe 自检页 | 自查（执行 agent，2026-12-06）：本地 141/141、G-BUILD；用户 2026-12-06 报告 Relay 配对成功 | 无阻断。用户未逐项回填 resume/关闭码输出，按“测试完成、开始下一任务”视为验收；细节留 M4-03/后续复测 | 见 §15 | 0 | — | 已验收（2026-12-06） |
| M4-03 | 拆分执行：M4-03A、M4-03B 已验收 | — | — | — | — | — | 已完成（拆分） |
| M4-03B | `connection-path`、`ConnectionPathLabel`、`RelayMaintenance`（轮换/升级）、`HostConnectionManager` 回切探测、B1-09 菜单与 B1-21 日志路径标签、`ConnectionPath`/`RelayMaintenance` 单测 | 自查（执行 agent，2026-12-06）：本地 154/154、G-BUILD；真实桌面未执行 | 无阻断。回切/轮换/升级需真实桌面与 Relay 验证；B1-10/B1-11 设计稿无路径标签，按设计保留状态文案 | 见 §17 | 0 | — | 已验收（2026-12-06，用户选择本地门禁 + 已确认 Relay 配对） |
| M4-03A | `LogicalRpcClient`/`RpcClientContract`、`HostConnectionManager` 直连→Relay 回退、调用方类型与运行时装配、逻辑客户端单测 | 自查（执行 agent，2026-12-06）：本地 146/146、G-BUILD；用户 2026-12-06 验收 | 无阻断。真实 Relay 自动回退/订阅迁移未设备验证；UI 路径标签属 M4-03B | 见 §16 | 0 | — | 已验收（2026-12-06） |

## 11. 恢复入口与账本

### 下次会话先读

- 当前里程碑：M4 完成（M4-01、D-006、M4-02A、M4-02B、M4-03A、M4-03B 全部验收，2026-12-06）；M5 未规划/未放行。
- 当前任务：无进行中任务；等待 M5 规划授权或提交/推送指示。
- 文件基线：Git `main`，提交 `34c1825` 已推送 origin/main；M4-03A/B 改动未提交。
- 待用户处理：M4 里程碑确认；M5 规划放行；是否提交 M4-03 改动。

| 时间 | 任务与状态变化 | 文件 / 交接产物 | 验证与证据 | 亲测状态与用户反馈 | 候选下一任务 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-06 | 建立 PLAN-M4 草案；待确认 | 本文件；[PLAN-ROADMAP.md](../PLAN-ROADMAP.md) 与 [CLAUDE.md](../../CLAUDE.md) 状态行 | 依据 M3 验收记录、路线图 M4 表、PRD HM-F01/HM-F02、Android/shared relay 源码、鸿蒙工程现状与 SDK 声明核实 | — | M4-01（未放行） |
| 2026-12-06 | 确认 PLAN-M4；授权用户本人桌面+Orca Relay；自动竞速；放行 M4-01 | 本文件第 8、11 节；路线图/CLAUDE | 用户 AskUserQuestion 确认（A-M4-PLAN） | — | M4-01 已交付待确认；M4-02 未放行 |
| 2026-12-06 | M4-01 交付：Relay 契约/存储/路径/日志细化 | PRD HM-F01/F02、API §2.10、数据库设计 §3.2、技术设计 §4.8、decisions D-006 提议、本文件 §13 | 链接/表格/UTF-8 自查；未访问生产服务、未改代码 | — | M4-01 待用户确认；M4-02 未放行 |
| 2026-12-06 | 用户确认 M4-01 与 D-006，放行 M4-02（A-M4-01） | decisions D-006 已采纳；本文件第 3、8、10、11 节；路线图/CLAUDE | 用户回复“按建议来，确认 M4-01 和 D-006，放行 M4-02” | — | M4-02 进行中；M4-03 未放行 |
| 2026-12-06 | 用户批准 M4-02 拆分（A-M4-02-SPLIT）；放行 M4-02A | 本文件第 0、3.1、8、11、14 节 | 用户 AskUserQuestion 选择“拆为 02A + 02B” | — | M4-02A 进行中；M4-02B 未放行 |
| 2026-12-06 | M4-02A 交付：Relay 协议/存储内核与单测 | `core/relay/relay-contract.ets`、`core/crypto/pure-bytes.ets`、`core/crypto/sha256.ets`、`core/store/RelaySecretStore.ets`、`AssetRelaySecretStore.ets`、`RelayCredentialStore.ets`、PairingOffer/v2-handshake/ConnectionLogStore/HostRemoval 扩展、4 个测试文件、本文件第 14 节 | 本地单测 111/111、checker exit 0、G-BUILD exit 0；无新增文件警告 | — | M4-02A 待用户确认；M4-02B 未放行 |
| 2026-12-06 | 用户验收 M4-02A 并放行 M4-02B（A-M4-02B） | 本文件第 3、3.1、8、10、11 节；路线图/CLAUDE | 用户回复“按建议来，验收 M4-02A，放行 M4-02B” | — | M4-02B 进行中；M4-03 未放行 |
| 2026-12-06 | M4-02B 实现：Relay 链路/配对/恢复 + 自检页 | `core/relay` socket/link/RPC/director/HTTP、`features/pairing` 竞速/安装/恢复、`features/hosts` resume、`pages/RelayProbePage`、5 个测试文件、本文件 §15 | 本地 141/141、checker exit 0、G-BUILD exit 0；无新增文件警告 | 真实 Relay 未测 | M4-02B 待真实 Relay 验证；M4-03 未放行 |
| 2026-12-06 | 用户选择自行按 §15.4 执行真实 Relay 验证 | 本文件 §11、§15.4 | 用户回复“B，我自己按 15.4 测” | 结果待回填 | M4-02B 待真实 Relay 验证；M4-03 未放行 |
| 2026-12-06 | 用户报告测试完成、Relay 配对成功；M4-02B 验收；M4-03 放行 | 本文件第 3、3.1、10、11、15 节；路线图/CLAUDE | 用户回复“测试完成，能够配对成功，开始执行下一个任务” | 配对成功；resume/关闭码未逐项回填 | M4-03 拆分评估；M4-03A 待确认 |
| 2026-12-06 | 用户批准 M4-03 拆分（A-M4-03-SPLIT）；放行 M4-03A | 本文件第 0、3.2、8、11、16 节 | 用户 AskUserQuestion 选择“拆为 03A + 03B” | — | M4-03A 进行中；M4-03B 未放行 |
| 2026-12-06 | M4-03A 交付：逻辑连接层与直连→Relay 自动回退 | `logical-rpc-client.ets`、`rpc-client-contract.ets`、`HostConnectionManager`、调用方与运行时装配、`LogicalRpcClient.test`、本文件 §16 | 本地 146/146、checker exit 0、G-BUILD exit 0；无新增文件警告 | — | M4-03A 待确认；M4-03B 未放行 |
| 2026-12-06 | 用户验收 M4-03A 并放行 M4-03B | 本文件第 3.2、8、10、11 节；路线图/CLAUDE | 用户回复“按建议来，验收 M4-03A，放行 M4-03B” | — | M4-03B 进行中 |
| 2026-12-06 | M4-03B 交付：回切探测、凭据轮换、直连升级、路径标签 | `connection-path.ets`、`ConnectionPathLabel.ets`、`RelayMaintenance.ets`、`HostConnectionManager`、HomeFrame/ConnectionLogPage、字符串资源、3 个测试文件、本文件 §17 | 本地 154/154、checker exit 0、G-BUILD exit 0；无新增文件警告 | 真实桌面未测 | M4-03B 待确认；M4 里程碑待验收 |
| 2026-12-06 | 用户验收 M4-03B（本地门禁 + 已确认 Relay 配对）；M4 里程碑验收 | 本文件第 3.2、10、11、18 节；路线图/CLAUDE | 用户回复“B，验收 M4-03B，进入 M4 里程碑验收” | 真实桌面回切/轮换/升级留后续复测 | M4 完成；M5 未放行 |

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

完成条件：M4-01 至 M4-03 全部验收；门禁与真实 Relay 联调（按用户授权范围）有实际证据；协议对照、端侧存储与连接韧性文档已按实测结果回写。

## 13. M4-01 契约细化结论（2026-12-06）

### 13.1 已写入的权威文档

| 文档 | 章节 | 本任务新增/确认的内容 |
| --- | --- | --- |
| [PRD.md](../PRD.md) | HM-F01、HM-F02 | Relay 配对场景与字段边界；直连/Relay 自动竞速（无手动开关）、直连优先；多路径状态矩阵、切换/回切/退避/锁屏规则 |
| [API.md](../API.md) | §2.10 | Relay offer schema、`pairing.provisionRelay`/`pairing.getEndpoints`、外层 hello/move/close、内层 E2EE v2 relay context、Director resolve、Relay RPC、权限与日志脱敏 |
| [数据库设计.md](../数据库设计.md) | §3.2 | Asset 分键凭据、Preferences 元数据、overlay/journal、写入恢复顺序、移除清理、1024 B 上限 |
| [技术设计.md](../技术设计.md) | §4.8 | `@kit.NetworkKit` http/webSocket、逻辑连接层、路径切换/回切、输入不重放、HTTP 安全与测试边界 |
| [decisions.md](../decisions.md) | D-006 | 凭据分键存储与自动竞速；自动竞速已获用户确认，分储方案仍为**提议** |

### 13.2 关键结论

1. **配对竞速**：直连与 Relay 并行；直连优先；上次该网络直连成功时直连有 2.5 s 提前量；不增加手动路径开关（A-M4-PLAN，2026-12-06）。
2. **Relay offer**：8 字段严格校验；规范 HTTPS origin、16 字符 `relayHostId`、43 字符 invite、10 min + 30 s 过期、`e2eeFraming=2`、`scope:"runtime"` 禁止；`publicKeyB64` 必须规范 32 字节。
3. **安装幂等**：`provisionRelay` 只认 `committed` 的 `getEndpoints` 结果；journal 在首次网络请求前落盘；崩溃恢复不生成第二个 `reqId`。
4. **外层协议**：`relay-auth`/`relay-hello`/`relay-moved`；4401（仅 hello 明确拒绝）才是凭据撤销，4404 是宿主离线，4409 走 move；`attach-timeout` 允许一次 1–2 s 重拨；`signed-out` 不清配对。关闭码分类已在 M4-02A 实现并单测；鸿蒙 `webSocket` 的 4xxx/reason 透传实测留 M4-02B。
5. **内层**：E2EE v2 五键 relay context + 精确三键 `e2ee_auth`；Relay 不允许 legacy；M4-02A 已扩展握手校验（direct 四键 / relay 五键互斥），`e2ee_auth` 三键在 M4-02B 的物理通道落地。
6. **存储**：秘密 token 分键 Asset（每个 ≤256 B 目标、1024 B 硬上限），元数据/hash/version/expiry 放 Preferences；overlay 最后发布；移除顺序保证不出现“主机已删但 token 仍在”。分储方案见 D-006（已采纳，2026-12-06）；M4-02A 已实现并单测。
7. **路径管理**：引入逻辑连接层；直连优先、Relay 回退、15 s 直接回切探测（LAN/loopback 4 s、其他 12 s）；订阅重建、请求不重放、输入不重试；锁屏不后台重连。
8. **日志**：Relay 事件码与脱敏键已列出；invite/resume/pending/hash/deviceToken/公钥全文/配对码禁止落盘或进入报告。

### 13.3 未决与 M4-02/M4-03 必须验证

| 项 | 状态 | 处理 |
| --- | --- | --- |
| `relayHostId` 由 `publicKeyB64` 解码字节的最终派生校验 | **已核实并实现（M4-02A）**：`base64url(sha256(publicKey 字节)).slice(0,16)`，与 `relay-http-client.ts:115` 一致；本地向量通过 | 解析时校验；未通过不建立 Relay 路径；设备侧与桌面字节一致性留 M4-02B 建链前复核 |
| 鸿蒙 `webSocket` 对 4xxx 关闭码与 `attach-timeout`/`signed-out` reason 的透传 | 分类逻辑已实现（M4-02A）；SDK 声明有 `CloseResult.code/reason`，**透传行为未实测** | M4-02B 本地 WS 服务端逐码 + 设备测试；未验证前不据裸 4401 清配对 |
| `pairing.getDirectEndpoints` 经 Relay 的权限 | `rpc-caller-scope` 仅拒绝 delegated 手机；Relay 非 delegated 手机理论允许，未真实宿主验证 | M4-02B/M4-03 真实桌面验证；不支持则保留地址、不阻断 Relay |
| Director HTTP 超时/16 KiB/Retry-After 在鸿蒙 `http` 的实际表现 | 契约已写，设备未验证 | M4-02B 本地 Director 夹具 + 设备测试 |
| 用户授权真实 Relay 联调 | 已授权：用户本人桌面 + Orca Relay | M4-02B 起按此范围；不写真实令牌/主机信息到仓库/日志 |
| D-006 凭据分储 | 已确认并实施（M4-02A） | 若改方案先改 DB/API |
| 真实 Relay 配对码/跨网切换 | 未执行 | M4-02B 真实配对、M4-03 真实切换；不以 Mock 代替 |

### 13.4 自查

- 文档链接、表格列数、UTF-8（无 BOM）检查通过；未改业务代码、工程配置、依赖或 `../../mobile`/`../../src`。
- 未访问生产 Relay/登录/推送服务；未写入真实 invite/resume/device token、公钥全文、配对码、证书或主机信息。
- 未把 Android 代码当鸿蒙实现；所有协议字段/错误码均标注共享源码或 SDK 依据。
- 未将 M4-02/M4-03 标为可执行：真实 Relay 行为、关闭码透传、`relayHostId` 派生仍待 M4-02 验证。

## 14. M4-02A 交付记录（2026-12-06）

### 14.1 交付范围

- **offer 校验**：`PairingRelay` 8 字段严格校验（规范 HTTPS origin、16 字符 `relayHostId`、43 字符 invite、10 min + 30 s 过期、`e2eeFraming=2`）；Relay offer 要求规范 32 字节 `publicKeyB64`；`scope:"runtime"` 拒绝；未知键忽略。
- **`relayHostId` 派生**：解析时校验 `base64url(sha256(publicKey 字节)).slice(0,16)`，与桌面 `deriveRelayHostId`（`relay-http-client.ts:115`）一致。
- **v2 Relay 上下文**：hello/ready 的 `relay` 五键（含 `relayHostId`）与 direct 四键互斥；ready 必须回显 hello 的 transport/relayHostId；transcript 复用既有 TLV relay 字段。
- **协议解析**：`relay-hello`（拒绝/invite/resume 精确键集）、`relay-moved`、`MobileRelayEndpoint`、`DeviceCredentialInstalled`、安装状态、`DeviceResumeConfirmed`、`PairingGetEndpointsResult`、`provisionRelay` 参数；关闭码分类（仅 hello 明确拒绝 + 4401 为凭据被拒；`signed-out` 优先保留主机）。
- **存储**：秘密分键 Asset（`RelaySecretStore`/`AssetRelaySecretStore`，1024 B 硬上限）；Preferences 元数据（`orca:relayCredential.v1.<hostId>`、`orca:relayPairingJournal.v1`、`orca:relayDirectUpgrade.v1.<hostId>`、`orca:mobile-relay:host-overlays:v2`）；journal 元数据单键、三秘密分键；overlay 最后发布；删除顺序与失败重试接入 `HostRemoval`。
- **脱敏**：`redactConnectionLogText` 覆盖 `inviteToken`/`resumeToken`/`pendingResumeToken`/`newResumeTokenHash`/`expectedCurrentHash`/`deviceToken`/`publicKeyB64`/`credential`；修复 JSON `"key":"value"` 形式此前未脱敏的问题。
- **文件**：`core/relay/relay-contract.ets`、`core/crypto/pure-bytes.ets`、`core/crypto/sha256.ets`、`core/store/RelaySecretStore.ets`、`core/store/AssetRelaySecretStore.ets`、`core/store/RelayCredentialStore.ets`；修改 `features/pairing/PairingOffer.ets`、`core/transport/v2-handshake.ets`、`core/diagnostics/ConnectionLogStore.ets`、`features/hosts/HostRemoval.ets`、`features/pairing/PairingRuntime.ets`、`features/home/HomeFrame.ets`、`features/hosts/HostEditPage.ets`、`entry/src/test/StoreTestFakes.ets`、`entry/src/test/List.test.ets`。
- **测试**：`RelayContract.test.ets`、`RelayV2Context.test.ets`、`RelayStore.test.ets`、`RelayRedaction.test.ets`，新增 33 个用例。

### 14.2 验证

| 项 | 命令 | 结果 |
| --- | --- | --- |
| 本地单测 | `hvigorw test ...` + `node tools/assert-test-result.mjs` | `Tests run: 111, Failure: 0, Error: 0, Pass: 111`；checker exit 0 |
| G-BUILD | `hvigorw assembleHap ...` | exit 0，`BUILD SUCCESSFUL`；新增 Relay/哈希/存储文件无 ArkTS 警告 |
| 编码 | 回读检查 | UTF-8 无 BOM；中文直接书写 |
| 真实宿主/Relay | — | **未调用**：`provisionRelay`/`getEndpoints` 仅按 `pairing.ts:60-90` 与 `rpc-caller-scope` 源码只读核对；真实行为留 M4-02B |

### 14.3 关键实现说明

1. **纯 JS SHA-256**：本地单测环境不提供 `cryptoFramework`（实测 `SystemCapability.Security.CryptoFramework.MessageDigest` 不可用），而 `relayHostId` 派生与凭据哈希必须在本地门禁可验证，因此新增 `core/crypto/sha256.ets`，按 FIPS 180-4 实现并用空串/`abc`/长消息向量验证；v2 key schedule 仍使用系统实现，两者不互相替代。**设备侧与桌面 `createHash('sha256')` 的字节一致性未验证**；M4-02B 在建立任何 Relay 路径前必须复核。
2. **解析即校验派生**：`relayHostId` 在 `parsePairingOfferJson` 内校验，无需异步二次确认；不匹配的 offer 返回 `invalid-relay`。
3. **失败语义**：metadata 损坏视为无 Relay 凭据（fail-closed）；journal 不可解析时 `writeJournal` 抛错且不覆盖；overlay 损坏时阻止写入/删除，避免用空数组覆盖其他主机；锁屏/Asset 读失败返回 `unavailable`，不清理任何键。
4. **关闭码**：`classifyRelayClose` 仅在 `helloRejected && code===4401` 时返回 `credential-refused`；裸 4401/首帧超时归 `transport`；`signed-out` 优先于凭据拒绝，保留主机。

### 14.4 未包含（交 M4-02B）

- 外层 WebSocket 链路、Director WS/HTTPS、Relay RPC 与订阅、配对竞速与 `provisionRelay`/`getEndpoints` 安装、resume 连接。
- 设备/真实 Relay 验证、外层 `webSocket` 4xxx/reason 透传实测（分类逻辑已在 §14.3 完成）、B1 页面路径标签。
- 服务端 `pairing.provisionRelay`/`pairing.getEndpoints` 仅按 `pairing.ts:60-90` 与 `rpc-caller-scope` 源码只读核对，**本轮未调用真实宿主**。
- 配对竞速的 2.5 s 直连提前量依赖“上次该网络直连成功”的路径记忆，属 M4-03 路径管理；M4-02B 配对竞速按 Android 语义同时启动、直连平局优先（API §2.10.2 的提前量在 M4-03 落地）。
- M4-02B 未放行；本轮不建立任何网络连接，未访问生产 Relay。

## 15. M4-02B 交付记录（2026-12-06）

### 15.1 交付范围

- **传输层**：`RelaySocket` 抽象与 `WebSocketRelaySocket`；`RelayLink`（外层 `relay-auth`/`relay-hello`/`relay-moved` + 内层 E2EE v2 relay 五键）；`RelayRpcClient`（请求/订阅/超时）；`NetworkRelayHttp`（POST /v1/resolve，JS 计时器兜底 5 s/10 s）。
- **Director**：配对期 WebSocket move（只接受严格更新 epoch）；恢复期 HTTPS resolve（严格 schema、16 KiB、Retry-After 上限 120 s、epoch 不回退）。
- **配对**：`PairingService` Relay 分支：journal 先落盘 → 直连/Relay 并发竞速（直连平局优先）→ `provisionRelay` → `getEndpoints` committed 且逐字段一致 → ticket exchange → 写凭据/overlay → 主机记录 → 清 journal；旧宿主 `method_not_found`/`forbidden` 时直连成功则回退，不写 Relay 凭据。Relay 候选在 cell 4409/4503/1006/拨号超时时通过 Director move 解析并持久化新 cell 后重拨一次；director 确认当前分配时退避重拨当前 cell。内层 E2EE 鉴权拒绝映射为 `UNAUTHORIZED`，不当作外层凭据撤销。
- **恢复**：`RelayPairingRecovery` 按同一 `installReqId` 查询；`committed` 才发布；invite 未安装时同 reqId provision；过期 + 10 min 或全部拒绝才放弃。
- **Resume**：`connectHostViaRelay` 读取 overlay + current/grace token → Director resolve → Relay 连接；日志只含 host/epoch/code。
- **设备入口**：DevTools → “Relay 自检”，对带 Relay 凭据的主机执行 resume + status.get。
- **文件**：`core/relay/relay-socket.ets`、`websocket-relay-socket.ets`、`relay-link.ets`、`relay-rpc-client.ets`、`relay-director.ets`、`network-relay-http.ets`；`features/pairing/RelayPairingConnector.ets`（含 Director move 回退）、`RelayPairingRecovery.ets`，`PairingService.ets`（含共享 `publishCommittedRelayPairing`）/`PairingRuntime.ets`/`DirectPairingConnector.ets` 扩展；`features/hosts/RelayHostConnection.ets`；`pages/RelayProbePage.ets`、`DevToolsPage.ets`、`HomeFrame.ets`；测试 `RelayLink`/`RelayDirector`/`RelayPairing`/`RelayResume`/`RelayRecovery`。

### 15.2 验证

| 项 | 结果 |
| --- | --- |
| 本地单测 | `Tests run: 141, Failure: 0, Error: 0, Pass: 141`；checker exit 0（新增 30 例） |
| G-BUILD | exit 0，`BUILD SUCCESSFUL`；新增 Relay/HTTP/WebSocket/页面文件无 ArkTS 警告 |
| 覆盖（假 socket/HTTP） | hello 接受/拒绝、裸 4401、signed-out、moved、credential kind 不匹配、内层鉴权拒绝标记（映射 `UNAUTHORIZED`）、请求/响应、director move/resolve/Retry-After/16 KiB/超时预算、竞速平局、安装 committed/mismatch、直连回退、resume current/grace、journal 恢复/放弃。Relay 候选 8 s 拨号超时 → Director move 重拨为代码路径，未本地串测（见 §15.3 第 5、6 项） |
| 真实 Relay/设备 | **未执行**（需要用户桌面生成的 Relay 配对码；当前无连接设备） |

### 15.3 未验证与边界

1. **真实 Relay 配对/闭码透传**：`webSocket` 对 4401/4404/4409/4503 与 reason 的透传、`http` 超时/头部行为、Asset/Preferences 的 Relay 键落盘，均需真实桌面 + Relay 实测。
2. **设备侧 SHA-256 一致性**：纯 JS 实现已过 FIPS 向量；与桌面 `createHash('sha256')` 的字节一致性在真实配对建链前复核（offer 解析已依赖该派生）。
3. **自动路径选择/UI 使用**：M4-03 引入逻辑连接层后，Relay 配对的主机才会在首页/会话自动走 Relay；M4-02B 只提供配对、resume 能力与 DevTools 自检。
4. **journal 保留语义**：Relay 胜出但 `provisionRelay` 返回 `method_not_found`/`forbidden` 时，配对失败并保留 journal 至过期/恢复流程；不会立即清理。仅 `INVALID_OFFER`/`UNAUTHORIZED` 会立即清理。
5. **恢复期 director move**：恢复连接已通过 `onRelayMoved` 把新 cell/epoch 写回 journal；但“move → 持久化 → 重拨”的完整链路未在本地串测，真实 Relay 时验证。
6. **超时预算**：Relay 候选拨号 8 s + director 5 s + 重拨 8 s = 21 s，小于 25 s 配对总预算；剩余时间用于 provision/getEndpoints/exchange。慢 cell 可能提前触发 director 解析，属预期退避。
7. **崩溃恢复并发**：恢复与新配对同时发生时缺少 journal claim；当前窗口很小，M4-03 可加串行/claim。
8. **配对竞速提前量**：2.5 s 直连提前量依赖路径记忆，M4-03 落地；M4-02B 配对同时启动、直连平局优先。

### 15.4 真实 Relay 验证步骤（待用户）

> 2026-12-06：用户选择自行按本节执行真实 Relay 验证；用户报告“测试完成、Relay 配对成功”。resume 重启与关闭码/网络切换未逐项回填，留 M4-03/后续复测。

1. 桌面 Orca 生成含 Relay 的配对码/二维码。
2. 手机首页配对入口输入/扫码，确认主机出现且配对成功。
3. DevTools → Relay 自检 → 对主机执行 resume + status.get，记录结果。
4. 重启应用后重复第 3 步，确认 resume 无需重配。
5. 如可行，制造宿主离线/切网，记录关闭码与恢复行为。

## 16. M4-03A 交付记录（2026-12-06）

### 16.1 交付范围

- **逻辑连接层**：`LogicalRpcClient`（`core/transport/logical-rpc-client.ets`）实现 `RpcClientContract`；在物理会话之间迁移时先重建订阅、再原子切换、最后关闭旧会话；在途请求以 `LogicalClientCutoverError`（投递未知）失败，不重放；终端输入不缓存/不自动重试。
- **物理契约**：`RpcClientContract`（`core/transport/rpc-client-contract.ets`）；`DirectRpcClient` 与 `RelayRpcClient` 显式实现并新增 `isConnected()`。
- **连接管理器**：`HostConnectionManager` 改为持有逻辑客户端；直连失败（非鉴权/非协议拦截）且存在 Relay 凭据时自动调用 `connectHostViaRelay` 走 Relay；`HostConnectionSnapshot.path` 暴露 `direct`/`relay`；M3-06 前后台/网络恢复沿用 `connectEntry`，每次重连先 `detach` 逻辑客户端再迁移。
- **调用方**：`WorktreeStore`、`SessionPage`、`TerminalSettingsPage`、`TerminalProbePage` 的客户端类型改为 `LogicalRpcClient`；页面使用的 `request`/`subscribe`/`unsubscribe` 语义不变。
- **运行时**：`PairingRuntime` 把 Relay 存储、socket/crypto/http 注入 `HostConnectionManager`。
- **测试**：`LogicalRpcClient.test.ets` 5 例：请求/订阅、迁移重建订阅与在途请求拒绝、迁移失败保留旧路径、detach 后重建、close 拒绝在途。

### 16.2 验证

| 项 | 结果 |
| --- | --- |
| 本地单测 | `Tests run: 146, Failure: 0, Error: 0, Pass: 146`；checker exit 0（M4-03A 新增 5 例） |
| G-BUILD | exit 0，`BUILD SUCCESSFUL`；新增 `logical-rpc-client`/`rpc-client-contract` 无 ArkTS 警告 |
| 覆盖 | 订阅迁移、在途请求不重放、迁移失败回退、detach/重连、关闭清理 |
| 真实 Relay/设备 | **未执行**：直连失败自动走 Relay、切换后终端订阅重建需真实桌面 + Relay 验证 |

### 16.3 未验证与边界

1. **自动回退设备验证**：需一台已 Relay 配对的主机 + 关闭局域网直连，确认首页/会话自动走 Relay。
2. **订阅迁移实测**：终端标签/输出订阅在切换后重建需真实会话；本地仅用假物理客户端验证调用顺序。
3. **UI 路径标签**：`snapshot.path` 已提供，但 B1-09/10/11/21 的标签与状态展示属 M4-03B。
4. **回切/升级/轮换**：直连恢复回切、直连升级 Relay、租约续期/凭据轮换属 M4-03B。
5. **轮询期间的迁移**：15 s `status.get` 若遇切换会以投递未知失败并触发重连；未在真实网络抖动下验证。

## 17. M4-03B 交付记录（2026-12-06）

### 17.1 交付范围

- **路径分类**：`core/transport/connection-path.ets`：`relay` / `lan` / `tailscale`；Tailscale 判定对齐共享 `isTailscaleEndpoint`（`*.ts.net`、100.64/10、`fd7a:115c:a1e0::/48`）；回切探测超时 LAN/loopback 4 s、其他 12 s。
- **回切探测**：`HostConnectionManager` 在 Relay 在线时每 15 s 探测直连；只有直连 `status.get` 鉴权成功后才 `migrateTo` 回直连，失败保留 Relay 并重排；后台/断开/移除时清理探测定时器。
- **凭据轮换**：`features/hosts/RelayMaintenance.ets`：current 距到期 ≤7 天或存在 pending 时，pending → `provisionRelay` → `getEndpoints` committed → 提升；旧 current 转 grace，删除 pending；失败保留 pending 重试；同主机维护串行、轮询节流 1 h。
- **直连升级 Relay**：直连在线且无 Relay 凭据/overlay 时，`pairing.getEndpoints` 探测宿主 Relay endpoint；有 endpoint 时写 `orca:relayDirectUpgrade.v1.<hostId>` + pending token，`provisionRelay`（`authenticated-direct`）→ `getEndpoints` committed → 写凭据/overlay；当前路径保持直连。旧宿主 `method_not_found`/`forbidden` 时不留半成品。
- **路径标签**：`features/hosts/ConnectionPathLabel.ets`；B1-09 主机菜单显示 `Orca Relay` / `直连 · LAN` / `Direct · Tailscale` + endpoint；B1-21 连接日志头部显示当前路径并写入复制报告。B1-10/B1-11 设计稿只显示“已连接/副标题”，未新增路径标签（按设计保留状态文案）。
- **测试**：`ConnectionPath.test.ets`（3 例）、`RelayMaintenance.test.ets`（5 例：轮换提升/未到期/直连升级/不支持/既有 pending）。

### 17.2 验证

| 项 | 结果 |
| --- | --- |
| 本地单测 | `Tests run: 154, Failure: 0, Error: 0, Pass: 154`；checker exit 0（M4-03B 新增 8 例） |
| G-BUILD | exit 0，`BUILD SUCCESSFUL`；新增 `connection-path`/`RelayMaintenance`/`ConnectionPathLabel` 无 ArkTS 警告 |
| 覆盖 | Tailscale/LAN 分类、探测超时、轮换提升与 grace、未到期无请求、直连升级、升级不支持无半成品、既有 pending 同 reqId 提升 |
| 真实桌面/Relay | **未执行**：回切、轮换、直连升级需真实宿主；B1-09/B1-21 视觉未与设计稿逐状态比对 |

### 17.3 未验证与边界

1. **回切实测**：Relay 在线时恢复局域网直连，确认 15 s 内探测并切回；切换后终端订阅/输入不重复。
2. **轮换实测**：当前 Relay 凭据为 30 天，未进入 7 天窗口；需缩短宿主侧有效期或等待，或由 M4-03B 后单独构造测试凭据。
3. **直连升级实测**：需一台仅直连配对、但宿主已在 Relay 上的主机；`pairing.getEndpoints` 是否返回 endpoint 由真实宿主决定。
4. **UI 视觉**：B1-09 菜单路径行、B1-21 日志路径未截图比对；B1-10/B1-11 未新增路径标签，按设计稿保留“已连接”/副标题。
5. **租约**：Relay `leaseExpiresAt` 仅作为连接期限；到期由连接关闭/重连处理，未实现主动续租 RPC。
6. **pending 不可读**：轮换时 pending 元数据存在但 Asset 读不到（锁屏/暂时不可用）会直接等待解锁/下次重试，不生成第二个 `reqId`，也不清除 pending。
7. **直连升级探测**：宿主未登录 Orca 云会话或 `pairing.getEndpoints` 不支持时，每小时探测一次并记录 `relay-direct-upgrade` 信息事件，不写任何 Relay 状态。
8. **视觉比对**：B1-09 菜单路径行与 B1-21 日志路径只做了代码侧接入，未截图与设计稿逐状态比对；B1-10/B1-11 按设计稿保留“已连接”/副标题，未新增路径标签。

## 18. M4 里程碑验收记录（2026-12-06）

### 18.1 任务状态

| 任务 | 结果 | 验收依据 |
| --- | --- | --- |
| M4-01 | 已验收（2026-12-06） | 用户确认契约与 D-006；文档链接/表格/UTF-8 自查 |
| M4-02A | 已验收（2026-12-06） | 111/111、G-BUILD；用户确认 |
| M4-02B | 已验收（2026-12-06） | 141/141、G-BUILD；用户报告 Relay 配对成功（resume/关闭码未逐项回填） |
| M4-03A | 已验收（2026-12-06） | 146/146、G-BUILD；用户确认 |
| M4-03B | 已验收（2026-12-06） | 154/154、G-BUILD；用户选择本地门禁 + 已确认 Relay 配对，真实回切/轮换/升级留后续复测 |

**M4 状态：完成。**

### 18.2 最终门禁

- 本地单测：`Tests run: 154, Failure: 0, Error: 0, Pass: 154`；checker exit 0。
- G-BUILD：exit 0，`BUILD SUCCESSFUL`；M4 新增文件无 ArkTS 警告。
- 文档：链接 0 坏链；UTF-8 无 BOM。

### 18.3 已接受遗留项（不阻塞 M4）

1. 真实桌面回切探测（15 s）、凭据轮换（当前凭据 30 天，未进 7 天窗口）、直连升级 Relay。
2. Relay resume 重启与 4401/4404/4409/4503 关闭码的逐项设备记录。
3. B1-09 菜单/B1-21 日志路径标签的截图与设计稿比对；B1-10/B1-11 按设计稿未加路径标签。
4. 租约到期由断开/重连处理，无主动续租 RPC；pending Asset 不可读时等待解锁重试。
5. M4-02B 的 `outputAck` 不声明、`openInputSession` 未使用（M2 遗留，不属 M4 范围）。

### 18.4 后续

- **M5（推送通知）未规划、未放行**：需要用户授权访问推送网关/生产服务并确认平台方案（R-05 未决）。
- M4-03 改动尚未提交/推送；等待用户指示。

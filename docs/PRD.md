# 当前迭代产品需求文档：Orca 鸿蒙版首期

> 状态：v0.3，2026-12-04 由 M1-01 细化 M1 范围（HM-F01 直连、HM-F02、HM-F03、HM-F16）；2026-12-05 M2-01 细化 HM-F04 终端会话；2026-12-05 M3-01 细化 HM-F15 与 HM-F02 韧性；2026-12-06 M4-01 细化 HM-F01 Relay 配对与 HM-F02 多路径切换；其余条目仍为草案。
> 需求版本：v0.2。迭代名称：首期迁移（名称待定）。负责人：待确认。整理日期：2026-12-01，M1-01 更新 2026-12-04。
> 产品总览见 [PRODUCT.md](../PRODUCT.md)，本文件只定义首期范围与规则；协议细节以 [API.md](API.md) 为准。

## 1. 背景、问题与依据

- 问题：HarmonyOS 原生设备上没有 Orca 移动端；用户要求把 Android 版迁移为鸿蒙原生应用。
- 事实依据：Android 版能力见 `../../docs/site/content/docs/mobile.mdx`，实现见 `../../mobile/`。
- 假设（未验证）：鸿蒙用户需要的核心能力与 Android 用户一致；首期可只交付核心子集。

## 2. 目标与成功标准

| 目标 | 判断方式与口径 | 基线及依据 | 目标与观察周期 | 状态 |
| --- | --- | --- | --- | --- |
| 鸿蒙手机能与 Orca 主机配对并保持连接 | 在真实桌面上完成直连配对，重启应用后无需重新配对即可连上 | Android 版具备该能力；M1 只做直连 | M1 验收时人工验证 | 未确认 |
| 能处理“agent 等待输入”的核心场景 | 从通知或列表进入会话，看到最近输出并成功发送回复 | 同上 | M2/M5 验收 | 未确认 |
| 其他目标 | 待确认 | 无数据 | 待确认 | 未确认 |

## 3. 用户、角色与数据范围

| 角色或使用者 | 可见的数据范围 | 可创建 / 编辑 / 删除的对象 | 无权限与权限变化处理 |
| --- | --- | --- | --- |
| 已配对手机的持有人 | 与 Android 版一致：配对主机及其可达远程运行时上的工作区、文件、终端、agent | 由主机端授权决定；手机端仅能删除本机保存的主机记录 | 主机撤销设备后连接失败，提示重新配对（M1-05） |

不需要多角色、组织或多租户。权限校验由主机端执行，手机端隐藏入口不能代替校验。

## 4. 本期范围、优先级与非目标

下表“Android 现有能力”是迁移参照清单，来源为 `mobile.mdx` 与 `../../mobile/app/` 路由。首期交付按 D-002：HM-F01–F05、F15、F16；HM-F05 视推送网关结论（技术设计 R-05）可能降为 P1。

| 编号 | Android 现有能力 | 主要路由（Android 版） | 优先级 | 本期是否交付 | 前置依赖 |
| --- | --- | --- | --- | --- | --- |
| HM-F01 | 引导、配对（配对码 / 二维码 / 深链接，Relay 与局域网） | `mobile-onboarding`、`pair`、`pair-scan`、`pair-confirm` | P0 | 是（**M1 只做直连**；Relay 配对 M4） | 加密与连接链路 |
| HM-F02 | 主机列表、编辑主机名与地址、移除、连接状态与重连 | `index`、`h/[hostId]/edit`、`connection-log` | P0 | 是 | HM-F01 |
| HM-F03 | 工作区列表与 agent 状态（跨主机汇总） | `h/[hostId]/index`、`group/[groupId]` | P0 | 是 | HM-F02 |
| HM-F04 | 终端会话：查看回放、输入、快捷键行、Live 模式、选择复制 | `h/[hostId]/session/[worktreeId]`、`terminal-*` | P0 | 是（M2） | HM-F03，终端渲染方案 |
| HM-F05 | 通知与状态提醒（agent 完成 / 需要输入） | `notifications`、`notification-opt-in` | P1（R-05 降级：前台提醒 + 本地通知；远程推送为条件任务） | 是（M5-02；M5-03 条件不执行） | R-05 结论（2026-12-06）：网关暂不支持鸿蒙 |
| HM-F06 | Chat UI 会话视图、附件图片、斜杠命令、模型选择 | `session`（Chat 模式）、`native-chat-settings` | P1 | 否，后续里程碑 | HM-F04 |
| HM-F07 | 语音输入 | `voice-settings` | P2 | 否，后续里程碑 | 麦克风权限、音频方案 |
| HM-F08 | 源码管理：变更、暂存、提交、PR、Review | `source-control`、`pr`、`review` | P1 | 否，后续里程碑 | HM-F03 |
| HM-F09 | 文件浏览与预览 | `files/[worktreeId]`、`files/preview` | P1 | 否，后续里程碑 | HM-F03 |
| HM-F10 | 新建工作区（Smart / GitHub / Linear / GitLab / Branch / Name） | `new-workspace` | P1 | 否，后续里程碑 | HM-F02 |
| HM-F11 | Agent 账号切换与用量 | `h/[hostId]/accounts` | P2 | 否，后续里程碑 | HM-F02 |
| HM-F12 | Quick Commands、会话标签批量关闭 | `session` 内 | P1 | 否，后续里程碑 | HM-F04 |
| HM-F13 | 浏览器视图（Web / Mobile） | `browser-settings`、`session` 内 | P2 | 否，后续里程碑 | 屏幕投射或 WebView 方案 |
| HM-F14 | 任务、自动化、Agent 历史、MCP 服务器、Bots | `tasks`、`automations`、`agent-history`、`mcp`、`src/bots/` | P2 | 否，后续里程碑 | — |
| HM-F15 | 设置：外观、终端字体与按键、语言、排障、关于、连接日志 | `settings`、`appearance-settings`、`troubleshoot*`、`about`、`connection-log` | P0 | 是（M3） | — |
| HM-F16 | 协议版本不兼容拦截页 | 组件 `src/components/host-connection/ProtocolBlockScreen.tsx` | P0 | 是 | HM-F02 |

- P0 / P1 / P2 含义：待确认（建议：P0 为首个可用版本必需；P1 为功能对等的主要部分；P2 为后续增量）。
- 明确不做（建议，待确认）：Android 专有能力，如 Google Play 安装来源检测、GitHub APK 自更新卡片。
- 多语言：Android 版支持 11 种语言；首期语言已定为**简体中文 + 英文 + 跟随系统**（2026-12-05），执行任务 M3-01（方案与资源化清单）/M3-02（资源化）。

## 5. 核心流程与页面清单

设计稿批次 1 v0.1（2026-12-02 审核通过）为页面的唯一视觉依据；下表的页面编号对应 [docs/design/](design/README.md)。

| 场景 | 入口与使用者 | 前置条件 | 正常步骤 | 分支与异常 | 完成结果 | 页面 / 设计稿 |
| --- | --- | --- | --- | --- | --- | --- |
| F01-1 首次配对：配对码 / 粘贴 | 新用户；首页空态或添加电脑；手机持有人 | 桌面已生成配对码（Settings → Mobile 或 `orca pair --mobile`）；手机能直连桌面地址 | 1) 输入/粘贴代码；2) 解析为配对 offer；3) 显示配对确认（可选显示服务器名）；4) 确认后直连：默认 v2，旧桌面 4001 且该主机从未 v2 成功时回退 legacy；5) 鉴权并 `status.get` 探测；6) 若主机声明 `pairing.ticket-exchange.v1`，换取本机生成的设备令牌；7) 保存主机并进入首页/引导 | 代码缺失/格式错；`scope:'runtime'` 链接；代码过期、已使用或被轮换（宿主返回 unauthorized）；25 s 内未完成；网络不可达；存储失败 | 主机出现在列表并已连接；再启动可自动连接 | B1-03、B1-05 |
| F01-2 首次配对：扫码 | 新用户；首页添加电脑 → 扫码；手机持有人 | 同上；相机权限可用（M1-04） | 1) 打开扫码页并请求相机权限；2) 扫桌面二维码；3) 解析成功后进入配对确认；4) 后续同 F01-1 | 相机权限拒绝/受限；扫到下载码或非 Orca 二维码；解析失败；后续同 F01-1 | 同上 | B1-04、B1-05 |
| F01-3 首次配对：深链接 | 用户点击 `orca://pair?code=…` 或 `orca://pair#…` | 应用已安装；链接含有效代码 | 1) 唤起应用；2) 进入配对确认；3) 后续同 F01-1 | 链接缺少代码；代码无效；`scope:'runtime'`；后续同 F01-1 | 同上 | B1-03、B1-05 |
| F01-4 重新配对 | 已配对用户；主机菜单/配对失效提示 | 手机已有该主机记录（按 pinned 公钥识别） | 1) 重新扫码/输入新代码；2) 复用同一 host id/名称；3) 更新 endpoint、publicKey、设备令牌；4) 去重同公钥旧记录 | 旧记录清理失败不阻断新记录；新代码被拒时保留旧记录并提示 | 主机记录更新且连接恢复 | B1-03、B1-05、B1-09 |
| F02-1 启动与自动连接 | 已配对用户；打开应用 | 至少一台主机有可用凭据 | 1) 读取主机列表；2) 按 `lastConnected` 取最近 3 台自动连接；3) 其余显示“未连接”，点击再连；4) 连接成功后刷新工作区 | 凭据缺失 → “配对失效，重新配对”；凭据暂时不可读 → “配对暂不可用，解锁后重试”；连接失败按退避重试并显示状态 | 首页显示主机及连接/需要我状态 | B1-06、B1-07 |
| F02-2 手动连接 / 重连 / 断开 | 主机行长按菜单 | 主机已配对 | 1) 选择连接/重连；2) 显示连接中/重连中；3) 成功后进入或刷新主机页；4) 选择断开则关闭当前连接并显示未连接 | 重试 3 次内为“连接中”；12 次后或超过 60 s 未连通显示“无法连接”；已锁定到 v2 的主机拒绝 legacy 降级 | 连接状态与主机行一致 | B1-09 |
| F02-3 编辑主机 | 主机菜单 → 编辑电脑 | 主机记录存在 | 1) 编辑名称（手机覆盖名，空=使用桌面名）与地址；2) 地址规范化（host[:port] 或 ws(s)://，默认端口 6768，禁止路径/查询/用户信息）；3) 保存名称与地址原子写入；4) 刷新连接客户端。桌面报告新地址时，仅 `directEndpointOrigin='host'` 的地址可在已鉴权拨测成功后跟随；`manual` 地址永不自动改写 | 地址非法；主机已被移除；保存失败；地址变更后连接失败；宿主不支持地址跟随 | 名称/地址持久化，连接使用新地址 | B1-09 |
| F02-4 移除主机 | 主机菜单 → 移除；确认弹窗 | 主机记录存在 | 1) 确认移除；2) 先尝试注销推送（M5 前无此项）；3) 删除主机记录与设备令牌；4) 清理该主机的缓存、连接日志、临时文件与会话数据；5) 返回主机列表 | 删除失败 → 保留主机并提示重试；主机已不存在 → 幂等成功 | 主机与本地凭据不再存在 | B1-09 |
| F03-1 首页跨主机汇总 | 首页；已配对用户 | 主机列表已加载 | 1) 每台主机显示名称/描述、连接状态、工作区数、活跃 agent/需要我数量；2) 需要我数量按主机汇总；3) 点击进入主机页 | 无主机 → 空态与添加电脑；主机离线 → 保留上次计数并标注陈旧/不可达；没有任何主机连接 → 引导连接 | 用户可在首页看到各主机与 agent 概况 | B1-06、B1-07、B1-08 |
| F03-2 主机工作区与 agent 状态 | 主机页；已连接主机 | 已连接；`worktree.ps` 可读 | 1) 读取工作区全量快照；2) 按项目/仓库分组显示工作区行（名称、分支、仓库、状态、agent、未读、固定、关联 PR）；3) 订阅主机事件流，事件到达后重读；无事件的主机以 3 s（有行事件时 10 s）轮询兜底；4) 点击工作区进入会话/工作区（M1-06 的动态 Tab 与工作区页） | 离线 → 保留缓存并弱化显示，提供重连；空列表 → 空态；读取失败 → 错误与重试；agent 状态按优先级汇总 | 列表与 agent 状态随桌面变化在数秒内更新 | B1-07、B1-08、B1-10 |
| F16-1 协议不兼容拦截 | 连接并鉴权成功后读取主机状态时 | `status.get` 可读 | 1) 比较手机 `MOBILE_PROTOCOL_VERSION=3` 与主机 `minCompatibleMobileVersion`；2) 比较主机 `protocolVersion` 与 `MIN_COMPATIBLE_DESKTOP_VERSION=2`；3) 不兼容时显示拦截页，不继续加载工作区 | 手机过旧 → 提示更新手机应用；桌面过旧 → 提示在电脑上更新 Orca；字段缺失按 0 处理（旧桌面→桌面过旧）；`status.get` 读取失败 → fail-open（不拦截，标记状态不可读） | 用户看到明确原因与下一步；不进入不兼容的工作区 | B1-22 |

## 6. 单功能需求模板（M1 范围）

### HM-F01 配对（直连与 Relay）

- 优先级、本期范围：P0；配对码、扫码、深链接；M1 只做直连，M4 增补 Relay 邀请与直连/Relay 自动竞速。
- 使用者、入口与目标：新用户/已配对用户；首页空态、添加电脑、深链接；完成配对并建立可用连接。
- 前置条件、权限与数据范围：桌面生成一次性配对码；手机可直连桌面地址；相机权限仅在扫码时请求；配对代码最大 128 KiB，输入上限 129 KiB。
- 正常操作、成功结果、关联影响：见 F01-1–F01-4；成功写入主机记录与设备令牌，进入首页或引导。
- 取消、撤销、确认、重复操作与异常恢复：配对确认页可取消；同一公钥重新配对复用 host id；代码过期/已使用/轮换由宿主以 unauthorized 拒绝；25 s 配对预算超时后提示；取消/失败不写入半成品主机记录。
- 与 Android 版的差异：M1 不接 Relay；鸿蒙深链接与相机权限使用系统能力；协议握手与凭据存储由 M0 内核提供。

| 字段 / 规则 | 业务含义 | 必填与默认值 | 长度 / 范围 / 重复校验 | 适用条件 |
| --- | --- | --- | --- | --- |
| `v` | 配对 offer 版本 | 必填，必须为 2 | 仅接受 2 | 所有配对 |
| `endpoint` | 直连 WebSocket 地址 | 必填 | 1–16384 字符；ws/wss；保存后可在编辑页规范化 | 直连 |
| `deviceToken` | 配对码内的初始设备令牌 | 必填 | 1–65536 字符；成功后可能被 ticket exchange 替换 | 直连 |
| `publicKeyB64` | pinned 主机公钥 | 必填 | 1–4096 字符；32 字节 Curve25519 公钥（relay offer 要求规范 base64） | 所有配对 |
| `scope` | 配对用途 | 可选 | 仅 `mobile`；`runtime` 明确拒绝 | 所有配对 |
| `relay` | Relay 邀请 | 可选 | v1 对象，8 字段严格校验；`scope:"runtime"` 时禁止；M1 不建立 Relay 路径，M4 启用 | Relay 配对 |
| `hostDescriptor.installationId` | 主机安装标识 | 可选 | 字符串；读不到则忽略 | 所有配对 |

#### HM-F01 Relay 配对（M4，契约细化）

- 前置：配对 offer 含 `relay` 对象；手机可访问 `directorUrl`/`cellUrl` 的 `wss`/`https`；用户已在桌面登录 Orca Cloud，桌面已接入 Relay。
- Relay offer 字段与约束（与 Android/shared 契约一致，来源 `src/shared/remote-runtime/pairing/mobile-relay-pairing-offer.ts`）：
  - `relay.v=1`；`directorUrl`/`cellUrl` 必须是**规范 HTTPS origin**（无路径、查询、末尾斜杠；仅 `https:`）；
  - `assignmentEpoch` 为 `0..Number.MAX_SAFE_INTEGER` 的整数；`relayHostId` 为 16 字符 base64url；`inviteToken` 为 43 字符 base64url；
  - `e2eeFraming=2`；`inviteExpiresAt` 必须大于当前时间，且不超过 **10 分钟 + 30 秒时钟偏斜**；
  - `publicKeyB64` 必须为规范 32 字节 Base64（`^[A-Za-z0-9+/]{43}=$` 且解码后 32 字节）；
  - `scope:"runtime"` 与 `relay` 同时出现视为无效；未知键忽略，不因未知字段拒绝整个 offer。
- 配对路径：**不提供手动 Relay/局域网开关**（A-M4-PLAN，2026-12-06）。解析后并行尝试可用的直连与 Relay 候选；直连成功优先，Relay 仅作为不可达/失败时的路径。直连成功但 offer 含 Relay 时，仍通过已鉴权直连安装 Relay 凭据（`authorizationMode:"authenticated-direct"`），供后续切换；不把“已配对 Relay”误显示为当前正在走 Relay。
- 配对不写入半成品：Relay 配对先写恢复 journal（包含 `installReqId`、`resumeConfirmReqId`、待安装凭据哈希与秘密），安装状态经 `pairing.getEndpoints` 确认 `committed` 后才提升为持久凭据并保存 overlay；任一步失败保留可恢复 journal 或清理，不留下“有主机无凭据/有凭据无主机”。
- 异常：
  - invite 过期/被拒：不保存 Relay 路径；若直连仍成功则保留直连主机，否则提示重新生成配对码；
  - director 不可达/返回非 2xx：按 Relay 不可用处理，直连成功时不阻断配对；仅 Relay 可用时提示网络/服务不可用；
  - `pairing.provisionRelay`/`getEndpoints` 不支持（`method_not_found`/`forbidden`）：旧宿主按不支持 Relay 安装处理，不把已成功的直连配对回滚；
  - Relay 凭据被拒不得误判为桌面撤销设备；按关闭码/hello 证据区分（见 API §2.10）。
- 25 s 配对预算：与 M1 相同；超时只结束本次尝试，不改已有主机；取消后关闭所有候选 socket，不继续后台轮换。

| Relay 场景 | 触发 | 用户可见结果 | 不得发生 |
| --- | --- | --- | --- |
| 仅 Relay 可达 | 直连地址不可达，Relay 候选鉴权成功 | 配对成功，主机显示 `Orca Relay` 路径，可进入工作区 | 不显示直连在线；不跳过凭据安装确认 |
| 直连与 Relay 同时可用 | 两候选均成功 | 采用直连；后台/后续安装 Relay 凭据 | 不因 Relay 稍快而覆盖直连成功 |
| 直连成功、Relay 失败 | Relay invite 过期/拒绝/安装失败 | 直连配对成功；Relay 路径不可用 | 不把直连主机回滚；不写半套 Relay overlay |
| 直连失败、Relay 成功 | 局域网/Tailscale 不可达 | Relay 配对成功并显示 `Orca Relay` | 不把直连 endpoint 当作在线 |
| invite 过期 | `inviteExpiresAt <= now` 或超出 10 min + 30 s | 拒绝 Relay 候选，提示重新生成配对码 | 不向 director/cell 重试过期 invite |
| Relay 凭据安装状态不明确 | `getEndpoints` 无 `committed` 或结果不匹配 | 保留 journal/待恢复，不提升为主机凭据 | 不把 provision 响应本身当作已安装 |
| 已配对直连设备后台升级 Relay | 双方在线且宿主支持 | 安装凭据 + overlay，当前路径仍为直连 | 不在未提交时发布 `Orca Relay` 标签 |

- Relay 配对验收：
  1. 用仅 Relay 可达的配对码完成配对，重启应用后可用 `resumeToken` 恢复连接，不需重新配对。
  2. 同样条件下直连与 Relay 同时可用时选择直连；直连断开后可按规则切 Relay。
  3. invite 过期、director 不可达、凭据被拒、宿主离线分别显示可区分状态，不误报“设备被撤销”。
  4. 移除主机后 Relay 凭据、overlay、journal、日志均清理；日志/报告中无 invite/resume/device token、公钥全文或完整配对码。
  5. 旧宿主/旧版本不支持 Relay 方法时，直连配对与既有主机不受影响。

#### HM-F01 Relay 配对的字段边界

| 字段 / 规则 | 业务含义 | 必填与默认值 | 长度 / 范围 / 重复校验 | 适用条件 |
| --- | --- | --- | --- | --- |
| `relay.v` | Relay offer 版本 | 必填 | 仅 1 | 所有 Relay offer |
| `directorUrl` | Director HTTPS origin | 必填 | 规范 `https://host[:port]`；≤ 2048 字符 | Relay |
| `cellUrl` | 当前 Cell HTTPS origin | 必填 | 规范 `https://host[:port]`；≤ 2048 字符 | Relay |
| `assignmentEpoch` | Cell 分配代数 | 必填 | 非负安全整数 | Relay move 必须严格更大 |
| `relayHostId` | Relay 主机标识 | 必填 | 16 字符 base64url | Relay |
| `inviteToken` | 一次性邀请凭据 | 必填 | 43 字符 base64url；不得落日志 | Relay 首次配对 |
| `inviteExpiresAt` | 邀请过期时间（毫秒） | 必填 | 未来；≤ now + 10 min + 30 s | Relay |
| `e2eeFraming` | 端到端加密框架 | 必填 | 仅 2 | Relay；不允许降级 |
| `publicKeyB64` | pinned 桌面公钥 | 必填 | 32 字节规范 Base64 | Relay 额外要求 |

### HM-F02 主机列表、连接、编辑与移除

- 优先级、本期范围：P0；列表、状态、自动连接、手动连接/重连/断开、编辑名称与地址、移除、协议不兼容入口。
- 使用者、入口与目标：已配对用户；首页主机列表与主机菜单；管理主机并保持连接。
- 前置条件、权限与数据范围：主机记录与设备令牌可读；主机端授权决定可访问的数据。
- 正常操作、成功结果、关联影响：见 F02-1–F02-4；连接成功后可进入工作区；编辑地址后立即刷新连接；移除后本地凭据与缓存清除。
- 取消、撤销、确认、重复操作与异常恢复：移除需确认且失败保留主机；编辑保存为原子写入；重连沿用退避；鉴权失效进入 auth-failed，需重新配对。
- 与 Android 版的差异：鸿蒙后台/网络切换策略由 M3-06 细化；M1 只保证前台启动自动连接与基础重连；推送注销 M5 前不存在。

| 字段 / 规则 | 业务含义 | 必填与默认值 | 长度 / 范围 / 重复校验 | 适用条件 |
| --- | --- | --- | --- | --- |
| host id | 手机本地主机标识 | 生成 | 新配对 `host-<毫秒时间戳>`；同公钥重新配对复用 | 配对/存储 |
| name | 显示名 | 生成/可覆盖 | 新配对按 `Host N` 递增；手机覆盖名优先；空覆盖=使用桌面名 | 列表/编辑 |
| endpoint | 直连地址 | 必填 | `ws://` 或 `wss://`；默认端口 6768；不允许路径/查询/用户信息；编辑允许 host[:port] 简写 | 连接/编辑 |
| directEndpointOrigin | 地址来源 | 可选 | `host` 或 `manual`；manual 永不被自动改写 | 地址跟随 |
| lastConnected | 最近成功连接时间 | 成功连接后写入 | 有限数字；用于排序与自动连接 | 列表/自动连接 |
| credentialStatus | 凭据可用性 | 读取时计算 | `ready` / `temporarily-unavailable` / `missing` | 列表/连接 |

#### HM-F02 韧性规则（M3-06，直连）

- 适用范围：M3 只覆盖直连；Relay 路径留 M4。设备令牌按数据库设计 §3 使用 `DEVICE_UNLOCKED`，锁屏时可能读不到令牌。
- 后台策略：**不申请长时后台任务、不保活 WebSocket**。回前台立即检查连接并按需重连；网络变化时主动断开并重连，不等待超时。依据：鸿蒙后台冻结行为由系统决定；现有 `EntryAbility.onForeground/onBackground` 只打日志（`entry/src/main/ets/entryability/EntryAbility.ets:86-93`）。
- 恢复规则：

| 场景 | 规则 | 用户可见状态 | 不得发生 |
| --- | --- | --- | --- |
| 切后台 < 30 s | 保持状态，不主动断开；系统若冻结/断网，回前台按“连接不可用”处理 | 回前台 5 s 内恢复 ONLINE 或显示断线横幅 | 不重复发送输入、不复用半开 socket 发请求 |
| 切后台 30 s / 2 min | 不依赖后台连接；回前台立即检查令牌与 socket，必要时关闭旧 socket 并按退避重连 | 5 s 内 ONLINE，或明确显示重连/离线 | 不在后台无限重试、不把旧连接当成在线 |
| 锁屏 / 令牌不可读 | `DEVICE_UNLOCKED` 导致读取失败时进入“暂不可连接”，不尝试鉴权、不写日志中的令牌 | “解锁后重试”/离线 | 不把令牌读取失败当作重新配对，不清除主机 |
| 断线（socket close/网络错误） | 沿用 M1 退避；鉴权成功后重置计数；鉴权失效进入 auth-failed 并停止自动重试 | 断线横幅 + 状态 | 不自动重放终端输入/请求 |
| 桌面重启 | socket 关闭后按退避重连；令牌仍有效则自动恢复；宿主拒绝鉴权则 auth-failed | 重连→恢复/需重新配对 | 不需要用户手动点击即可重连（auth-failed 除外） |
| 网络切换（Wi-Fi/移动数据/地址变化） | 监听系统网络变化；旧连接主动关闭，新网络可用时重连；去抖 ≥500 ms，避免切换风暴 | 短暂重连/离线 | 不在每个事件上并发拨号；不重置手动断开/auth-failed/protocol-blocked |
| 协议不兼容 | 沿用 M1：鉴权后判定，进入 PROTOCOL_BLOCKED；不因网络/前台恢复而清除 | 拦截页 | 不重连风暴、不清配对 |
| 发送中/未知投递 | 请求在断线时以“投递未知”失败；终端输入不缓存重放，草稿保留 | 发送失败提示 + 草稿 | 不自动重试、不重复发送 |

- 前后台判定：回前台时若当前状态不是 ONLINE，立即重连；若 ONLINE 但最后入站超过 15 s（或 socket 已关闭），关闭旧 socket 并重连；否则复用。实现可在 M3-06 调整阈值，但必须满足 30 s/2 min 验收。
- 网络监听：`@ohos.net.connection` 的 `register` + `on('netAvailable'/'netLost'/'netCapabilitiesChange')`；需声明 `ohos.permission.GET_NETWORK_INFO`（普通权限，SDK 声明 `@since 8/9`）。网络恢复后仅重连未手动断开、非 auth-failed、非 protocol-blocked 的主机。
- 验收：
  1. 前台连接后切后台 30 s 返回：≤5 s 恢复 ONLINE；终端回放不重复，输入草稿不丢。
  2. 切后台 2 min 返回：同上；连接日志含 `app-backgrounded`、`app-foreground`、必要的 `socket-closed`/`retry-scheduled`。
  3. 锁屏后回前台：不崩溃、不误报“需重新配对”；解锁后 5 s 内恢复或显示可重试离线。
  4. 断开 Wi-Fi/切换网络：旧连接关闭，恢复网络后自动重连；不产生重复请求/输入。
  5. 桌面重启：socket 断开后自动重连成功；若桌面撤销配对，进入 auth-failed 且提示重新配对。
  6. 重连期间发送输入：显示失败并保留草稿；恢复后不自动重发。

#### HM-F02 多路径连接与切换（M4）

- 范围：在既有直连管理上增加 Relay 路径；一个主机最多一个活动连接，但可同时尝试直连与 Relay 候选（自动竞速）。**不增加手动路径开关**（A-M4-PLAN）。
- 路径标签：`Orca Relay`、`直连 · LAN`、`Direct · Tailscale`；状态与设计稿 B1-09/B1-10/B1-11/B1-21 一致。
- 选择与切换：
  1. 上次在该网络直连成功时，直连获得 **2.5 s 提前量**；否则直连/Relay 从 0 开始竞速（来源 `mobile-relay-direct-grace-timer.ts`）。
  2. 直连优先；仅当直连不可达、鉴权失败或竞速中未成功时采用 Relay。已建立的直连在后台可按直连升级控制器安装 Relay 凭据，但不强制切换。
  3. Relay 连接中周期探测直连（15 s 间隔；LAN/loopback 4 s、其他 12 s 超时），恢复后按迟滞规则回切；不得在每次网络回调上并发拨号。
  4. 路径切换使用逻辑客户端迁移：活动订阅重建、在途请求按“投递未知”失败、不重放；终端输入不缓存/不自动重试，草稿保留。
- 失败与退避：
  - Relay 传输失败 250 ms–30 s 全抖动；宿主离线（4404）5–10 s 起、上限 60 s；被 gate 的凭据重探 60 s–15 min；director `Retry-After` 上限 120 s，且只作下限、不加速。来源 `mobile-relay-retry-delays.ts`。
  - `4401` 仅当 `relay-hello` 明确拒绝时判为凭据被拒；裸 4401/连接前关闭不判撤销。`4404` 是宿主离线，不是凭据失效；`4409` 错误 cell 走 director 解析；`signed-out` 表示桌面云会话退出，需桌面重新登录。
  - 锁屏/`DEVICE_UNLOCKED` 不可读：不发起 Relay 重连/轮换，不误报 auth-failed；解锁回前台恢复。
- 状态矩阵：

| 场景 | 连接路径 | 用户可见状态 | 禁止 |
| --- | --- | --- | --- |
| 直连可用 | 直连 | 直连 · LAN/Tailscale | 不创建多余 Relay 活动连接 |
| 直连不可达、Relay 可用 | Relay | Orca Relay | 不显示直连在线 |
| Relay 断线、直连仍不可达 | Relay 重试/退避 | 重连/离线 | 不在退避中并发拨号 |
| Relay 期间直连恢复 | 先探测后迁移 | 短暂切换后直连 | 不在未鉴权探测成功前切路径 |
| 桌面离线 | 保留路径 | 主机离线/重连 | 不误报凭据撤销 |
| 桌面云会话退出 | 保留主机 | 需桌面登录/离线 | 不自动清除配对 |
| 设备凭据被拒 | 停止自动重试 | 需重新配对/授权 | 不静默改用另一凭据版本 |
| 锁屏令牌不可读 | 暂停 | 解锁后重试 | 不后台重连或轮换 |

- 验收：
  1. 直连可用时始终优先直连；关闭直连后自动切 Relay，工作区/终端可继续。
  2. 恢复直连后按迟滞回切，不重复发送终端输入、不丢草稿/主机记录/凭据。
  3. 桌面离线、云会话退出、凭据被拒三种状态可区分，不互相误判。
  4. 切换期间已打开订阅能重建；在途请求以未知投递失败，不自动重试。
  5. 锁屏/后台/网络切换沿用 M3-06 语义，不产生后台无限重试。

### HM-F03 工作区与 agent 状态

- 优先级、本期范围：P0；跨主机主机概况、单主机工作区列表、agent 状态、实时更新。
- 使用者、入口与目标：已配对用户；首页与主机工作区页；快速判断哪些工作区/agent 需要我。
- 前置条件、权限与数据范围：主机已连接；`worktree.ps` 可读；主机端权限决定可见工作区。
- 正常操作、成功结果、关联影响：见 F03-1/F03-2；列表随 `runtime.clientEvents.subscribe` 的 `worktreesChanged`/`reposChanged`/`worktreeRowsChanged`/`agentListChanged` 更新；离线保留缓存并标注。
- 取消、撤销、确认、重复操作与异常恢复：断线自动重连；读取失败提供重试；空列表与“没有 agent 运行”区分；不把未知状态当作已完成。
- 与 Android 版的差异：M1 只读列表与状态；动态 Tab、智能体 Tab 的交互按 B1-07/B1-08 在 M1-06 实现；终端会话在 M2。

| 状态 | 含义 | 展示优先级 | 备注 |
| --- | --- | --- | --- |
| permission / blocked / waiting | agent 等待用户输入或授权 | 最高 | 首页“需要我”计数来源 |
| working | agent 正在工作 | 次高 | `workingMode=monitoring` 显示为监控 |
| failed | 明确失败 | 高 | 与 waiting 同时存在时 waiting 优先 |
| unconfirmed | 结束无法确认 | 中 | 不等于完成 |
| interrupted | 用户停止 | 中 | 不折叠为成功 |
| done | 正常完成 | 低 | 可被清除已读（M1-06 按稿） |
| inactive / active | 无活动/活跃 | 显示依据 | `isArchived` 行隐藏 |

### HM-F04 终端会话

- 优先级、本期范围：P0；M2 只做终端会话（回放、实时输出、输入、快捷键行、Live、选择复制、会话标签、字号），不做 Chat UI（HM-F06）、Quick Commands（HM-F12）与终端设置完整页（M3）。
- 使用者、入口与目标：已配对用户在主机工作区页点击终端工作区；查看最近输出并继续与 agent/终端交互。
- 入口与数据：
  - 会话页参数：hostId、worktreeId；进入后用 `session.tabs.list {worktree:'id:<worktreeId>'}` 读取会话标签，M2 只展示 `type === 'terminal'` 的标签及活动标签计数。
  - 回放/实时：对活动终端调用 `terminal.subscribe`（带 viewport；M2 不声明 `outputAck`，原生 bridge 无 `onParsed`），首帧 `subscribed`/`scrollback` 建立 xterm，随后 `data` 输出；切换标签时退订旧终端并订阅新终端。
  - 新建：B1-11 空态“新建终端”调用 `session.tabs.createTerminal`（`worktree:'id:<id>'`、`clientMutationId`、`activate/select`）；不使用 `terminal.create` 作为主路径（Android 版使用 session tab 创建）。
- 标签与操作（B1-12）：
  - 菜单：重命名（`terminal.rename`）、清空终端（`terminal.clearBuffer`）、关闭标签页、关闭其他标签页、关闭左侧标签页、关闭右侧标签页；桌面/手机显示模式（`terminal.setDisplayMode`）在 M2 实现。
  - 批量关闭仅在 M2 的终端标签范围内由客户端逐项调用 `session.tabs.close`（`reason:'user'`，带 `terminal` 句柄）；不使用 `terminal.closeAll`（它会关闭整个工作区的终端）。关闭前对工作中/等待中的 agent 显示停止确认；已完成标签批量关闭显示数量确认。
  - “切换到聊天”属于 HM-F06，M2 隐藏/禁用；Quick Commands、worker auto-close、浏览器/文件标签不在 M2。
- 输入（M2-04）：
  - `terminal.send {terminal,text,enter,client:{id,type:'mobile'}}`；断线时不得缓存并重放到重连（`failWhenDisconnected` 语义）；发送失败保留草稿，不自动重试未知投递。
  - 快捷键行发送控制序列（`terminal.send`，不追加回车）；IME 组合期间不逐字发送，提交后发送；M2-05 Live 以 composer 聚焦态按 diff 直接 `terminal.send`，`terminal.openInputSession` 未启用（D-004 实现备注）。
- 输出确认与流量：
  - M2 **不声明** `outputAck`：原生 ArkWeb bridge 丢弃 `write` 的 `onParsed`，无法按 xterm 实际解析单元回 ack；宿主走 legacy 流，不伪造 ack。若宿主 credit 策略要求 ack，另行提案页面级解析回执（D-004）。
  - `rpc.staged-reply.v1` 不在 M2 声明；`terminal.list`/`session.tabs.list` 预期单帧；若宿主返回 `reply_staged`/`reply_too_large`，会话页显示列表错误并允许重试，不自行降级。
  - `transport.compressed-frames.v1` 不在 M2 声明；先以未压缩 1 MB/30 分钟实测，必要时另行提出压缩变更并获用户批准，不在本任务静默开启。
- 字号（B1-13/M2-05）：本地偏好键 `orca:terminalTextScale`（十进制 scale 字符串）；手机默认 13px（scale 1.0）、平板默认 15px；范围 8–26px，按整点对齐；`orca:terminalFontStyle` 留给 M3 设置页。弹层不遮暗终端背景，滑动实时预览。
- 状态：加载（连接/订阅）、空（无终端标签，显示“新建终端”）、正常（回放+实时）、断线（顶部横幅+保留回放）、提交中（发送按钮加载+保留原文）、Live、搜索/无匹配（M2 会话标签条无搜索；B1-10 工作区搜索属 M1-06）。
- 设计稿：B1-11（会话页正常/加载/空/断线/提交中/Live）、B1-12（标签长按菜单/批量关闭确认）、B1-13（字号弹层）；终端区浅/深主题固定 `terminal_bg #1a1b26`。
- 验收：从工作区进入会话看到最近输出；真实桌面发送回复后 agent 继续；中文输入法、长按选择/复制、快捷键行可用；浅/深系统主题下终端背景固定；1 MB 输出与 30 分钟持续输出无明显卡顿/内存持续增长；与 B1-11/B1-12/B1-13 各状态稿一致。
- 测试与 Mock 限制：Mock 仅支持 `session.tabs.list/subscribe/unsubscribe`、`terminal.list/subscribe/send/unsubscribe`，不支持 create/close/rename/clear/ack/openInputSession/viewport/displayMode；上述能力必须在用户真实桌面验证，不得用 Mock 假成功代替。

### HM-F05 通知与状态提醒（M5）

- 优先级、本期范围：**P1**。R-05 结论（2026-12-06）：Orca 云推送网关当前不支持鸿蒙平台（`MOBILE_PUSH_PLATFORMS=['ios','android']`，网关契约不在本仓库），按 D-002 降级为**前台连接内状态提醒 + 本地系统通知 + 通知设置**；远程推送（M5-03）为条件任务，不执行。不得宣称后台/离线云推送，不申请长时后台保活。
- 使用者、入口与目标：已配对用户；首次引导 B1-02 步骤 2、设置 → 通知（B1-14）、前台任意页面；当已连接主机上的 agent 需要输入或完成任务时，及时收到本地提醒并一键进入对应会话。
- 通知来源：
  - 首选桌面通知流 `notifications.subscribe`（权限 `workspace`，手机可用），参数 `{includeDesktopSuppressed:true}`；事件 `ready`/`notification`/`dismiss`/`end`。`notification` 提供 `source`（`agent-task-complete`/`terminal-bell`/`test`/`plugin`）、`agentState`、`title`、`body`、`worktreeId`、`paneKey`、`executionHost`、`notificationId`、`notificationSeq`、`notificationEpoch`、`desktopAllowed`、`desktopAway`、`attentionKey`、`emittedAt`。
  - 降级来源：旧宿主不支持通知流或订阅失败时，使用 `WorktreeStore` 每 3 s 快照的状态边沿（首次加载建立基线，不误报）：agent 进入 `waiting`/`blocked`/`needs-input` 视为 `needs-input`；从 `working` 进入 `done`/`failed` 视为 `finished`。降级模式无 `desktopAway`，`onlyWhenDesktopAway` 不生效并在 B1-14 禁用该行、提示“当前主机不支持桌面离开检测”。
- 投递规则（B1-14）：
  - 总开关 `orca:pushNotificationsEnabled`：`unset`（未引导）/`enabled`/`disabled`；首次引导开启或跳过都写入明确值。
  - `orca:notificationDeliveryPreferences`：`onlyWhenDesktopAway`（默认 true）、`onlyWhenAgentNeedsInput`（默认 false）、`sound`（默认 true）、`suppressWhileViewing`（默认 true）；JSON 损坏回退默认值。
  - 过滤顺序：`desktopAllowed === false` 丢弃；`onlyWhenDesktopAway && desktopAway === false` 丢弃（仅流模式）；`onlyWhenAgentNeedsInput` 仅保留 `agent-task-complete` 的 `needs-input`；`suppressWhileViewing` 且正在查看同一 `(hostId, worktreeId)`（有 `paneKey` 时一并比较）丢弃；声音只影响本地通知 sound。
  - 去重/冷却：`notificationEpoch + notificationSeq`（无 seq 用 `notificationId`）去重；同一 `attentionKey ?? worktreeId ?? 'global'` 5 s 内只投递一次（最多 50 个 key）。`dismiss` 取消对应本地通知。
  - 角标：本地通知发布后按已连接主机的 `needsYou` 总数 `setBadgeNumber`；关闭通知、移除主机或无主机时清零。
  - 测试通知：B1-14 使用本地 `publish`；不调用 `notifications.testPush`（M5-03 条件任务）。
  - 前台提醒形态：以本地系统通知为主，不额外叠加应用内横幅（设计稿未定义横幅，避免同一事件双重提醒）；应用内仅更新角标与设置页状态。
- 点击跳转：本地通知携带 `WantAgent` 参数 `{hostId, worktreeId, paneKey?, executionHost?}`；`EntryAbility.onCreate`/`onNewWant` 解析并延迟到 UI 就绪后进入 `Session`；主机离线/凭据失效 → 主机页错误态；主机已移除 → 首页提示。冷/热启动共用同一路由函数。
- B1-02 步骤 2：入口为首次引导；`normal`（说明 + 开启/跳过）、`submitting`（请求系统权限/保存）、`error`（保存失败）。开启调用 `requestEnableNotification(context)`（@since 10）；系统拒绝时显示引导但不阻断引导完成；跳过写 `disabled`。
- B1-14 六态：`normal`（已开启 + 投递规则）、`optin`（未开启引导）、`loading`（读取偏好/权限）、`empty`（关闭后收起规则）、`submitting`（测试通知发送中）、`error`（系统通知禁用或保存失败）。行：总开关、四个投递规则、系统禁用提示 + 打开系统设置（`openNotificationSettings(context)`，@since 13）、测试通知。
- 权限与系统状态：`isNotificationEnabled()`（@since 11）读取；系统禁用时总开关不可用并显示“通知已在系统设置中关闭”；从系统设置返回前台重新读取。应用内开关与系统权限分离：系统未授权时保留用户偏好但不投递。
- R-05 偏差与文案：不建应用内历史收件箱（系统通知中心承载）；隐藏 Android “7 天未打开后暂停推送” footer（本地通知无此机制）；文案不出现“后台/离线推送”；B1-02 步骤 2 的说明文案同步改为前台提醒；`onlyWhenDesktopAway` 在降级模式禁用并提示。
- 异常与边界：主机断线/Relay 切换期间不重复投递；同一通知只展示一次；通知发布失败不阻断会话；移除主机后取消该主机通知并清理 watermark；锁屏/后台不重连、不补发（D-005）。
- 验收：
  1. 首次引导开启/跳过均持久化；系统拒绝时显示引导；重启后保持。
  2. B1-14 六态与浅/深主题、320 vp 与设计稿一致；系统禁用提示与打开设置可用；测试通知可触发。
  3. 模拟或真实桌面 agent 进入 `needs-input`/`finished` 时，前台收到本地通知；当前正在查看同一会话时不重复；5 s 内同一工作区不重复；`onlyWhenAgentNeedsInput` 能过滤 finished；关闭 `sound` 后静音。
  4. 点击通知冷/热启动进入对应会话；主机离线/凭据失效/已移除时按回退路径处理；角标随 needsYou 变化并在关闭/移除后清零。
  5. 旧宿主/通知流不可用时，状态边沿降级仍能提醒；`onlyWhenDesktopAway` 行禁用并提示。
- 测试与 Mock 限制：Mock 不提供 `notifications.subscribe`/推送；通知流与真实点击跳转需用户真实桌面验证；本地通知/权限/角标可在模拟器验证。不得用本地测试通知冒充远程推送验收。


### HM-F15 设置、外观、语言、终端设置与按键、排障、关于、连接日志

- 优先级、本期范围：P0；M3 实现 B1-15 至 B1-21 的设置/诊断切片。通知设置与通知引导（B1-14）归 M5；聊天/语音/浏览器设置（HM-F06/F07/F13）不实现业务页；应用更新检查归 M6。
- 使用者、入口与目标：已配对或未配对用户从首页齿轮进入设置；切换主题/语言，调整终端外观与按键，查看脱敏连接日志、运行排障、查看关于信息。
- 入口与导航：
  - 首页齿轮 → 设置首页（B1-15）；返回首页。
  - 设置首页“外观”→ B1-16；“终端”→ B1-17；“故障排查”→ B1-19；“关于”→ B1-20；“隐私政策/支持”打开外部链接。
  - 排障页“连接日志”→ B1-21；连接日志也可从主机菜单进入（若 M1 保留入口）。
  - 终端设置“按键行”→ B1-18。
  - 开发自检页：仅在调试构建可见（设置首页底部“开发自检”行，已采纳）；发布前 M6 移除。此前 M1 的首页齿轮临时入口在 M3-03 切换为设置首页。
- 共同规则：设置写入采用 Preferences（数据库设计 §3）；成功后即时生效并持久，失败保留旧值并提示；外部链接失败提示“无法打开链接，请重试”，不崩溃；所有页面遵循 B1-15 至 B1-21 的浅/深色、320 vp 与英文稿（若该页有英文稿）。

#### HM-F15-1 设置首页（B1-15）

- 三组卡片与顺序按稿：外观/通知/语音；终端/聊天/浏览器；故障排查/关于/隐私政策/支持。图标块 28×28 vp、圆角 10 vp（`radius_tile`），行最小高 48 vp。
- 行值：外观显示“系统/浅色/深色”当前值；关于显示版本号；外部行带 ↗。
- M3 可进入：外观、终端、故障排查、关于、隐私政策、支持。通知（M5）与聊天/语音/浏览器（P1/P2）**已采纳建议**：保留设计稿行，点击提示“后续版本支持”或禁用；不得把未实现页面伪装成可用。
- 状态：本地静态页，无加载/空/错误态；读取偏好失败时使用默认值并显示默认值，不阻塞进入其他页。
- 验收：浅/深、英文稿与 B1-15 比对；各已实现行进入正确页面；未实现行不产生空白页或崩溃。

#### HM-F15-2 外观与语言（B1-16）

- 主题：分段控件“系统/浅色/深色”，默认系统。选择后调用 `ApplicationContext.setColorMode`（`ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET/LIGHT/DARK`，SDK @since 11）；`orca:appearance` 持久化；系统模式跟随系统深浅变化。首帧由启动页遮住，避免闪白。
- 语言：首期仅“系统（当前语言）/English/简体中文”，默认系统。设计稿含 8 种语言，首期按用户决定**只显示 3 项**（偏差记入 M3-03/design README）。
  - 持久化 `orca:uiLanguage`（`system` / `en_US` / `zh_CN`）。
  - 应用：`i18n.System.setAppPreferredLanguage`（SDK @since 11；声明说明设置偏好，冷启动生效）用于系统记录；`ApplicationContext.setLanguage`（@since 11，主线程、页面已加载）用于当前会话即时切换。切换后刷新根页面/语言 revision；M3-02 实测资源是否即时刷新；若必须冷启动才生效，显示“重启后生效”并记偏差，不伪造即时。
  - “跟随系统”：保存 `system`，`setAppPreferredLanguage('default')`，当前语言取 `i18n.System.getSystemLanguage()`；系统语言变化时（`onConfigurationUpdate` 或 `ApplicationContext.on('environment')`）刷新。若应用已显式设过语言，SDK 声明系统语言变化不触发该回调；M3-02 需实测并给出“返回前台/重启”兜底。
  - 不支持的系统语言回退英文；资源缺失回退英文（`DEFAULT_LOCALE`）。
- 用量百分比：分段“已用/剩余”，默认已用；键 `orca:usagePercentageDisplay`，影响首页/智能体页的用量条；无用量数据时不显示。
- 状态：本地即时页，无加载/空/错误态；保存失败保留旧值并提示。语言/主题切换不丢当前导航栈；若平台要求重启，显示明确提示。
- 验收：主题三选一即时生效并重启保持；语言三选一即时（或按实测提示重启）并持久；B1-16 布局/分段/行与设计稿一致（语言项数量差异有记录）。

#### HM-F15-3 终端设置（B1-17）

- 预览块：固定 `terminal_bg` 深色，示例命令、当前字号与列数、路径；实时反映字体/字号/行距变化。无已配对主机时预览仍显示默认样例，并提示“配对后可应用到会话”；不把预览当作真实终端。
- 字体：系统等宽字体、Courier New、JetBrains Mono、Fira Code、Geist Mono（鸿蒙不提供 Menlo；菜单按实际可用字体过滤）。`orca:terminalFontStyle.font`。
- 字号：8–26 磅，滑杆拖动预览、松手提交；与 B1-13 共用 `orca:terminalTextScale`（十进制 scale），不得出现两套键；提交后更新 `set-font-scale`。
- 行距：紧凑/标准/宽松，对应 1/1.15/1.3；字重：细/常规/中，对应 300/400/500；`orca:terminalFontStyle` JSON 保存。
- “离开应用时”（按主机）：手机尺寸（ms=null）/1 分钟/5 分钟/30 分钟；调用 `terminal.getAutoRestoreFit` 读取、`terminal.setAutoRestoreFit {ms}` 保存；离线主机行显示“离线”并禁用；不写入本地偏好（值在宿主）。
- “按键行”→ B1-18。
- 状态：正常与未配对电脑空态；无异步加载/错误态；RPC 失败保留旧值并提示，本地写入失败同样回滚。
- 验收：改动在会话页生效并持久；B1-13 与会话页字号同源；按主机设置需真实桌面；与 B1-17 各状态稿一致。

#### HM-F15-4 终端按键（B1-18）

- 内置键：Esc/Tab/Enter/Shift+Tab/Space/⌫/Del/↑/↓/←/→/Home/End/PgUp/PgDn/Ctrl+C/D/L/Z/R/A/E/W/U 等（Android 定义见 `terminal-key-definitions.ts`；平台按键行显示可见项）。
- 操作：显示/隐藏、拖拽排序、添加自定义键（标签、字节/组合、是否追加 Enter）、左滑移除、恢复默认；开关“智能按键”“方向键区”（按设备能力）。
- 存储：`orca:terminal-accessory-layout`（v2 JSON：`orderedBuiltInIds`、`visibleBuiltInIds`、`directionPadEnabled`、`smartRail`）与 `orca:custom-accessory-keys`（数组：`{id,label,bytes,enter,visible?}`）；v1 布局迁移到 v2（无自定义顺序→内置顺序）。
- 状态：正常/排序编辑态；本地即时，无加载/空/错误态；写入失败保留旧值并提示。
- 验收：修改后会话页快捷键行顺序/可见性与设置一致并持久；与 B1-18 正常/排序态一致；自定义键经 `terminal.send` 发出精确字节，不追加未声明 Enter。

#### HM-F15-5 故障排查（B1-19）

- 入口：设置 → 故障排查；显示“运行检查/再次检查”、连接日志入口、常见问题列表。
- 检查项（M3-01 定稿，见 PLAN-M3 §13）：
  1. 已配对主机：主机记录可读且至少 1 台；读取失败为 warn，不泄露内容。
  2. 系统网络：`connection.getDefaultNet` + `getNetCapabilities` 判定 INTERNET；**不请求 dns.google**（见 D-005）。
  3. 每台主机可达性：对该主机 endpoint 建 WebSocket，4 s 超时；成功 pass，失败 fail；Tailscale 地址提示检查 Tailscale。只探测，不完成加密握手。
- 状态：idle（未运行）/running（按钮 loading、可离开取消）/done（全通过或问题数摘要）/无主机 empty/读取失败 warn/单主机失败 error；离开页面取消进行中的检查。
- 常见问题详情：Wi-Fi/不同子网、端口防火墙（默认 6768/显式端口）、桌面未运行、超时、Tailscale、其他 VPN、通知不到达；内容来源 `troubleshoot-common-issues.tsx`，按当前端点端口生成防火墙项；不把 Android 文案直接当鸿蒙事实，需人工核对平台说明。
- 验收：运行中/通过/失败/无主机/详情与 B1-19 状态稿一致；检查不发起第三方请求；失败项可据详情排查。

#### HM-F15-6 关于（B1-20）

- 品牌区：Orca 图标、名称、标语；链接：`https://orca.dev`、`https://github.com/stablyai/orca`、`https://x.com/orca_build`；设置首页另有隐私政策 `https://orca.dev/privacy` 与支持 `https://github.com/stablyai/orca/issues`。
- 版本：`bundleManager.getBundleInfoForSelf(BundleFlag.GET_BUNDLE_INFO_DEFAULT)`（SDK @since 9）读取 `versionName`/`versionCode`，显示 `v<versionName> (<versionCode>)`；读取失败显示 `v?.?.?`，不崩溃。
- 外部链接：`UIAbilityContext.openLink`（SDK @since 12）；失败显示“无法打开链接，请重试”。不检查应用更新（M6）。
- 状态：正常与链接失败错误；静态页无加载/空态；与 B1-20 一致。

#### HM-F15-7 连接日志（B1-21）

- 入口：排障 → 连接日志；多主机时标题胶囊切换主机。显示连接状态、重连次数、最近诊断结论与脱敏事件流。
- 事件存储、字段、事件码、脱敏与保留见 PLAN-M3 §13 与数据库设计 §3；禁止包含终端内容、设备令牌、主机公钥全文、配对码、路径中的用户名。
- 操作：复制报告（成功“已复制”2 s）；D-005 已采纳 A：本地生成脱敏报告 + 复制/系统分享，不访问 `https://orca.dev/v1/feedback`；原“向 Orca 发送报告”改为“分享报告”，不再使用 submitting/sent 网络发送状态。
- 状态：loading（读取持久化日志）/empty（无事件或未配对）/normal/submitting（仅发送方案保留时）/error（发送或复制失败）；页脚“已脱敏：绝不包含终端内容或凭据”。
- 报告：应用版本/平台、协议版本、主机名（脱敏）、endpoint 主机、状态/重连次数/最近连接、诊断结论、最近事件；单条 ≤2 KiB，整体 ≤64 KiB；无 token/hash/终端内容。
- 验收：无主机、空、正常、加载、错误（按裁决）与 B1-21 状态稿一致；复制内容不含敏感值；移除主机后其日志不可再读。

#### HM-F15 验收与门禁

| 页面 | 主要状态 | 验收 |
| --- | --- | --- |
| B1-15 | normal/en | 行顺序/分组/值/外部↗；已实现行可进入，未实现行按裁决 |
| B1-16 | normal | 主题即时/持久；语言三选一；用量百分比持久 |
| B1-17 | normal/empty | 字体/字号/行距/字重/预览；按主机离开时设置；与 B1-13 同源 |
| B1-18 | normal/reorder | 显示/排序/自定义/删除/默认；会话页生效 |
| B1-19 | normal/loading/empty/error/issue | 检查项/摘要/取消/详情；无第三方请求 |
| B1-20 | normal/error | 版本来源、链接、失败提示；无更新检查 |
| B1-21 | normal/loading/empty/submitting/error | 主机切换、事件、复制/分享、脱敏、保留与清理 |

- 质量门禁：本地单测覆盖偏好读写/迁移、语言与主题应用、快捷键布局 v1→v2、日志脱敏与上限；页面逐状态截图（浅/深/320 vp/英文稿）与设计稿比对；M3-06 真实桌面韧性验收。

### HM-F16 协议不兼容拦截

- 优先级、本期范围：P0；连接并鉴权成功后判定。
- 使用者、入口与目标：已配对用户；打开不兼容主机时。
- 前置条件、权限与数据范围：`status.get` 可读；不修改凭据、不重连风暴。
- 正常操作、成功结果、关联影响：见 F16-1；显示原因与下一步，返回主机列表或重试。
- 取消、撤销、确认、重复操作与异常恢复：更新应用/桌面后重新进入或点“重新检查”；不兼容不是鉴权失败，不清除配对；状态读不到时 fail-open。
- 与 Android 版的差异：更新入口取决于鸿蒙发布渠道（M6）；M1 不写死应用商店链接，只提供说明、返回与重试。

| 判定 | 条件 | 页面动作 |
| --- | --- | --- |
| mobile-too-old | `3 < host.minCompatibleMobileVersion` | 提示更新手机应用；返回主机列表；更新后重试 |
| desktop-too-old | `host.protocolVersion < 2` 或字段缺失按 0 | 提示在电脑上更新 Orca；返回主机列表；重新检查 |
| ok | 两个条件均不满足 | 正常进入工作区 |
| status unreadable | `status.get` 失败/超时 | fail-open，不拦截；标记状态不可读 |

## 7. 业务对象与状态流转

| 对象 | 当前状态及含义 | 事件与触发者 | 前置条件 | 下一状态 | 允许 / 禁止操作 |
| --- | --- | --- | --- | --- | --- |
| 配对尝试 | idle → code-decoded → confirming → connecting → success / error | 用户输入/扫码/深链接；解析；确认；连接结果 | 有效代码；网络可达 | success 或 error（保持可重试） | 可取消；失败不写主机；成功后进入首页/引导 |
| 主机连接 | disconnected / connecting / handshaking / connected / reconnecting / auth-failed | 启动、手动连接、网络变化、服务器关闭、鉴权结果 | 有主机记录与凭据 | 任一状态按事件迁移；auth-failed 需重新配对 | 连接中可断开；auth-failed 不再自动重试 |
| 凭据可用性 | ready / temporarily-unavailable / missing | 读取 Asset；配对/移除 | 主机记录存在 | ready ↔ 暂时不可用；missing 需重新配对 | missing 不尝试连接 |
| 协议拦截 | ok / mobile-too-old / desktop-too-old / unreadable | 鉴权后 `status.get` | 已连接 | 更新/重试后重新判定 | 拦截期间不进入工作区、不清除凭据 |
| 工作区状态 | active / working / monitoring / permission / failed / interrupted / unconfirmed / done / inactive | `worktree.ps` 与事件流 | 主机已连接 | 随主机状态更新 | 只读列表；操作按 M1-06/M2 |
| Agent 状态 | working / blocked / waiting / done；`workingMode=monitoring`；`interrupted` | `worktree.ps`、`agentListChanged`、`worktreeRowsChanged` | 主机已连接 | 按状态优先级汇总到工作区/首页 | “需要我”=blocked/waiting；不把未知当作 done |

## 8. 页面状态与交互反馈

| 页面或功能 | 状态 | 用户看到什么 | 能做什么 | 操作后如何变化 |
| --- | --- | --- | --- | --- |
| 配对扫码（B1-04） | 相机权限未决/拒绝/已授权；扫描中；无效二维码；下载码；连接中；失败；成功 | 权限引导、取景框、错误文案、连接进度 | 授权、重试、粘贴代码、返回 | 成功后进配对确认/首页；失败保留输入方式 |
| 配对确认（B1-03/B1-05） | 就绪；代码缺失/无效；连接中；失败；成功 | 服务器名（若提供）、“只与你信任的电脑配对”、进度、错误与日志入口 | 配对、取消、返回 | 成功后保存主机并跳转；失败可重试 |
| 首页主机列表（B1-06/B1-07） | 加载中；无主机；有主机；单主机连接中/已连接/警告/不可达/配对失效；下拉刷新 | 主机名/描述、状态、工作区/agent 概况、需要我 | 打开主机、长按菜单、添加电脑、下拉刷新 | 连接状态与计数更新；离线保留上次计数 |
| 编辑主机（B1-09） | 加载；主机不存在；已加载；地址非法；保存中；保存失败；移除确认/失败 | 名称、地址、连接预览、保存/移除 | 编辑、保存、移除、返回 | 保存后刷新客户端；移除成功后返回列表 |
| 主机工作区（B1-10） | 连接中；加载；列表；空；离线（缓存弱化）；读取失败；筛选/搜索（M1-06） | 项目/仓库分组、工作区行、agent 状态、未读/固定/PR | 打开工作区、重连、下拉刷新 | 事件驱动更新；离线不显示为最新 |
| 智能体 Tab（B1-08，M1-06） | 无主机；连接中；空；需要我/工作中/已完成分组；搜索无结果；陈旧 | agent 行、主机标识、状态、时间 | 打开 agent、标记已读/清除（按稿） | 状态随主机事件更新 |
| 协议拦截（B1-22） | mobile-too-old；desktop-too-old；重新检查 | 原因、说明、下一步 | 返回主机、重试/更新指引 | 更新后重新判定；不清除配对 |

## 9. 异常、边界与并发

| 场景 | 用户反馈 | 输入或数据如何保留 | 能否继续 / 重试 | 如何核实结果 | 最终状态 |
| --- | --- | --- | --- | --- | --- |
| 配对码缺失/格式错误 | 缺少配对码 / 不是有效配对码 | 已输入内容保留在页面 | 可重新输入/粘贴/扫码 | 重新解析成功 | 停留配对入口 |
| 配对码过期/已使用/轮换 | 代码已过期或已使用，请在电脑上显示新代码 | 不写主机记录 | 可重试新代码 | 宿主返回 unauthorized | 配对失败，可重试 |
| 链接为其他 Orca 用途（`scope:'runtime'`） | 此链接用于其他 Orca 应用 | 不写主机 | 改用桌面 Settings → Mobile 的代码 | offer 校验失败 | 配对失败 |
| 扫码为下载码/非 Orca 码 | 这是下载码/不是有效 Orca 二维码 | 不写主机 | 重新扫码或粘贴 | 解析失败 | 停留扫码页 |
| 相机权限拒绝 | 权限引导/设置入口 | 可改用粘贴 | 授权后重试 | 系统权限状态 | 扫码不可用，配对仍可粘贴/深链 |
| 25 s 配对超时 | 电脑在 25 秒内未响应 | 不写主机 | 重试 | 计时器触发 | 配对失败 |
| 直连不可达 | 无法连接/网络提示 | 不写主机 | 检查网络/地址后重试 | 连接错误 | 配对失败 |
| 主机撤销设备 | 配对失效，需重新配对 | 保留主机记录与本地数据 | 重新配对 | auth-failed/unauthorized | auth-failed |
| 设备令牌读取失败 | 配对暂不可用，解锁后重试 | 保留主机记录 | 解锁后重试 | Asset 读取错误 | 暂不可用 |
| 设备令牌缺失 | 配对失效，点按重新配对 | 保留主机记录 | 重新配对 | credentialStatus=missing | missing |
| `status.get` 读取失败 | 不拦截，进入工作区 | 保留连接 | 下次重连重试 | 读取失败 | fail-open，标记不可读 |
| 协议不兼容 | 更新手机/桌面提示 | 保留配对 | 更新后重试/重新检查 | 版本判定 | 拦截页 |
| 主机已被移除仍打开编辑页 | 此电脑已被移除 | — | 返回列表 | 记录不存在 | 编辑页错误态 |
| 编辑地址非法 | 地址错误（主机/端口/协议） | 保留输入 | 修正后保存 | 规范化失败 | 不保存 |
| 移除失败 | 无法移除电脑，请重试 | 保留主机与凭据 | 重试 | 删除错误 | 主机仍存在 |
| 应用切后台/被系统回收 | 恢复后按启动流程重连最近 3 台 | 已保存主机与凭据 | 自动重连 | 启动读取 | 与启动状态一致 |
| 同一代码并发配对两次 | 后一次按新的尝试处理 | 不写半成品；旧尝试取消 | 重新尝试 | 连接/鉴权结果 | 仅一个成功主机记录 |

## 10. 通知、数据与非功能要求

- 通知：Android 版推送来源为 `agent-task-complete`、`terminal-bell`、`plugin`，状态 `needs-input`、`finished`（`src/shared/notifications/mobile-push-contract.ts`）。鸿蒙版能否接入取决于推送网关（M5，R-05 未决）。
- 配对数据：设备令牌属高敏感数据，M1 存 Asset；主机记录（含 pinned 公钥、endpoint、名称）存 Preferences；ticket exchange 成功后以本机生成的 48–128 位小写十六进制令牌替换配对码令牌；任何令牌不进入日志、错误消息或测试数据。
- 存储：沿用 [数据库设计.md](数据库设计.md)；M1 不持久化 Relay 凭据（M4）；移除主机时删除令牌、主机记录及本地缓存。
- 兼容：手机 `MOBILE_PROTOCOL_VERSION = 3`、`MIN_COMPATIBLE_DESKTOP_VERSION = 2`；`status.get` 不可读时 fail-open；协议不兼容不触发重连或清除配对。
- 性能/可访问性：列表在事件驱动下数秒内更新；离线保留缓存但明确标注；触控目标、动态字体与颜色对比按 DESIGN.md 与设计稿；不写无法验证的“流畅”。
- 平台差异：M1 不接 Relay、不接推送、不做应用更新渠道；鸿蒙更新入口在 M6 定。

## 11. 验收与上线限制

| 验收编号 | 给定条件 | 用户操作 | 预期可观察结果 | 验证方式 |
| --- | --- | --- | --- | --- |
| A-M1-01 | 用户桌面生成配对码，手机与桌面直连可达 | 在鸿蒙手机输入/粘贴代码并确认 | 主机出现并已连接；重启应用后自动连接 | 真实桌面 + 模拟器/真机 |
| A-M1-02 | 桌面显示配对二维码 | 扫码并确认 | 与 A-M1-01 相同；拒绝相机权限时有引导 | 相机可用设备 |
| A-M1-03 | 手机收到 `orca://pair` 链接 | 点击链接并确认 | 与 A-M1-01 相同 | 系统深链接 |
| A-M1-04 | 已配对主机 | 重启应用 | 最近 3 台自动连接；其他主机可手动连接 | 模拟器/真机 |
| A-M1-05 | 已配对主机 | 编辑名称/地址、移除、重连/断开 | 变更持久化；移除后主机与凭据消失；失败有提示 | 模拟器/真机 |
| A-M1-06 | 桌面工作区与 agent 状态变化 | 打开主机工作区/智能体 Tab | 数秒内看到变化；离线保留缓存并标注 | 真实桌面 + 模拟器 |
| A-M1-07 | Mock 返回 `protocolVersion=1` 或 `minCompatibleMobileVersion=4` | 连接主机 | 显示对应拦截页；不进入工作区；不清除配对 | Mock + 模拟器 |
| A-M1-08 | 配对码过期/已使用 | 输入旧代码 | 显示“代码过期或已使用”；可重试新代码 | 真实桌面 |

上线方式与分发渠道见 PRODUCT.md 未决问题；M1 不做发布。

## 12. 术语、未决问题与确认

术语见 [PRODUCT.md](../PRODUCT.md) 第 5 节。

| 问题 | 已知事实 / 选项 | 影响 | 是否阻断 | 确认人及结论 |
| --- | --- | --- | --- | --- |
| 首期范围 | HM-F01–F05、F15、F16；M1 只做 F01 直连、F02、F03、F16 | 决定里程碑与工作量 | 否 | 已定（D-002） |
| 推送是否首期必需 | 依赖网关支持鸿蒙平台，网关不在本仓库 | 决定 HM-F05 优先级 | 是（M5） | 待确认（R-05） |
| 首期语言 | Android 版 11 种 | 影响资源与验收 | 否 | 已确认：简体中文 + 英文 + 跟随系统（2026-12-05）；M3-01/M3-02 执行 |
| 协议拦截页更新渠道 | AppGallery / 侧载 / 其他 | 影响 B1-22 的更新按钮 | 否（M1 只做说明/返回/重试） | 待 M6 |
| 与 Android 版交互是否保持一致 | 用户要求基本一致，组件用鸿蒙组件 | 影响 UI 阶段 | 否 | 已定，见 DESIGN.md |
| M1-01 文档是否确认 | PRD 第 5–9 节、API.md、数据库设计 | 决定 M1-02 起能否实施 | 是 | 待用户确认 |

确认记录：M0 已完成（2026-12-04）；M1-01 待用户确认。

完成条件：M1 范围、核心流程、规则、状态和验收明确，没有阻断后续实施的未决问题。

## 13. 能力拆分与后续增量需求

- 多个可独立交付能力的依赖与构建顺序先在 [技术设计.md](技术设计.md) 第 9 节确认。
- 本期不做的能力记录为延后，不因写在第 4 节就自动获准实现。

| 变更标识 | 当前行为与依据版本 | 新行为与原因 | 必须保持不变的内容 | 验收与影响范围 | 状态 / 批准依据 |
| --- | --- | --- | --- | --- | --- |
| 尚无变更 | — | — | — | — | 未提议 |

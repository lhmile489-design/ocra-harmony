# 既有协议契约对照

> 状态：M0 范围（第 2 节全局约定、第 3 节 `status.get`/`worktree.ps`）已按 orca 源码核实并写入（2026-12-02，M0-02）；M1-01 增补直连配对、主机目录、工作区/agent 事件流与激活（2026-12-04）；M2-01 增补终端会话、会话标签与输入/ack 契约（2026-12-05）；M3-01 增补终端按主机离开策略（2026-12-05）；其余业务能力随里程碑首项细化。
> 适用迭代：首期迁移。整理日期：2026-12-01；M0-02 更新 2026-12-02；M1-01 更新 2026-12-04。
> 本项目不设计新后端接口。本文记录鸿蒙客户端需要对接的**既有协议**、其权威来源与实现状态；结构定义以 orca 主仓代码为准，不在此另维护一份副本。

## 1. 范围与权威来源

| 协议面 | 权威来源（orca 主仓，只读） | 说明 |
| --- | --- | --- |
| 手机可调用的 RPC 方法表 | `src/main/runtime/rpc/server/runtime-rpc-mobile-method-routing.ts` 及同目录 `runtime-rpc-mobile-*-methods.ts` | 约 617 个方法；路由分 `execution-host`、`paired-desktop`、`default-scope-host` 三类 |
| RPC 契约类型 | `src/shared/rpc-contract/` | 按领域分目录 |
| 协议版本与兼容 | `src/shared/remote-runtime/protocol/protocol-version.ts`；手机侧 `mobile/src/transport/connection/protocol-version.ts`、`protocol-compat.ts` | 不兼容时手机显示拦截页 |
| 端到端加密 | `src/shared/remote-runtime/e2ee/`；手机侧 `mobile/src/transport/encryption/` | 旧版 NaCl box 与 v2 |
| 配对 | 桌面 `src/main/runtime/rpc/server/runtime-rpc-mobile-pairing.ts`；手机侧 `mobile/src/pairing/` | 配对码、二维码、深链接 |
| Relay | 手机侧 `mobile/src/transport/relay/`；外部服务 `relay.onorca.dev` | 不在本仓库实现 |
| 移动 Web 页面包 | `src/shared/mobile-web-bundle/`（manifest、bundle RPC）；手机侧 `mobile/src/transport/web-bundle/`、`mobile/src/mobile-web-shell/` | 仅 B / C 路线需要 |
| 推送 | `src/shared/notifications/mobile-push-contract.ts`；网关契约 `cloud/packages/push-contract`（不在本仓库） | 平台枚举当前为 `ios`、`android` |

- 业务依据：[PRD.md](PRD.md)；技术依据：[技术设计.md](技术设计.md)。
- 不采用 OpenAPI：协议为 WebSocket 上的 RPC，结构权威源是 TS 代码。

## 2. 全局通信约定（M0 范围已按源码核实）

来源约定：本节所有结论均来自 orca 主仓（只读）；行号基于 2026-12-02 本地副本，主仓更新时须重新核对。

### 2.1 传输与地址

| 项 | 结论 | 来源 |
| --- | --- | --- |
| 协议 | WebSocket（RFC 6455）；直连默认端口 **6768** | `mobile/README.md`、`mobile/scripts/mock-server.ts:13` |
| 直连地址 | `ws://<host>:6768`（局域网 / Tailscale，Android 开启 cleartext）；是否 `wss` 由部署决定 | 技术设计第 2.2 节“明文直连” |
| Relay | `wss://` + 登录服务；M4 范围，M0 不实现 | 路线图 M4 |
| 应用层心跳 | 不使用 WebSocket ping/pong 帧做业务判定；连接活性由上层超时与重连调度处理 | `mobile/src/transport/rpc/rpc-client-socket-session.ts`（超时常量） |

### 2.2 帧与编码

| 阶段 | 帧类型 | 编码 | 来源 |
| --- | --- | --- | --- |
| 握手（legacy 与 v2） | 文本帧 | 明文 JSON 字符串 | `mobile/src/transport/rpc/direct-socket-framing.ts:174-178`（legacy hello）、`mobile-e2ee-v2-physical-channel.ts:76-78`（v2 hello） |
| legacy 加密通道 | 文本帧 | `base64( nonce(24 字节) ‖ NaCl box.after(明文, nonce, sharedKey) )`；`sharedKey = nacl.box.before(serverPublicKey, clientSecretKey)`；nonce 每帧随机 | `mobile/src/transport/encryption/e2ee.ts:44-67`、`:69-83`、`:26-28` |
| legacy 加密通道 | 二进制帧 | `nonce(24) ‖ box.after(明文字节)`（未 base64） | `e2ee.ts:55-67`（`encryptBytes`） |
| v2 加密通道 | 文本帧 | `base64( nonce(24) ‖ secretbox(header(42) ‖ 明文) )`（v2 会话的 `sealText`） | `src/shared/remote-runtime/e2ee/mobile-e2ee-v2-framing.ts:22-37`、`paired-e2ee-v2-client-session.ts:114-116` |
| v2 加密通道 | 二进制帧 | `nonce(24) ‖ secretbox(header(42) ‖ 明文字节)`（原始字节，不经 base64） | `mobile-e2ee-v2-framing.ts:22-37` |
| 压缩（M0 不启用） | 文本帧 / 二进制帧 | **不向桌面声明** `transport.compressed-frames.v1`，桌面不发送压缩帧（技术设计第 2.2 节已确认） | `src/main/runtime/rpc/mobile/e2ee/mobile-e2ee-v2-compressed-frame.ts:26`（未声明即不压缩） |
| 文本/二进制区分 | 运行时判断 | `string` 为文本帧，`ArrayBuffer` 为二进制帧 | `direct-socket-framing.ts:148-171` |

**v2 帧头（42 字节）**：`sessionId(32) ‖ direction(1，0=手机→桌面，1=桌面→手机) ‖ payloadKind(1，0=text，1=binary) ‖ counter(uint64 大端)`。
**v2 nonce（24 字节）**：`sessionId[0..12) ‖ 0x02 ‖ direction ‖ payloadKind ‖ 0x00 ‖ counter(uint64 大端)`；每方向独立密钥与计数器，计数器从 0 起严格递增，接收端按 expectedCounter 校验 nonce 与帧头，乱序/跳号即拒绝；上限 2^64−1。来源：`mobile-e2ee-v2-framing.ts:16-20`、`:76-105`。

### 2.3 身份与端到端加密握手

**身份**：设备令牌（配对时桌面签发）+ 主机公钥（配对时固定/pin）。主机公钥用于派生共享密钥并校验 v2 transcript；不匹配即拒绝。

**legacy 握手（兼容旧桌面）**：

1. 手机 → 明文文本帧：`{"type":"e2ee_hello","publicKeyB64":"<客户端 X25519 公钥 base64>"}`（**不带 `v` 字段**；带 `v:2` 会被不支持 v2 的桌面以 4001 关闭）。
2. 桌面 → 明文文本帧：`{"type":"e2ee_ready"}`。
3. 手机派生 `sharedKey = nacl.box.before(serverPublicKey, clientSecretKey)`。
4. 手机 → 加密文本帧：`{"type":"e2ee_auth","deviceToken":"…","clientCapabilities"?:["…"]}`。
5. 桌面 → 加密文本帧：`{"type":"e2ee_authenticated"}`（失败为 `{"type":"e2ee_error","error":{"code":"unauthorized"}}` 等）。

来源：`src/shared/remote-runtime/e2ee/paired-e2ee-client-handshake.ts:90-151`（legacy 分支）、`mobile/scripts/mock-server.ts:28-104`（旧版行为对照）。

**v2 握手（默认路径）**：

1. 手机 → 明文文本帧 hello：`{type:'e2ee_hello', v:2, clientPublicKeyB64, clientNonceB64(32B), capabilities:{framing:[2], payloadKinds:['text','binary']}, context:{protocol:'orca-mobile-e2ee', initiator:'mobile', responder:'desktop', transport:'direct'|'relay', relayHostId?}}`。`capabilities` 为精确键集，多键即被桌面拒绝。
2. 桌面 → 明文文本帧 ready：`{type:'e2ee_ready', v:2, desktopPublicKeyB64, clientNonceB64(回显), desktopNonceB64(32B), selection:{framing:2, payloadKinds:['text','binary']}, context(与 hello 相等)}`；`desktopPublicKey` 必须等于 pinned 公钥。
3. 双方各自计算 transcript（TLV：字段名/值均带 uint32 大端长度，含 domain `orca-mobile-e2ee/v2/transcript` 与 hello/ready 全部字段），`transcriptHash = SHA-256(transcript)`；`HKDF-SHA256(sharedSecret, salt=SHA-256('orca-mobile-e2ee/v2/salt\0'‖clientNonce‖desktopNonce), info='orca-mobile-e2ee/v2/session\0'‖transcriptHash, 96B)` 派生 `mobileToDesktopKey(32) ‖ desktopToMobileKey(32) ‖ sessionId(32)`。
4. 手机 → 加密文本帧 auth：`{type:'e2ee_auth', v:2, transcriptHashB64, deviceToken}`（direct 传输可选 `clientCapabilities`；relay 上 token auth 必须为该精确三键）。
5. 桌面 → 加密文本帧：`{type:'e2ee_authenticated', v:2, transcriptHashB64}` —— **恰好三个键**且 transcriptHash 必须等于本会话值；否则视为失败。

**认证凭据的另一种形式（M0 不涉及）**：共享握手代码里 v2 `e2ee_auth` 除设备令牌（`credential.kind === 'token'`，手机使用）外，还有设备签名形式 `{type:'e2ee_auth', v:2, transcriptHashB64, deviceId, deviceProofB64, clientCapabilities?}`，由非手机客户端使用；鸿蒙版只实现令牌形式。来源：`paired-e2ee-client-handshake.ts:190-218`。

来源：`mobile-e2ee-v2-contract.ts:15-33`（消息类型）、`:110-146`（transcript 编码）、`paired-e2ee-v2-key-schedule.ts:6-29`（HKDF 与标签）、`paired-e2ee-client-handshake.ts:165-246`（状态机与回复校验）、`paired-e2ee-v2-client-session.ts:39-108`。

### 2.4 请求 / 响应信封与错误

| 项 | 结论 | 来源 |
| --- | --- | --- |
| 请求 | `{ id: string, deviceToken: string, method: string, params?: object }` —— **deviceToken 在每个请求信封中**（传输字段；与已认证 socket 绑定的 token 不一致即 `unauthorized`；缺失时用绑定 token）；`id` 由客户端生成（Android 实现 `rpc-<自增>-<毫秒时间戳>`，存活探针 `mobile-liveness-<seq>`），服务端原样回显；M1 起的路由字段（`executionHost` 等）不在 M0 使用 | `mobile/src/transport/rpc/rpc-wire-types.ts:1-6`；`runtime-rpc-websocket-dispatch.ts:147-158`；`direct-rpc-client.ts:327` |
| 响应（成功） | `{ id, ok: true, result, streaming?: true, _meta: { runtimeId: string } }`（`streaming` 用于订阅/流式，M2 才用）；对端可能新增字段，客户端解析须**忽略未知字段** | `runtime-rpc-envelope.ts:9-35`、`:64-86`；`mobile/src/transport/rpc/rpc-wire-types.ts:8-24` |
| 响应（失败） | `{ id, ok: false, error: { code: string, message: string, data?: unknown }, _meta?: { runtimeId: string \| null } }`；`id` 对不上任何在途请求时**静默忽略** | `runtime-rpc-envelope.ts:37-52`、`:73-84`；`rpc-client-request-tracker.ts:123-131` |
| Keepalive 帧 | `{ _keepalive: true }` 是信封之外的独立帧形状（无 `id`/`ok`），客户端必须识别并忽略，不可当错误 | `runtime-rpc-envelope.ts:54-60`、`:113-122` |
| 大响应（staged reply） | 超过单帧上限时：未声明 `rpc.staged-reply.v1` 的主机回 `error.code='reply_too_large'`；声明后回 `error.code='reply_staged'`，`error.data = { replyId, length }`，客户端用 `rpc.readStagedReply { replyId, offset }` 分段取回（单份上限 64 MiB，分段 1 Mi 字符）。手机版已声明该能力；**M0-06 不声明（M1-06 实现）**，M0 判到 `reply_too_large` 按普通错误上报 | `runtime-rpc-staged-reply.ts:8-38` |
| 错误码 | `error.code` 是**开放字符串**（非闭合枚举）。分发/准入层固定码：`bad_request`、`unauthorized`、`forbidden`（不在手机 allowlist 或权限不足）、`method_not_found`、`method_not_supported`、`invalid_argument`、`runtime_error`、`runtime_busy`、`remote_runtime_unavailable`、`reply_too_large` / `reply_staged`、`not_found`；另有一组 handler 透传码（`timeout`、`runtime_unavailable`、`request_aborted`、`terminal_not_found` 等）。M0 只依赖 `unauthorized` 与 `bad_request`，其余按业务错误上报 | `src/main/runtime/rpc/dispatcher.ts`（`buildError`/`mapRuntimeError`）；`runtime-rpc-request-admission.ts:154-165` |
| 错误分流 | `error.code === 'unauthorized'` → 鉴权失败路径（重试预算 3 次，超限进入 auth-failed，不自动重连）；其余错误码按业务错误上报，不断连 | `mobile/src/transport/rpc/direct-rpc-client.ts:269-273`、`rpc-client-authentication-retry.ts:3-5` |
| e2ee_error | 握手期鉴权拒绝的加密回复（真实宿主）：`{type:'e2ee_error', error:{code: <bad_auth\|unauthorized\|device_revoked\|registry_unavailable\|bad_proof>, deviceId?}}` —— **无 message 字段**；legacy 与 v2 形状相同，发送后以 4001 关闭；非鉴权类握手失败（坏 hello/公钥）不发送 e2ee_error，直接 4001 关闭 | `src/main/runtime/rpc/mobile/e2ee/`（`sendEncryptedControl` + 失败码联合）；`paired-e2ee-client-handshake.ts:139-145`、`:268-276` |
| 请求超时 | 单请求默认 **30 s**（`REQUEST_TIMEOUT_MS = 30_000`，可被调用方 `timeoutMs` 覆盖；最小 ack 窗口 1 s）。超时**不向宿主发送取消帧**，本地按“投递未知”拒绝（宿主可能已执行，不能安全重放） | `mobile/src/transport/rpc/rpc-client-request-tracker.ts:13`（`REQUEST_TIMEOUT_MS`）；`mobile/src/transport/rpc/rpc-delivery-ambiguity.ts`（`markRpcDeliveryUnknown`） |
| 连接/握手超时 | 连接 12 s、E2EE 握手期限 10 s、能力协商 5 s（超时=强制关闭+普通重连，不触发 legacy 回退） | `rpc-client-socket-session.ts:22`、`paired-e2ee-handshake-deadline.ts:6`、`mobile-runtime-capability-negotiation.ts:18-44` |
| 重连退避 | `[500,1000,2000,4000,8000,15000,30000,60000] ms`，上限 12 次后 90 s 涓流；tailnet 未连过且达上限 → dormant 5 分钟；网络变化首个提示 2 s 快速重拨；鉴权成功归零 | `rpc-client-reconnect-schedule.ts:5-11`、`:44-61` |
| 客户端能力声明 | 认证成功后、发布 connected 前发送 `runtime.clientCapabilities.update`，`params: { clientCapabilities: string[] }`（宿主 strict schema：每项 1–128 字符、最多 64 项；5 s 超时，失败仅告警继续）；桌面以此决定是否压缩/分阶段回复等；宿主也接受 `e2ee_auth` 内的可选 `clientCapabilities` 作为初始值（手机直连只带 deviceToken，实际靠 update RPC） | `mobile-runtime-capability-negotiation.ts:18-44`；`src/main/runtime/rpc/methods/client-events/runtime-client-capabilities.ts` |

> 2.4 备注：**Mock 与真实实现的差异**——mock 不实现 keepalive 与 staged reply；mock 的 `e2ee_error` 带 `message` 的写法只存在于 mock（真实宿主无 `message`）；`streaming: true` 在真实宿主同样存在（订阅流）。客户端解析必须容忍未知字段与 `_keepalive` 帧。订阅与流式事件在 M2-01 细化。

### 2.5 协议版本协商

| 项 | 结论 | 来源 |
| --- | --- | --- |
| 常量 | 手机 `MOBILE_PROTOCOL_VERSION = 3`、`MIN_COMPATIBLE_DESKTOP_VERSION = 2`；桌面 `RUNTIME_PROTOCOL_VERSION = 3`、`MIN_COMPATIBLE_RUNTIME_CLIENT_VERSION = 2`（兼容别名 `DESKTOP_PROTOCOL_VERSION` / `MIN_COMPATIBLE_MOBILE_VERSION`） | `mobile/src/transport/connection/protocol-version.ts:4-5`；`src/shared/remote-runtime/protocol/protocol-version.ts:54-56`、`:113-114` |
| 交换时机 | 连接并**鉴权成功后**读取主机状态（见第 3 节 `status.get`），不参与 E2EE 握手 | `mobile/src/transport/connection/host-status-gates.ts:68-71` |
| 判定 | `MOBILE_PROTOCOL_VERSION < host.minCompatibleMobileVersion` → 手机过旧；`host.protocolVersion < MIN_COMPATIBLE_DESKTOP_VERSION` → 桌面过旧；均显示拦截页（B1-22），不断连 | `mobile/src/transport/connection/protocol-compat.ts:21-35` |
| 字段来源 | `status.protocolVersion` / `status.minCompatibleMobileVersion` 是 `RuntimeStatus` 的 COMPAT 别名（与 `runtimeProtocolVersion` / `minCompatibleRuntimeClientVersion` 同值，供旧手机读取）；手机用 `z.looseObject` 宽松解析，缺字段按 0 处理（旧桌面 → desktop-too-old 拦截；状态读不到时 fail-open） | `src/shared/remote-runtime/session-graph/runtime-session-contracts.ts:78-79`、`:100-102`；`mobile/src/transport/hosts/host-status-reply-schema.ts:15-33`；`host-status-gates.ts:51-58` |
| Relay | `wss` 与 v2 context 的 `transport:'relay'` + `relayHostId` 在 M4 处理 | `mobile-e2ee-v2-contract.ts:7-13` |

### 2.6 订阅与流式（M2 才用到，先记录规则）

- 打开流：请求成功后，同一 `id` 会收到多帧 `ok:true, streaming:true` 的 success 回复；客户端按 `id` 将后续帧路由到该流。
- 结束：没有独立的 done 帧，结果对象以 `{ type: 'end' }` 约定结束（terminal 的 end 另带 `streamId`）；流内失败为同 id 的非 ok 回复或 `{ type:'error', … }` 结果。
- 流内约定：`{ type:'ready', subscriptionId }`、`{ type:'subscribed', streamId }` 用于后续取消与二进制路由；取消用对应 `*.unsubscribe` 方法（`terminal.unsubscribe` 等）。
- 分片合并不在传输层：每帧原样交给业务 listener，由业务 fold。
- M0 不使用；M2-01 按此细化。

### 2.7 配对与主机目录（M1 直连）

> M1 只做直连；Relay 配对（`relay` offer、`pairing.getEndpoints`、relay 凭据）留 M4。以下结论来自 orca 主仓只读源码，行号基于 2026-12-04 本地副本。

#### 2.7.1 配对 offer（不是 RPC）

- 载体：桌面生成的一段配对代码，内容为 base64url 编码的 JSON；也接受 `orca://pair?code=<code>`、`orca://pair#<code>` 和纯代码粘贴。代码最大 128 KiB，输入上限 129 KiB（`mobile-pairing-protocol-limits.ts`）。
- 校验：`PairingOfferSchema`（`mobile-relay-pairing-offer.ts:34-83`）

| 字段 | 类型 / 约束 | M1 含义 |
| --- | --- | --- |
| `v` | 字面量 2 | offer 版本；仅接受 2 |
| `endpoint` | 1–16384 字符 | 直连 WebSocket 地址（`ws://` 或 `wss://`） |
| `deviceToken` | 1–65536 字符 | 配对码内的初始设备令牌；成功后可能被 ticket exchange 替换 |
| `publicKeyB64` | 1–4096 字符 | pinned 主机 Curve25519 公钥；relay offer 额外要求规范 32 字节 base64 |
| `pairedDeviceId` | 可选，1–128 字符 | 桌面侧设备标识（可选） |
| `scope` | 可选，`mobile` / `runtime` | `runtime` 明确拒绝：该链接用于其他 Orca 客户端（`RuntimeAccessLinkError`） |
| `relay` | 可选对象 | M1 不解码为可用路径；仅 M4 使用 |
| `hostDescriptor` | 可选，`{installationId?}` | 读不到则忽略，不阻断配对 |

- 代码有效期/单次使用由桌面执行：过期、已使用或已轮换时，宿主以 `unauthorized` 拒绝；客户端不自行判定过期（直连 offer 无过期字段）。
- 解析入口：`mobile/src/pairing/pairing.ts` 的 `parsePairingCode` / `decodePairingUrl` / `extractPairingCodeFromUrl`；`pair-scan` 与 `pair` 都用同一解析。

#### 2.7.2 直连配对步骤

1. 解析 offer；`scope === 'runtime'` 直接拒绝。
2. 用 `endpoint`、`deviceToken`、`publicKeyB64` 建立直连客户端（`DirectRpcClient`）：
   - 默认 v2；只有本次拨号在 ready 前收到 close 4001，且该主机在 v2 latch 中**明确未锁定**（`isLatched === false`）时，下一拨才用 legacy；latch 为 `null`（未注水/读失败）按已锁定处理，不回退（M0-06 契约）。
   - 已锁定主机拒绝 legacy；v2 鉴权成功才写 latch。
3. 连接并鉴权后调用 `status.get` 作为配对探测：成功（包括 result 不可解析）即证明候选路径可用；`error.code === 'unauthorized'` 表示配对码被拒（过期/已使用/轮换）；其他失败按网络/协议错误处理（`pairing-candidate-race.ts`）。
4. 若 `status.capabilities` 包含 `pairing.ticket-exchange.v1`，调用 `pairing.exchangeTicket` 换取本机生成的令牌（见 2.7.3）；否则保留 offer 内的 `deviceToken`。
5. 保存主机：
   - 同一 pinned 公钥重新配对时复用原 host id 与名称；否则生成 `host-<毫秒时间戳>` 与 `Host <n>` 名称（`host-store.ts` 的 `resolvePairingHostIdentity`、`host-names.ts`）。
   - 写入 endpoint、publicKeyB64、lastConnected；设备令牌写入 Asset（数据库设计 §3）。
   - 记录 `status.hostDescriptor.installationId`、machineName/platform/hostMachine 为 last-known（`host-descriptor-recorder.ts`）。
6. 配对成功后进入首页/引导；已建立的连接可继续使用。

- 失败一律不写半成品主机；重新配对失败保留旧记录。25 s 配对预算由 UI 控制（`pair-confirm.tsx` / `pair-scan.tsx`），超时只影响本次尝试，不改动已存主机。

#### 2.7.3 `pairing.exchangeTicket`

- 目的：把配对码里的初始令牌换成只由本机持有的令牌，使配对码在首次登录后失效（桌面在首次用新令牌登录前仍接受旧码，因此失败可安全回退）。
- 参数：`{ deviceToken: string }`，严格键集；令牌为 48–128 位小写十六进制（`ticket-exchange-contract.ts`）。
- 结果：`{ deviceId: string }`。
- 权限：`device-self`；旧宿主没有该方法（`method_not_found`/`forbidden`）时客户端保留原令牌，不改变配对结果。
- 能力：`status.capabilities` 含 `pairing.ticket-exchange.v1` 才调用（`ticket-exchange-capability.ts`）。

#### 2.7.4 `pairing.getDirectEndpoints`（主机地址跟随）

- 参数：`{}`（严格空对象）；结果：`{ v: 1, endpoints: string[] }`，最多 64 个、每个 1–16384 字符，按桌面 QR 偏好排序；桌面未暴露网络时为空数组（`pairing-direct-endpoints-contract.ts`）。
- 用途：已配对主机在桌面地址变化后，手机读取桌面当前直连地址；只有 `directEndpointOrigin === 'host'` 的行才允许被替换；`manual` 地址永不被自动改写。替换候选必须先通过一次**已鉴权的直连拨号**，才写入主机记录（`host-direct-endpoint-follower.ts`）。
- 权限与兼容：方法声明权限 `pairing-admin`；直连手机在 allowlist 中允许，**经 paired desktop 转发的 delegated 手机被拒绝**；旧宿主返回 `forbidden`/`method_not_found` 时视为不支持，保留配对时地址（`rpc-caller-scope.ts`、`pairing-relay-rpc-unavailable.ts`）。
- 频率：每次连接/前台刷新最多拨测 3 个候选；失败候选 60 s 内不重复拨测；不支持的宿主在本次连接内不再询问。

#### 2.7.5 主机编辑与移除（本地语义）

- 地址规范化（`host-endpoint.ts` / `host-endpoint-edit.ts`）：接受 `host[:port]` 或 `ws://`/`wss://`；默认端口 6768；显式端口保留；禁止路径、查询、用户信息；主机名/IP 校验失败即拒绝；编辑保存时保留存储地址的路由后缀。保存成功后刷新该主机客户端。
- 名称：`personalName` 为手机覆盖名；空保存表示清除覆盖、回到桌面报告名；没有桌面名时保留生成名，不重新编号（`host-name-identity.ts`）。
- 移除：先确认；本地顺序为注销推送（M5 才有）→ 删除主机记录 → 删除令牌 → 清理 descriptor/安装记录/查询缓存/连接日志/宿主存储；删除失败保留主机并提示（`host-removal-lifecycle.ts`、`host-store.ts`）。v2 latch 不清理（M0-05 语义）。

### 2.8 工作区与 agent 状态（M1）

#### 2.8.1 `worktree.ps`

- 参数（`WorktreePsParams`）：`limit?`、`afterSnapshotId?: string|null`、`acceptRowDelta?: true`、`supportsWorktreeVisibilitySourceDefaults?: true`、`includeAgentWait?: true`。M1 用一次性全量读取（不传 `afterSnapshotId`/`acceptRowDelta`）；快照轮询（M1-06 如需）见 `worktree-catalog-snapshot-client.ts`。
- 结果（`RuntimeWorktreePsResult`）：`{ worktrees, totalCount, truncated, hostScope?, installationId? }`。
- 行字段（M1 使用，`RuntimeWorktreePsSummary`）：
  - 身份：`worktreeId`、`repoId`、`repo`、`branch`、`path`、`displayName`、`hostId?`、`identity?`、`isArchived`、`isMainWorktree`、`isActive`、`isPinned`、`unread`、`lastActivityAt?`、`workspaceStatus`、`sortOrder`、`manualOrder?`；
  - 终端/PR：`liveTerminalCount`、`hasAttachedPty`、`unverifiableTerminalCount?`、`preview`、`lastOutputAt`、`linkedPR?`、`linkedIssue?`、`linkedLinearIssue?`、`linkedGitLabMR?`；
  - 状态与 agent：`status`（`active|working|permission|done|inactive`）、`workingMode?: 'monitoring'`、`sidebarStatus?`（含 `monitoring|failed|interrupted|unconfirmed` 等更细状态）、`hasHostSidebarActivity`、`agents: RuntimeWorktreeAgentRow[]`。
- agent 行（`RuntimeWorktreeAgentRow`）：`paneKey`、`parentPaneKey`、`state`（`working|blocked|waiting|done`）、`workingMode?`、`agentType`、`prompt`、`taskTitle`、`displayName`、`lastAssistantMessage`、`toolName`、`toolInput`、`interrupted`、`mainAgent?`、`stateStartedAt`、`updatedAt`、`children?`、`subagents?`、`activity?` 等；`agentWait` 仅在 `includeAgentWait: true` 时返回。
- 状态汇总优先级（`worktree-status-rollup.ts`）：`permission/blocked/waiting` 最高；其后 `failed`、`working`、`monitoring`、`unconfirmed`、`interrupted`、`done`，最后才用标题启发式。`interrupted` 是用户停止，不折叠为完成；`unconfirmed` 不是完成。

#### 2.8.2 主机事件流 `runtime.clientEvents.subscribe` / `unsubscribe`

- 订阅参数：`{ browserHostRequests?: boolean }`（手机不传）；流第一帧 `{type:'ready', subscriptionId, snapshot?}`，随后是事件帧，结束时 `{type:'end'}`；取消用 `runtime.clientEvents.unsubscribe { subscriptionId }`（`client-events-params.ts`）。
- M1 相关事件（未知类型必须忽略）：
  - `worktreesChanged { repoId, sortOrderOnly?, sortOrders? }`：仓库工作区增删/排序变化；
  - `reposChanged`：仓库集合变化；
  - `worktreeRowsChanged`：agent 行变化（无 id，合并通知；仅在 sidebar feed 关闭的宿主发送）；
  - `agentListChanged`：桌面 Agents 列表判定变化，`worktree.ps` 携带新状态；
  - `pullRequestChanged { worktreeId, repoId, branch }`、`workspaceMetadataSet`、`gitStatusChanged` 等：按需重读。
- 客户端策略：收到事件标记查询失效并重读 `worktree.ps`；无事件宿主以 3 s 轮询兜底；有 `worktreeRowsChanged` 的宿主 10 s 兜底（`host-list-queries.ts`）。事件只做失效通知，不直接当作状态数据。

#### 2.8.3 `worktree.activate`（M1-06 使用）

- 参数：`{ worktree: string, notifyClients?: boolean, navigation?: 'host'|... }`（`WorktreeActivate`，`worktree-query-params.ts:161-166`）。
- 结果：`{ repoId, worktreeId, activated, sleepingAgentWake: 'requested'|'unsupported-headless'|'not-applicable', hostWindow? }`（`workspace-activation.ts:55-70`）。
- 语义：手机侧激活会唤醒宿主 renderer 上休眠的 agent；`unsupported-headless` 表示无 renderer 持有唤醒记录，客户端不得宣称 agent 已恢复。M1-06 进入工作区时使用；不得把 `notifyClients` 当作导航确认。

## 2.9 终端会话（M2）

> 依据：`src/main/runtime/rpc/server/runtime-rpc-mobile-method-routing.ts`、`src/shared/rpc-contract/session-tabs/*`、`src/shared/rpc-contract/terminal/*`、`mobile/src/terminal/session/*`、`mobile/src/terminal/input-delivery/*`。M2 只覆盖终端标签与终端流；Chat（HM-F06）、Quick Commands（HM-F12）不在本节。

### 2.9.1 会话标签

| 方法 | 参数（M2 使用） | 结果/流 | 语义与来源 |
| --- | --- | --- | --- |
| `session.tabs.list` | `{ worktree: 'id:<worktreeId>' }` | `{ worktree, publicationEpoch, snapshotVersion, activeGroupId, activeTabId, activeTabType, tabGroups[], tabs[] }`（宽松解析） | 标签快照；M2 只取 `tabs[].type === 'terminal'`，保留 `id/title/parentTabId/leafId/status/terminal/isActive`。`session-tabs.ts`、`mobile-session-tab-read-operations.ts` |
| `session.tabs.subscribe` | `{ worktree: 'id:<id>' }` | 流：`{type:'snapshot',...snapshot}`、`{type:'updated',...snapshot}`、`{type:'end'}` | 标签变化推送；M2 可用 subscribe，失败时回退 3s `session.tabs.list`。`session-tabs.ts:96+`；Mock 支持 snapshot→updated。 |
| `session.tabs.createTerminal` | `{ worktree, clientMutationId, activate?, select?, navigation?, afterTabId?, targetGroupId?, command?, cwd?, env?, envToDelete?, shell?, agent?, agentPrompt?, viewMode?, ... }` | `{ tab: { type:'terminal', id, terminal?, title?, terminalTheme? } }`（宽松；可选 `warning:'desktop-tab-not-shown'`） | M2 新建终端主路径；`clientMutationId` 用于重连幂等，成功后订阅 `tab.terminal`。`session-tab-create-terminal-method.ts`、`mobile-session-terminal-create-request.ts` |
| `session.tabs.activate` | `{ worktree, tabId, leafId?, notifyClients?, navigation?, intent? }` | 未读/激活结果 | 切换终端标签；M2 不把 `notifyClients` 当成已送达。`session-tabs-schemas-params.ts` |
| `session.tabs.close` | `{ worktree, tabId, leafId?, terminal?, reason:'user', force? }` | `{ close: ... }`（结果未读） | 关闭单个标签；`terminal` 为客户端看到的句柄，宿主可拒绝已复用 pane。批量关闭由客户端按标签选择逐项调用，`reason:'user'`。`session-tab-close-methods.ts` |

- 关闭其他/左侧/右侧：宿主没有对应批量方法；M2 由客户端选中 `type==='terminal'` 的标签，逐个 `session.tabs.close`，确认后执行；不使用 `terminal.closeAll`（按 `worktree` 关闭全部终端）。
- `terminal.create` 创建原始终端、不保证会话标签条；M2 空态“新建终端”统一走 `session.tabs.createTerminal`，M2 不调用 `terminal.create`。
- `session.tabs.close` 对工作中/等待中的 agent 可能停止 agent；M2 关闭前显示停止确认；已完成批量关闭显示数量确认。

### 2.9.2 终端输出流与 ack

| 方法 | 参数/能力 | 流/结果 | 语义 |
| --- | --- | --- | --- |
| `terminal.subscribe` | `{ terminal, client:{id,type:'mobile'}, viewport:{cols,rows}, capabilities?:{outputAck?:1}, resume?, snapshotByteBudget? }` | `subscribed {streamId, streamToken?, outputAck?, displayMode?}` → `scrollback {serialized, cols, rows, ...}` → `data {chunk, streamId?, seq?}` → `end`/`error` | 首帧建立回放；`scrollback` 用于 xterm 初始化；`data` 为 UTF-16 文本块；订阅按 `request.id` 流式返回（`streaming:true`）。`terminal-stream-params.ts`、`use-mobile-session-terminal-subscription.ts` |
| `terminal.unsubscribe` | `{ subscriptionId, client?:{id}, requestId? }` | `{ unsubscribed:true }` | 取消终端流；M2 切换标签/离页必须退订。 |
| `terminal.ackOutput` | `{ streamToken, units }` | 未读/确认结果 | 仅当 `subscribed.outputAck === true` 且 `streamToken` 存在时发送；按 xterm 实际解析的 UTF-16 单元、约 128 KiB 或 250 ms 批量 ack；无 token 不发送。`terminal-output-ack.ts` |
| `terminal.list` | `{ worktree?, limit?, handles?, includePreview?, ... }` | `{ terminals:[{handle, ...}], totalCount? }`（宽松，M2 只取 handle 与必要展示字段） | 终端清单；M2 用于标签与句柄校验。Mock 支持。 |
| `terminal.updateViewport` / `terminal.resizeForClient` | `{ terminal, client:{id,type:'mobile'}, viewport:{cols,rows} }` / `{terminal,mode:'mobile-fit' 或 'restore',cols,rows,clientId}` | 未读/结果 | 手机尺寸变化时更新视口；M2-02/03 需在真实桌面验证。 |

- `terminal.subscribe` 的 `streamId`/`streamToken`/`outputAck` 来自真实宿主；Mock 只发 `scrollback` + `data`，无 `subscribed`/token/seq，不能替代 ack 验收。
- 断线：客户端退订并以 `resume {streamToken, units}` 恢复（若宿主支持）；M2 先实现“保留回放 + 重新订阅快照”，恢复游标是否启用由 M2-02 实测决定。不得把未确认输出重复写入 xterm。

### 2.9.3 输入与终端操作

| 方法 | 参数 | 结果 | M2 用途 |
| --- | --- | --- | --- |
| `terminal.send` | `{ terminal, text, enter, client:{id,type:'mobile'} }` | `{ send:{handle, accepted, bytesWritten, ...} }` | 普通 composer 与快捷键；`failWhenDisconnected`，断线不排队重放；发送失败保留草稿。`terminal-send-request.ts`、`terminal-send-method.ts` |
| `terminal.openInputSession` | `{ terminal, client:{id,type:'mobile'} }` | `{ inputSessionId }` | Live 模式严格输入租约；`terminal.send` 附带 `inputSequence` 时按序号/指纹校验；M2-04 实现，M2-01 固定字段。`terminal-send-input-sequence.ts` |
| `terminal.rename` | `{ terminal, title }` | `{ rename: ... }` | B1-12 重命名。 |
| `terminal.clearBuffer` | `{ terminal }` | `{ clear: ... }` | 清空终端回放。 |
| `terminal.setDisplayMode` | `{ terminal, mode:'auto' 或 'desktop', client:{id,type:'mobile'}, viewport? }` | 未读/结果 | B1-12 桌面/手机模式切换；`auto` 由手机驱动尺寸，`desktop` 由桌面尺寸缩放适配。 |
| `terminal.getAutoRestoreFit` | 无参数（按连接主机） | `{ ms:number 或 null }` | M3-04/B1-17 “离开应用时”读取：`null`=手机尺寸（不自动恢复桌面尺寸），否则为毫秒；`terminal-auto-restore-fit-state.ts` |
| `terminal.setAutoRestoreFit` | `{ ms:number 或 null }` | `{ ms:number 或 null }` | 保存按主机的离开策略；值在宿主，不写手机偏好；离线主机不可设置。`terminal-auto-restore-fit-state.ts` |
| `terminal.close` / `terminal.closeTab` | `{ terminal }` | `{ close: ... }` | 句柄级兜底；M2 主路径用 `session.tabs.close`，仅在无 session tab 时用 `terminal.close`。 |

- 输入失败/投递未知：不自动重试；UI 保留原文并提示重试，避免重复发送。
- 快捷键行（Esc/Tab/Shift+Tab/Ctrl+C/上下）使用 `terminal.send` 的控制文本，不追加 enter；IME 组合期间不发送，提交后发送；Live 文本域与 composer 互斥 owner。

### 2.9.4 staged reply 与压缩决策（M2-01）

- `rpc.staged-reply.v1`：**M2 不声明**。M2 的 `session.tabs.list`/`terminal.list` 预期单帧；若宿主返回 `reply_staged`/`reply_too_large`，显示列表错误并允许重试，不读取分片、不静默降级。依据：`runtime-rpc-staged-reply.ts`、`rpc-staged-reply-read.ts`；后续数据量证明需要时再单独提案。
- `transport.compressed-frames.v1`：**M2 不声明**，沿用 M0 决策（宿主不压缩）。M2-05 以未压缩 1 MB 回放/30 分钟输出实测；若证据不足再提案压缩，需用户批准后另行实现，不在 M2 静默开启。
- `terminal.subscribe.capabilities.outputAck`：**M2 不声明**。原生 ArkWeb bridge 丢弃 `write` 的 `onParsed`（Android 同样不启用），无法按 xterm 实际解析单元回 ack；宿主走 legacy 流。M2-05 以未压缩 legacy 路径实测稳定性；若宿主 credit 策略要求 ack，另行提案页面级解析回执，不伪造 ack。

### 2.9.5 Mock 支持与真实验证

| 能力 | Mock 6769 | 真实验证 |
| --- | --- | --- |
| `session.tabs.list` / `subscribe` / `unsubscribe` | 支持（single terminal tab；snapshot→updated） | 多标签/关闭/激活需真实桌面 |
| `terminal.list` / `subscribe` / `send` / `unsubscribe` | 支持（scrollback + 500ms data；无 `subscribed`/token/seq/ack） | 回放/实时/输入基础可验；ack/seq/streamId 需真实桌面 |
| `session.tabs.createTerminal` / `terminal.create` | 不支持 | M2-03 空态新建必须真实桌面 |
| `session.tabs.close` / `terminal.close` / `closeTab` / `closeAll` | 不支持 | M2-03 关闭/批量关闭必须真实桌面 |
| `terminal.rename` / `clearBuffer` / `setDisplayMode` / `updateViewport` / `resizeForClient` | 不支持 | M2-03 标签菜单/视口必须真实桌面 |
| `terminal.openInputSession` / `terminal.ackOutput` | 不支持 | M2-05 Live 走普通 `terminal.send`；`outputAck` 不声明，ack 需后续提案/真实桌面 |

## 2.10 Relay 连接与配对（M4-01 契约）

> 状态：M4-01 契约细化，待用户验收；M4-02 起实施。依据为 orca 主仓只读源码（`src/shared/remote-runtime/relay/`、`mobile/src/pairing/mobile-relay-*`、`mobile/src/transport/relay/`）与鸿蒙 SDK 声明；不访问生产 Relay。
> 本节的 Relay 是 **Orca 云 Relay**；桌面转发的 `mobile.desktop-relay.v1` / `mobileRelay.hosts.*` 不在本范围。

### 2.10.1 配对 offer 的 `relay` 对象

`relay` 仅在配对 offer 内出现，字段严格如下（`mobile-relay-pairing-offer.ts`）：

| 字段 | 类型 / 约束 | 说明 |
| --- | --- | --- |
| `v` | 字面量 `1` | Relay offer 版本 |
| `directorUrl` | 规范 `https:` origin，≤ 2048 字符 | 不接受路径、查询、末尾斜杠；用于邀请期 WebSocket 和恢复期 `/v1/resolve` |
| `cellUrl` | 规范 `https:` origin，≤ 2048 字符 | 当前 cell；`wss://<host>/v1/connect/<relayHostId>` 由其派生 |
| `assignmentEpoch` | 非负整数，≤ `Number.MAX_SAFE_INTEGER` | 必须严格大于已存 epoch 才接受 move |
| `relayHostId` | `^[A-Za-z0-9_-]{16}$` | 与 `publicKeyB64` 解码字节绑定的 Relay 主机标识；M4-02 需按共享实现核验派生 |
| `inviteToken` | `^[A-Za-z0-9_-]{43}$` | 一次性邀请凭据，禁止落日志/报告 |
| `inviteExpiresAt` | 未来毫秒时间戳；`> now` 且 `<= now + 10 min + 30 s` | 30 s 为 cell 时钟偏斜；过期 invite 不再向 director/cell 重试 |
| `e2eeFraming` | 字面量 `2` | Relay 只允许 E2EE v2，不允许 legacy 降级 |

- 顶层的 `publicKeyB64` 在 Relay offer 中必须是规范 32 字节 Base64（`^[A-Za-z0-9+/]{43}=$`，解码 32 字节并重新编码一致）；否则整个 offer 无效。
- `scope:"runtime"` 与 `relay` 同时出现 → 无效（Relay v1 只支持 mobile）；未知键忽略，不因未知字段拒绝整个 offer。
- `relayHostId` 派生（M4-02A 已核实）：`base64url(sha256(publicKeyB64 解码后的 32 字节)).slice(0, 16)`，与桌面 `deriveRelayHostId`（`src/main/runtime/mobile-cloud-relay/director/relay-http-client.ts:115-117`）一致；手机在解析 offer 时即校验，未通过不得建立 Relay 路径。

### 2.10.2 Relay 配对候选与安装

**竞速**（对齐 `pairing-candidate-race.ts`、`mobile-relay-direct-grace-timer.ts`）：

1. 解析 offer；若含 `relay`，并行准备直连候选（`endpoint`）与 Relay 候选（`cellUrl`/`directorUrl` + `inviteToken`）。
2. 上次在该网络直连成功时，直连拥有 **2.5 s** 提前量；否则两者从 0 开始。直连成功优先；Relay 仅作为直连不可达/失败时的路径。
3. 直连候选先完成 `status.get` 探测；Relay 候选先完成外层 `relay-hello` 与内层 E2EE v2 鉴权，再执行 `status.get`。
4. 25 s 配对预算内未成功则取消所有候选；不写半成品主机。

**`pairing.provisionRelay`**（RPC，方法名精确；`DeviceCredentialInstalledSchema`）：

- 参数（严格键集）：`{ reqId: string(1..128), newResumeTokenHash: base64url43, expectedCurrentHash?: base64url43 }`。
- 结果：`{ v:1, reqId, authorizationMode:'relay-basis'|'authenticated-direct', currentVersion: int>0, resumeExpiresAt: epochMs, graceExpiresAt?: epochMs }`。
- `reqId` 幂等；同 `reqId` 重试必须返回同一安装结果。`expectedCurrentHash` 用于轮换：不匹配时宿主拒绝，客户端不得当作新安装。
- 直连胜出但 offer 含 Relay 时，用**已鉴权直连**调用，`authorizationMode` 为 `authenticated-direct`；Relay 胜出时为 `relay-basis`。
- `provisionRelay` 的成功响应**不等于已提交**；必须再调用 `pairing.getEndpoints` 核对 `installStatus.state === 'committed'` 且 `result` 与安装结果逐字段一致，才可提升为持久凭据。

**`pairing.getEndpoints`**（RPC）：

- 参数（严格键集）：`{ installReqId?: string(1..128), resumeConfirmReqId?: string(1..128) }`。
- 结果：`{ v:1, relay: MobileRelayEndpoint|null, installStatus?: {v:1,reqId,state:'not-found'} | {v:1,reqId,state:'committed',result:DeviceCredentialInstalled}, resumeConfirmation?: DeviceResumeConfirmed }`。
- `MobileRelayEndpoint`：`{v:1,directorUrl,cellUrl,assignmentEpoch,relayHostId,e2eeFraming:2}`，全部规范校验。
- `DeviceResumeConfirmed`：`{v:1,reqId,currentVersion,acceptedAs:'current'|'grace',renewed:boolean,resumeExpiresAt,graceExpiresAt?}`。
- 旧宿主返回 `method_not_found`/`forbidden` → 视为不支持 Relay 安装；不把已成功的直连配对回滚。

**配对恢复 journal**（M4-02 实现，M4-01 定契约）：

- 在首次拨号前持久化：`journalId`、offer 指纹、host 身份、Relay 元数据、`installReqId`、`resumeConfirmReqId`、`pendingResumeTokenHash`；秘密 `deviceToken`、`inviteToken`、`pendingResumeToken` 分键存 Asset（见数据库设计 §3.2）。
- 崩溃/丢响应后按同一 `reqId` 查询 `getEndpoints`，只在 `committed` 时提升；不得生成第二个 `reqId` 重试同一安装。
- journal 过期宽限为 invite 到期后再 **10 分钟**；超过则放弃并清理，不无限重试。

**凭据版本与轮换**：

- 持久凭据为 `current`，可有 `grace`（旧版本过渡）与 `pending`（未确认的新版本）。
- `current.expiresAt - now <= 7 天` 或存在 `pending` 时触发轮换；先持久化 pending 的 token/hash/reqId，再 `provisionRelay`，再 `getEndpoints` 核对 committed，最后提升。
- Relay `relay-hello` 的 `acceptedCredentialVersion`/`acceptedAs` 必须与所拨凭据版本一致；`grace` 仅在 hello 明确接受时使用。
- 被明确拒绝的版本不再重试；`pending` 可保留一次慢重探（安装可能延迟提交），不得把 director 401 当作任意版本的撤销。

### 2.10.3 Relay 外层 WebSocket

- URL：`wss://<cellUrl host>/v1/connect/<encodeURIComponent(relayHostId)>`；`cellUrl` 或 `directorUrl` 作为 base 时均使用该路径，不携带查询/用户信息。
- 连接建立后手机发送文本帧：

```json
{"type":"relay-auth","v":1,"mode":"connect","credential":"<inviteToken|resumeToken>"}
```

- 服务端 `relay-hello`（严格键集）：
  - 拒绝：`{"type":"relay-hello","ok":false,"code":4000}`（`code` 为 4000–4999 整数）；
  - invite 接受：`{"type":"relay-hello","ok":true,"credentialKind":"invite","leaseExpiresAt":<epochMs>}`；
  - resume 接受：`{"type":"relay-hello","ok":true,"credentialKind":"resume","leaseExpiresAt":<epochMs>,"acceptedCredentialVersion":<int>,"acceptedAs":"current"|"grace","resumeExpiresAt":<epochMs>,"graceExpiresAt":<epochMs>?}`。
  - 成功 hello 后进入内层 E2EE v2；失败 hello 必须终止本次连接，不把内层握手当作外层成功。
- `relay-moved`（文本帧，严格键集）：`{type:"relay-moved",v:1,cellUrl:<规范 https origin>,assignmentEpoch:<int>}`。
  - 仅接受 **严格大于** 当前 `assignmentEpoch` 的 move；持久化新 cell/epoch 后再拨新 cell。非更新 move 视为当前分配仍有效，退避后重拨当前 cell，不得回退到更旧 cell。
- 关闭码/原因：

| 码 / 原因 | 语义 | 客户端处理 | 不得 |
| --- | --- | --- | --- |
| `4401` + `relay-hello` 明确拒绝 | 外层凭据被拒 | 标记该凭据版本拒绝，尝试后续版本；无可用版本进入需重新配对 | 裸 4401/首帧超时不得判为凭据撤销 |
| `4404` | 宿主离线（凭据已接受） | 进入 host-offline，5–10 s 起退避至 60 s；`attach-timeout` 允许一次 1–2 s 同 cell 重拨 | 不当作凭据被拒 |
| `4408` | peer dropped | 传输退避后重连 | 不清除主机 |
| `4409` | wrong cell | 通过 director/move 解析新 cell | 不当作凭据失败 |
| `4429` | limit exceeded | 退避，不与其它设备并发风暴 | 不立即重试 |
| `4503` | draining | 退避并等待 director 分配 | 不固定旧 cell 重试 |
| `1006`/无码 | 传输未达/错误 | unreachable，按网络错误退避 | 不误判桌面状态 |
| close reason `signed-out` | 桌面云会话退出 | 保留主机，显示需桌面登录；停止快速重试 | 不清除配对/凭据 |

- 关闭码与 reason 的鸿蒙 `webSocket` 透传需在 M4-02 用本地 WS 服务端实测；在验证前不得依据裸 4xxx 码做撤销配对决策。

### 2.10.4 内层 E2EE v2（Relay context）

- v2 `e2ee_hello.context` 固定为：

```json
{"protocol":"orca-mobile-e2ee","initiator":"mobile","responder":"desktop","transport":"relay","relayHostId":"<16 char>"}
```

  为 **精确五键**；direct 为四键（无 `relayHostId`），不得互相混用。
- `capabilities` 仍为精确键集：`{"framing":[2],"payloadKinds":["text","binary"]}`；多键/少键均拒绝。
- transcript 必须包含 `transport='relay'` 与 `relayHostId`；M0 的 `v2-transcript` 已预留 TLV，M4-02 扩展握手 context 校验。
- Relay 上 `e2ee_auth` 必须为精确三键：`{"type":"e2ee_auth","v":2,"transcriptHashB64":"...","deviceToken":"..."}`；不得携带 `clientCapabilities`。
- Relay **禁止 legacy**：v2 不支持/失败不得回退到旧 NaCl 握手；按协议不兼容或凭据错误处理。
- 鉴权成功后写入 v2 host latch；Relay 的 `deviceToken` 与直连使用同一设备注册表，但凭据轮换只影响 Relay resume token。

### 2.10.5 Director 解析

**配对期（WebSocket move）**：

- 连接 `wss://<directorUrl>/v1/connect/<relayHostId>`，发送 `relay-auth`（invite）；等待 `relay-moved`；默认 5 s 超时。
- 仅接受严格更新 epoch；成功后关闭 socket，持久化新 cell/epoch，再用 invite 拨新 cell。
- 非更新 move：保留当前 cell，退避后重拨；不得无限循环。

**恢复期（HTTPS resolve）**：

- 请求：`POST <directorUrl>/v1/resolve`，`content-type: application/json`，body `{"v":1,"relayHostId":"...","resumeToken":"..."}`。
- 响应 2xx：严格 `{v:1,cellUrl:<规范 https origin>,assignmentEpoch:<int>,leaseExpiresAt:<epochMs>}`；响应体上限 **16 KiB**（含 `content-length` 与实际文本长度）。
- 超时：首次 **5 s**；若发生超时，后续尝试放宽到 **10 s**，成功后恢复 5 s。HTTP 状态错误/坏 body 不改变超时预算。
- 非 2xx：401 为 director 拒绝（stale/pending 语义见 §2.10.2），429/5xx 按 `Retry-After`（上限 **120 s**）加本地退避；`Retry-After` 只提高等待，不加速。
- 解析结果中的 `assignmentEpoch` 不得小于已存值；小于等于当前值不得回退 cell。
- 鸿蒙实现使用 `@kit.NetworkKit` 的 `http.createHttp()`；不新增 ohpm 依赖。M4-02 在设备上核实响应头/超时行为。

### 2.10.6 Relay 上的 RPC 会话

- 内层 E2EE 建立后，RPC 帧与直连相同：JSON-RPC 请求/响应、`terminal.subscribe`/`runtime.clientEvents.subscribe` 等订阅、二进制终端帧。
- Relay `terminal.subscribe` 的 `capabilities` 仍按 API §2.9；Relay 不改变 ack 语义。
- 会话状态：`connecting` → `handshaking` → `connected`；`leaseExpiresAt` 作为 attach deadline（来自 hello），`resumeExpiresAt` 用于凭据续期。
- 存活探测：空闲 15 s、探测 4 s；后台恢复/网络变化触发立即探测；探测失败关闭 socket 并按退避重连。
- 迁移：路径切换只迁移逻辑客户端与订阅；在途请求以“投递未知”失败，**不重放**；终端输入不缓存/不自动重试，草稿保留。

### 2.10.7 权限、兼容与验证边界

- `pairing.provisionRelay` / `pairing.getEndpoints` / `pairing.getDirectEndpoints` 的声明权限为 `pairing-admin`；手机在 allowlist 内，**经 paired desktop 转发的 delegated 手机被拒绝**（`rpc-caller-scope.ts`）。Relay 直连属于非 delegated 手机，M4-02 仍需用真实宿主验证。
- `pairing.getDirectEndpoints` 在 Relay 路径上仅可用于刷新直连候选；返回 `forbidden`/`method_not_found` 时视为不支持，保留现有 endpoint，不阻断 Relay。
- 旧宿主不支持 Relay 方法：直连配对继续；不显示 Relay 路径；不写半套 overlay。
- **M4-01 不向生产 Relay 发任何请求**；M4-02 先本地 Fake Relay/Director 覆盖错误码、move、Retry-After、竞速，再用用户本人桌面 + Orca Relay 做真实配对；真实令牌/主机信息不得进入仓库或日志。

### 2.10.8 连接日志事件与脱敏（Relay 扩展）

- 事件码（M4-02 实现）：`relay-resolve-start/ok/fail`、`relay-moved`、`relay-hello-rejected`、`relay-host-offline`、`relay-signed-out`、`relay-credential-refused`、`relay-backoff`、`relay-connected`、`relay-path-switched`、`direct-return-probe`、`relay-credential-rotation`。
- 日志 detail 只允许：cell/director 的 host（username/path 去掉）、epoch、关闭码、版本、`acceptedAs`、尝试次数、路径标签。**禁止**：`inviteToken`、`resumeToken`、`pendingResumeToken`、`newResumeTokenHash`、`deviceToken`、`publicKeyB64` 全文、配对码、完整 connect URL 中的敏感查询。
- 于现有 `ConnectionLogStore` 的通用 token/publicKey/userinfo 脱敏外，M4-02 增加上述 Relay 键名与 `newResumeTokenHash` 的专项单测。

## 2.11 通知与推送（M5-01 契约）

> 状态：R-05 结论（2026-12-06）：Orca 云推送网关暂不支持鸿蒙（`MOBILE_PUSH_PLATFORMS=['ios','android']`，网关契约不在本仓库）。M5-02 使用 `notifications.subscribe` + Notification Kit 本地通知；M5-03（Push Kit 注册）为条件任务，**不执行**。
> 依据（只读）：`src/shared/rpc-contract/notifications/notifications-params.ts`、`src/main/runtime/rpc/methods/notifications/notifications.ts`、`src/shared/notifications/mobile-push-contract.ts`、`mobile/src/notifications/`。

### 2.11.1 桌面通知流（前台，M5-02 使用）

`notifications.subscribe`（流式；权限 `workspace`；手机在 allowlist 内）：

- 参数（可选）：`{ includeDesktopSuppressed?: boolean }`；手机传 `true` 以接收被桌面抑制的事件，再由客户端按投递规则过滤。
- 事件（服务端逐帧发送）：
  - `{ type:'ready', subscriptionId, epoch }`：订阅就绪；`epoch` 为通知计数器生命周期标识。
  - `{ type:'notification', source, agentState?, title, body, worktreeId?, paneKey?, executionHost?, notificationId?, notificationSeq?, notificationEpoch?, desktopAllowed?, desktopAway?, attentionKey?, emittedAt? }`。
    - `source`: `agent-task-complete` | `terminal-bell` | `test` | `plugin`。
    - `agentState`: `needs-input` | `finished`（`agent-task-complete` 映射后）；其他来源可省略。
    - `desktopAllowed === false` 表示桌面端已抑制；`desktopAway` 表示桌面是否离开（仅流提供）。
  - `{ type:'dismiss', notificationId, notificationSeq?, notificationEpoch? }`：撤回/关闭对应通知。
  - `{ type:'end' }`：订阅结束（重连/取消）。
- `notifications.unsubscribe`（权限 `workspace`）：`{ subscriptionId }` → `{ unsubscribed: true }`。
- `notifications.getMissedSince`（权限 `workspace`）：`{ lastSeenSeq, epoch?, includeDesktopSuppressed?, deliveredPushes? }` → `{ notifications, epoch, dismissedPushes? }`。手机仅用于去重/补撤回，**不得把补发事件当作新的系统通知再次展示**。
- `notifications.reportDesktopPresence`（`{away:boolean}`）与 `notifications.pushCoverage`（`{tokenDigests, subject}`）仅桌面 runtime 调用；手机不调用。
- 兼容：旧宿主返回 `method_not_found`/`forbidden` 或订阅失败时，M5-02 降级为 `WorktreeStore` 状态边沿检测（见 PRD HM-F05），不阻断连接。

### 2.11.2 推送注册（M5-03 条件任务，不执行）

- `notifications.registerPush`（权限 `pairing-admin`；仅 `clientKind=mobile` 且有 `pairedDeviceId`）：
  - 参数（严格键集）：`{ platform, token, apnsEnvironment?, filter }`；`platform` 当前枚举 `ios|android`；`filter` 为 `{onlyWhenDesktopAway?, onlyWhenAgentNeedsInput?, sound?, badge?}`。
  - 结果：`{ registered:true, registrationId }` 或 `{ registered:false, reason }`；`reason` ∈ `gateway_unreachable|gateway_rejected|not_mobile|registration_storage_failed|throttled`。
- `notifications.testPush`（权限 `pairing-admin`；无参数）→ `{ accepted:true }` 或 `{ accepted:false, reason, clockSkewSeconds? }`；`reason` ∈ `not_registered|unavailable|rate_limited|rejected`。
- `notifications.unregisterPush`（权限 `pairing-admin`；无参数）→ `{ unregistered: boolean }`。
- **R-05 限制**：平台枚举无 `harmonyos`；手机不得伪造 `ios`/`android` 注册。M5-03 仅在网关支持鸿蒙且用户另行授权后重新规划；Push Token 不得写入 Preferences/日志，届时仅存 Asset 或内存。

### 2.11.3 本地通知（客户端，Notification Kit）

- 权限/开关：`notificationManager.requestEnableNotification(context)`（@since 10）、`isNotificationEnabled()`（@since 11）、`openNotificationSettings(context)`（@since 13）。
- 发布/取消/角标：`publish(NotificationRequest)`、`cancel(id)`、`cancelAll()`、`setBadgeNumber(n)`（@since 9/10，见技术设计 §2.2）。
- 本地通知不经过 RPC；标题/正文来自桌面事件（已裁剪）或本地状态摘要（机器名/工作区名/状态），不含终端命令、令牌、公钥或配对码。
- 点击路由：`WantAgent` 参数 `{hostId, worktreeId, paneKey?, executionHost?}`；`EntryAbility.onCreate`/`onNewWant` 解析，冷/热启动共用同一路由函数；主机离线/凭据失效/已移除按 PRD HM-F05 回退。
- 去重/冷却：`notificationEpoch+notificationSeq`（无 seq 用 `notificationId`）；同一 `attentionKey ?? worktreeId ?? 'global'` 5 s 内一次；`dismiss` 取消本地通知。
- 移除主机：取消该主机本地通知、删除 `orca:notificationWatermark.v1.<hostId>`、清理内存基线与角标；M5-03 启用时再前置 `notifications.unregisterPush`。

### 2.11.4 错误、兼容与隐私

- 通知流失败（`method_not_found`/`forbidden`/`end`）→ 降级状态边沿或等待重连后重新订阅；不得把通知失败当作连接失败。
- 通知发布失败不阻断会话与连接；本地通知权限被系统关闭时只更新 UI 状态，不反复弹窗。
- 日志/报告中不得出现 Push Token、通知正文中的敏感内容、设备令牌、公钥全文或配对码。

## 3. 接口目录（首期对照表）

M0 范围登记 `status.get` 与 `worktree.ps`；M1-01 增补直连配对、主机目录、工作区/agent 事件流与激活；其余能力随里程碑首项细化。方法名以桌面路由表为准：`worktree.ps` 在 `src/main/runtime/rpc/server/runtime-rpc-mobile-method-routing.ts:305`。

| 能力（PRD 编号） | 用到的 RPC 方法或订阅 | 来源文件与要点 | 鸿蒙侧实现状态 | 关联计划 |
| --- | --- | --- | --- | --- |
| M0 协议版本检查 / HM-F16 | `status.get`（权限 `workspace`；`probe:true` 返回 `{runtimeId, graphStatus}`） | handler `status.ts:8-35`；`RuntimeStatus` + `hostDescriptor?{installationId, machineBinding?}`、`hostMachine?{kind, model}`、`pairedDeviceId?`、`appVersion`、`remoteUpdateSupport`；手机宽松解析（`host-status-reply-schema.ts:15-33`），缺字段按 0，读取失败 fail-open。版本常量见 2.5；拦截页见 2.7/PRD F16 | 已实现 M0-06；M1-05 接拦截页 | M0-06、M1-05 |
| M0 工作区冒烟 / HM-F03 | `worktree.ps`（权限 `workspace`） | handler `worktree-catalog-methods.ts:24-69`；参数/结果/行字段见 2.8.1；快照轮询（`afterSnapshotId`/`acceptRowDelta`）M1-06 再实现；Mock 只回 `{worktrees,totalCount,truncated}` | 已实现 M0-06（冒烟）；M1-06 接业务列表 | M0-06、M1-06 |
| HM-F01 配对（直连） | 配对 offer（非 RPC）；直连 `status.get` 探测；`pairing.exchangeTicket`；`pairing.getDirectEndpoints` | offer 解析/校验见 2.7.1；直连步骤见 2.7.2；ticket exchange 见 2.7.3；来源 `pairing.ts`、`pre-profile-pairing-coordinator.ts`、`pairing-candidate-race.ts`、`pairing-ticket-exchange.ts` | 已实现 M1-03/M1-04（仅直连；Relay M4） | M1-03、M1-04 |
| HM-F01 Relay 配对（M4） | `pairing.provisionRelay`、`pairing.getEndpoints`；Relay `wss://`/Director `/v1/resolve`；E2EE v2 relay context | 见 2.10；来源 `mobile-relay-pairing-offer.ts`、`mobile-relay-credential-contract.ts`、`mobile-relay-phone-protocol.ts`、`mobile-relay-resume-director.ts` | 契约 M4-01；M4-02 起实现 | M4-02、M4-03 |
| HM-F02 主机连接 | `status.get`；`pairing.getDirectEndpoints`；主机编辑/移除为本地操作 | 连接状态与鉴权失败语义见 2.4/2.7.4；地址规范化/名称/移除见 2.7.5；来源 `host-endpoint.ts`、`host-endpoint-edit.ts`、`host-store.ts`、`host-removal-lifecycle.ts` | 已实现 M1-05；`pairing.getDirectEndpoints` 地址跟随未实现 | M1-05 |
| HM-F03 工作区列表与 agent 状态 | `worktree.ps`；`runtime.clientEvents.subscribe`/`unsubscribe`；`worktree.activate` | 行/agent 字段与状态见 2.8.1；事件与轮询兜底见 2.8.2；激活语义见 2.8.3；来源 `runtime-worktree-contracts.ts`、`worktree-catalog-methods.ts`、`runtime-client-events.ts`、`client-events.ts`、`workspace-activation.ts` | 已实现 M1-06（3s 轮询；事件流未接） | M1-06 |
| HM-F04 终端 | `session.tabs.list/subscribe/createTerminal/activate/close`；`terminal.list/subscribe/unsubscribe/send/openInputSession/ackOutput/rename/clearBuffer/setDisplayMode/updateViewport` | 见 2.9；输入/输出/标签/ack；Mock 仅支持基础 list/subscribe/send/unsubscribe | M2 已验收（2026-12-05）；M2-01 契约、M2-02 引擎/订阅、M2-03 会话页、M2-04 输入、M2-05 Live/字号完成；性能/真实桌面遗留复测；outputAck 不声明 | M2-01 |
| HM-F05 推送注册 | 待核对（`notifications.registerPush` 等，M5 核对） | — | 未实现 | M5-01 |
| M1 主机地址跟随 | `pairing.getDirectEndpoints` | 参数 `{}`；结果 `{v:1, endpoints:string[]}`；仅 `directEndpointOrigin==='host'` 可跟随；替换前需已鉴权拨测；delegated 手机被拒绝；旧宿主 `forbidden`/`method_not_found` 视为不支持 | 未实现 | M1-05 |
| M1 配对令牌交换 | `pairing.exchangeTicket` | 参数 `{deviceToken: 48–128 位小写 hex}`；结果 `{deviceId}`；能力 `pairing.ticket-exchange.v1`；旧宿主无方法则保留原令牌 | 已实现 M1-03（本地测试覆盖成功/失败） | M1-03 |
| M1 主机事件流 | `runtime.clientEvents.subscribe` / `unsubscribe` | 订阅 `{}`（手机不传 `browserHostRequests`）；`ready{subscriptionId}` → 事件 → `end`；M1 关注 `worktreesChanged`/`reposChanged`/`worktreeRowsChanged`/`agentListChanged`；未知类型忽略 | 未实现（M1-06 用 3s 轮询；事件流后续） | M1-06 |
| M1 工作区激活 | `worktree.activate` | 参数 `{worktree, notifyClients?, navigation?}`；结果含 `activated`、`sleepingAgentWake`、`hostWindow?`；`unsupported-headless` 不得宣称 agent 已恢复 | 已实现 M1-06（会话入口使用） | M1-06 |

## 4. 单项对照模板

### 待编号：方法名

- 对应 PRD 能力与调用场景：待确认。
- 来源文件与行为说明：待核对。
- 请求字段、响应字段、错误语义：引用来源类型，不复制全部字段；只记录鸿蒙侧需要特别处理的语义（空值、时间、枚举、二进制）。
- 与 Android 版实现的差异：待确认。
- 验证方式：Mock Server 场景 / 真实桌面。

## 5. Mock、联调与验证

- 首选 `../../mobile/scripts/mock-server.ts`，场景由环境变量与控制文件切换（见 `../../mobile/README.md`“Mock Server”）。
- 真实桌面联调前确认桌面版本与协议版本。
- 不连接 Orca 生产 Relay 做试验，除非用户明确授权。

## 6. 未决问题与完成条件

| 问题 | 影响范围 | 当前选项 | 是否阻断 | 确认结论 |
| --- | --- | --- | --- | --- |
| 首期范围 | 无法列出需对照的方法 | 已定（D-002）；M1 只做 F01 直连、F02、F03、F16 | 否 | 已确认 |
| 推送平台是否新增鸿蒙枚举 | 桌面、网关、共享契约 | 需改主仓与云端 | 影响 HM-F05 | 待确认（M5，R-05） |
| 客户端是否需要向桌面声明“鸿蒙”平台身份 | 能力协商、页面包适配 | **M1 不需要单独声明**：连接上下文以 `clientKind=mobile` 区分手机；功能能力由 `runtime.clientCapabilities.update` 的字符串声明（`mobile-runtime-client-capabilities.ts`），不含 OS 身份；页面包/平台适配留 M2+ 再核对 | 否（M1） | M1 不阻断 |
| 协议拦截页的更新渠道 | B1-22 更新按钮 | AppGallery / 侧载 / 其他未定；M1 只做说明、返回与重试 | 否 | 待 M6 |
| `pairing.getDirectEndpoints` 对 delegated 手机的权限 | 主机地址跟随 | 直连手机允许；delegated（经 paired desktop 转发）手机被拒绝；Relay 直连为非 delegated，理论允许 | 否 | M4-01 核对源码；真实宿主行为由 M4-02/03 验证，不支持则保留地址 |

完成条件：首期每个能力用到的协议面都有来源、语义要点和验证方式；不表示代码已实现。

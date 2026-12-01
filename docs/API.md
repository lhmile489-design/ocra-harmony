# 既有协议契约对照

> 状态：来源已整理；逐项对照未开始。
> 适用迭代：首期迁移。整理日期：2026-12-01。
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

## 2. 全局通信约定（待按源码核对后填写）

| 类别 | 必须明确的内容 | 当前结论 |
| --- | --- | --- |
| 传输 | WebSocket；直连 `ws://` / `wss://` 默认端口 6768，或 Relay `wss` | 已知事实，细节待核对 |
| 帧与编码 | 文本 / 二进制帧、压缩（gzip）、分块 | 待核对 |
| 身份 | 设备令牌、主机公钥固定（pin） | 待核对 |
| 请求响应与错误 | RPC 信封、错误码、超时 | 待核对 |
| 订阅 | `terminal.subscribe` 等流式事件 | 待核对 |
| 版本协商 | `status.get` 交换版本号 | 已知事实，细节待核对 |

## 3. 接口目录（首期对照表）

首期范围确认后，只为入选功能列出用到的方法。来源方法名以路由表为准，不手写猜测。

| 能力（PRD 编号） | 用到的 RPC 方法或订阅 | 来源文件 | 鸿蒙侧实现状态 | 关联计划 |
| --- | --- | --- | --- | --- |
| HM-F01 配对 | 待核对 | — | 未实现 | 待计划 |
| HM-F02 主机连接 | 待核对 | — | 未实现 | 待计划 |
| HM-F03 工作区列表 | 待核对 | — | 未实现 | 待计划 |
| HM-F04 终端 | 待核对 | — | 未实现 | 待计划 |
| HM-F05 推送注册 | 待核对 | — | 未实现 | 待计划 |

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
| 首期范围未确认 | 无法列出需对照的方法 | 先确认 PRD 第 4 节 | 是 | 待确认 |
| 推送平台是否新增鸿蒙枚举 | 桌面、网关、共享契约 | 需改主仓与云端 | 影响 HM-F05 | 待确认 |
| 客户端是否需要向桌面声明“鸿蒙”平台身份 | 能力协商、页面包适配 | 待核对 `mobile-runtime-client-capabilities.ts` | 待评估 | 待确认 |

完成条件：首期每个能力用到的协议面都有来源、语义要点和验证方式；不表示代码已实现。

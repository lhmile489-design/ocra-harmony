# core/transport — CAP-TRANSPORT

职责：WebSocket 连接状态机、legacy/v2 握手、RPC 客户端、重连与超时、协议版本检查。

- 依赖方向：依赖 `core/crypto`；不反向依赖 `core/store` 的具体实现（通过接口注入）。
- 实施任务：M0-06（见 `docs/plans/PLAN-M0.md`）；协议细节见 `docs/API.md` 第 2 节。
- 目录约定：`docs/技术设计.md` 第 3 节。

M0-06 已实现：协议版本与兼容判定、legacy/v2 握手 crypto、握手状态机、锁定/降级策略、RPC 信封与请求跟踪、直连 WebSocket 客户端、latch 适配器。本地测试见 `entry/src/test/Transport*.test.ets`，设备自检见 `pages/TransportProbePage.ets` 与 `docs/技术设计.md` 第 10 节。M0 不包含：重连退避、Relay/wss、发送侧背压队列、staged reply、压缩、二进制业务帧；v2 端到端留 M1-03。

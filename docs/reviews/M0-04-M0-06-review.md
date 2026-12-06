# M0-04 / M0-06 独立审查报告

> 日期：2026-12-04
> 审查者：task-reviewer（独立只读；用户授权合并复核 M0-04 + M0-06）
> 范围：`entry/src/main/ets/core/crypto/`、`core/transport/`、相关测试与自检页、`docs/plans/PLAN-M0.md`、`docs/技术设计.md`、`docs/API.md` 第 2 节；只读对照 orca 主仓。
> 本报告只列问题与处置，不构成验收结论，不放行 M0 之后的任何任务。

## 结论

- 未发现阻断问题。
- 2 个重要问题（连接生命周期、协议错误后的在途请求）已修复并回归。
- 次要问题按下列处置；部分明确留到 M1/M6。
- 按审查指出的“v2 真实 crypto 未测”缺口，补充了设备侧 v2 自检，并因此发现并修复一个真实设备差异（`TextEncoder.encodeInto('')` 返回 undefined）。

## 重要问题与处置

1. **连接/握手超时与启动失败未强制关闭/未进终态；socket 事件无代际守卫**
   - 位置：`core/transport/direct-rpc-client.ets`（超时、`failConnect`、`handleSocketClosed`、`handleHandshakeAuthenticated`、`connect`）。
   - 风险：超时后 socket 仍打开、状态停在 HANDSHAKING；迟到 ack 可把状态改回 CONNECTED；重复 connect 会被旧 socket 事件干扰。
   - 处置：已修复。`failConnect` 统一清定时器、作废旧代际、关闭 socket、置终态；所有 socket/握手事件带 generation 守卫；`connect()` 拒绝重入。
2. **已连接后协议错误关闭 socket，但在途 RPC 未立即拒绝**
   - 位置：`direct-rpc-client.ets` 的 `handleHandshakeProtocolError`。
   - 风险：调用方要等满 30 s 超时。
   - 处置：已修复。协议错误路径先 `tracker.rejectAll` 再关闭；与传输失败路径一致。

## 次要问题与处置

3. legacy `sealAuth` 缺少 ready 之后的降级复核 → 已补 `mayUseLegacy()` 检查。
4. 连接后 RPC `unauthorized` 未进入鉴权失败路径 → M0 单连接不实现鉴权重试预算；已在技术设计 §10 明确留 M1-03。
5. 未发送 `runtime.clientCapabilities.update` → M0 不声明能力；已在技术设计 §10 明确留 M1/M2（压缩/staged reply 前必须补）。
6. `handleHandshakeSendText` 为公开方法 → 当前唯一业务路径已确认经 `HandshakeMachine.sealText`；M1 收窄可见性或改为只接受已密封帧。
7. CryptoProbe 内层 SHA-256 异常未计入失败数 → 已修复。
8. 设备测试 1 ms 超时存在时序波动 → 已移除该用例；本地 tracker 超时测试为确定性覆盖。
9. 模块 README 过期 / 未使用导入 → 已更新/清理；`Nacl.xsalsa20Xor` 越界读取无功能影响，记录为维护注意项；Mock 固定参数与自检页进入主 HAP，M6 发布前清理或构建变体隔离。

## 审查后补充验证

- 新增 `core/transport/testing/V2HandshakeSelfTest.ets` 与 TransportProbe 6 项 v2 真实 crypto 自检（模拟桌面 ready/auth/ack/业务帧/错误路径）。
- 该自检发现：`util.TextEncoder.encodeInto('')` 在 API 26 设备返回 undefined，导致直连 v2 transcript 的空 `relayHostId` 编码失败；`utf8ToBytes('')` 已显式返回空字节。官方向量使用 relay context，未覆盖此路径。
- 回归结果：本地单测 59/59；G-BUILD 成功（10 条 syscap 在已批准基线内、无新增警告）；设备 TransportProbe 14/14。证据：`docs/plans/evidence/m0-06/m006-final3.jpeg`、`mock-server-6769.log`。

## 验证缺口（仍未关闭）

- 设备 hypium（`CryptoDevice.test.ets`、`StorageDevice.test.ets`、`TransportDevice.test.ets`）仅编译通过，`signingConfigs` 为空，未执行。
- v2 端到端未跑（Mock 对 v2 回 4001；真实桌面留 M1-03）；v2 自检是模拟桌面，不是端到端。
- 设备截图未绑定构建哈希/提交号；Mock 服务端日志已归档但无时间戳。
- G-LINT 仍只有 IDE 入口，CLI 不可用。
- 工作区有基线之后的未提交改动，无任务级 diff；本次按点名文件审查。

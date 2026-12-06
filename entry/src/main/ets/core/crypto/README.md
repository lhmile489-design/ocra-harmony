# core/crypto — CAP-CRYPTO

职责：与现网 Orca 协议逐字节兼容的加密原语（legacy NaCl、v2 密钥派生与 framing）。

- 边界与依赖：不依赖 `ui` / `features`；除随机数外不依赖系统加密 API 之外的模块（便于本地单测）。
- 实施任务：M0-04（见 `docs/plans/PLAN-M0.md`）。
- 目录约定与移植规则：`docs/技术设计.md` 第 3 节。

M0-04 已实现：`bytes.ets`、`b64.ets`、`random.ets`、`legacy-e2ee.ets`、`v2-transcript.ets`、`v2-key-schedule.ets`、`v2-framing.ets`、`nacl/Nacl.ets`、`vectors/LegacyVectors.ets`（测试夹具）。本地向量测试与设备 CryptoProbe 自检见 `entry/src/test/Crypto*.test.ets`、`pages/CryptoProbePage.ets` 与 `docs/技术设计.md` 第 10 节。未包含：压缩帧（首期不声明）。

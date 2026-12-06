# core/store — CAP-STORE

职责：Asset（凭据）与 Preferences（主机记录、v2 锁定集合、偏好）的封装、读写串行化与结构版本迁移。

- 数据项与生命周期：`docs/数据库设计.md` 第 3–5 节。
- 实施任务：M0-05（见 `docs/plans/PLAN-M0.md`）。
- 目录约定：`docs/技术设计.md` 第 3 节。

M0-03 仅建立目录骨架与占位文件，未包含任何实现。

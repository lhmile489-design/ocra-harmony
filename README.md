# Orca 鸿蒙版（ocraHarmony）

> 状态：迁移路线（C 混合）与首期范围已定；DESIGN.md v0.1 可交设计稿绘制；RV-01 风险验证已验收；路线图与 M0 计划已同意推进，M0-01 已放行；具体库选型未完成；尚无业务代码。
> 脚手架来源：`E:\Agent-skills\dev-constraints\fullstack-docs-scaffold`（v2.2，2026-11-30），2026-12-01 适配。

## 1. 这是什么

把 [Orca](https://orca.dev) 移动端的 Android 版（位于 `../../mobile/`，Expo + React Native）迁移为 HarmonyOS 原生应用。

Orca 移动端是桌面 Orca 的“遥控器”：与桌面配对后，查看各工作区（worktree）与 agent 状态、读终端输出并输入、在聊天视图中回复 agent、做简单的源码管理、接收 agent 完成通知。桌面始终是数据来源，手机不运行 agent。

本目录只负责鸿蒙客户端；服务端沿用 Orca 桌面 / Remote Orca Server 与 Orca 云服务，不在此新建后端。

目录名 `ocraHarmony` 与产品名 Orca 拼写不一致，是否更名待确认（见 [PRODUCT.md](PRODUCT.md) 未决问题）。

## 2. 第一次给 agent 的任务

```text
先阅读本目录 CLAUDE.md 和 WORKFLOW.md，按 CLAUDE.md 的首次接手清单检查项目。
目前先协助我确认 PRODUCT.md 与 docs/PRD.md，以及 docs/技术设计.md 第 2 节的迁移路线。
Android 版代码在 ../../mobile/，只读参考，不改 orca 主仓。
不擅自决定范围与选型；未确认内容不能直接实施；每次任务后汇报并等我回复。
```

## 3. 根目录文档

| 文档 | 用途 |
| --- | --- |
| [CLAUDE.md](CLAUDE.md) | 唯一约束入口：执行规则、阶段映射、文档索引、Skills 索引 |
| [PRODUCT.md](PRODUCT.md) | 鸿蒙版的稳定定位、用户、价值、概念与边界（草案） |
| [WORKFLOW.md](WORKFLOW.md) | 通用 13 阶段流程（与脚手架母版一致，未改动） |
| [DESIGN.md](DESIGN.md) | 全局 UI 准则、设计令牌、鸿蒙组件映射、设计稿交付要求（v0.1） |
| README.md | 本文件：简介、上手、命令入口 |

## 4. 详细文档

| 文档 | 本项目中的含义 | 状态 |
| --- | --- | --- |
| [docs/PRD.md](docs/PRD.md) | 首期迁移范围、规则与验收；附 Android 现有能力清单 | 草案 |
| [docs/技术设计.md](docs/技术设计.md) | 迁移路线、选型、关键链路、风险、质量门禁 | 路线已定，库选型待风险验证 |
| [docs/API.md](docs/API.md) | 与桌面 RPC、Relay、推送网关的既有协议对照（不新设计后端） | 来源已整理，逐项对照未开始 |
| [docs/数据库设计.md](docs/数据库设计.md) | 端侧存储：凭据、偏好、缓存、草稿 | 现状已整理，方案未确认 |
| [docs/PLAN-ROADMAP.md](docs/PLAN-ROADMAP.md) | 全里程碑路线 | v0.1，已同意推进 |
| [docs/plans/PLAN-M0.md](docs/plans/PLAN-M0.md) | M0 详细计划 | v0.1，M0-01 已放行 |
| [docs/design/](docs/design/README.md) | 设计稿：批次 1 PNG、规格标注、审稿台 `_src/gallery.html` | 批次 1 已审核（2026-12-02），页面开发须严格按稿 |
| [docs/decisions.md](docs/decisions.md) | 重要决策：D-001 迁移路线、D-002 首期范围 | 已采纳 |
| [docs/发布清单.md](docs/发布清单.md) | 签名、分发、回退与冒烟 | 模板，已加鸿蒙检查项 |

## 5. 项目状态

迁移路线与首期范围已定（docs/decisions.md D-001、D-002）；设计令牌与准则已定，批次 1 设计稿已审核；RV-01 风险验证已验收；具体库选型未完成；Skills 已放置但未审核；实施未批准；运行命令未验证。进度以当前 PLAN 为准：路线图与 M0 计划 v0.1 已同意推进，M0-01 已放行（外部 agent 执行）。

## 6. 运行与验证入口

| 命令标识 | 操作 | 实际命令或脚本入口 | 前置条件与验证状态 |
| --- | --- | --- | --- |
| HM-INSTALL | 安装 ohpm 依赖 | DevEco Studio 同步，或 `ohpm install`（待核实） | 需 DevEco Studio / 命令行工具；未验证 |
| HM-BUILD | 构建 HAP | DevEco Studio 构建，或 `hvigorw assembleHap`（待核实，工程内无 `hvigorw` 脚本） | 未验证 |
| HM-RUN | 在模拟器或真机运行 | DevEco Studio 运行 | 需签名配置（当前 `signingConfigs` 为空）；未验证 |
| HM-LINT | 代码检查 | DevEco Code Linter，配置见 `code-linter.json5` | 未验证 |
| HM-TEST | 单元 / 设备测试 | `entry/src/test`、`entry/src/ohosTest`（hypium 1.0.25） | 未验证 |
| ORCA-MOCK | 不依赖桌面的模拟服务端 | 在 `../../mobile/` 下 `pnpm mock-server`，端口 6768，令牌 `mock-device-token` | 需 Node 24+ 与 pnpm；鸿蒙模拟器访问宿主机的地址未验证 |
| ORCA-DESKTOP | 真实桌面联调 | 在 `../../` 下 `pnpm install`、`pnpm dev` | 见 `../../mobile/README.md`；未在本项目验证 |

工程建立后给技术设计中的每个质量门禁分配命令标识，在此表维护真实命令；技术设计只引用标识。

不要把其他项目命令未经验证就填成可用操作。不在此文件写真实密钥、配对码或设备令牌。

## 7. 项目建立后补充

- DevEco Studio 与 SDK 版本、命令行工具安装方式。
- 签名配置方式（不提交证书与密码）。
- 联调方式：Mock Server、真实桌面、Relay。
- 常见问题与已知限制。

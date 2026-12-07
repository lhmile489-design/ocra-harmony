# Orca 鸿蒙版项目工作规则

> 适用范围：`harmony/ocraHarmony/` 及其子目录。本文件是本子项目唯一的约束、首次上手与文档索引入口。
> 来源：`E:\Agent-skills\dev-constraints\fullstack-docs-scaffold`（CLAUDE 模板 v2.1、WORKFLOW v2.2），2026-12-01 按本项目适配。
> 当前阶段：迁移路线（C 混合）与首期范围已定（docs/decisions.md D-001、D-002）；DESIGN.md v0.1 已可交设计 agent 出稿；RV-01 风险验证已验收；M0 已全部验收（2026-12-04）；M1 计划已建立（docs/plans/PLAN-M1.md），M1 已全部验收（2026-12-05，M1-01 至 M1-06）；M2-01 至 M2-05 已全部验收（2026-12-05），M2 完成；M3 计划与路线调整已确认，M3-01 至 M3-07 已全部验收（2026-12-06），M3 完成；M4 计划已确认；M4-01（Relay 契约细化）、D-006（Relay 凭据分键存储）与 M4-02A（Relay 协议/存储内核）已验收（2026-12-06）；M4-02B（Relay 链路/配对/恢复）已验收（2026-12-06，用户报告配对成功）；M4-03 拆为 M4-03A/B，M4-03A（逻辑连接层/自动回退）与 M4-03B（回切/轮换/升级/路径标签）已验收（2026-12-06），M4 里程碑完成；M5 计划已确认；M5-01、M5-02 与 D-007 已验收（2026-12-06），M5 里程碑完成（M5-03 按 R-05/D-007 不执行）；M6 计划 v0.3 与发布决策 D-008（修订版，对齐已申请 AGC 证书 `com.example.ocraharmony`）已确认（docs/plans/PLAN-M6.md）；M6-01 已验收（2026-12-06）；M6-02 已完成（2026-12-07，真实桌面 / B1-14 真机后续复测）；M6-03 进行中（2026-12-07 用户指示执行下一任务）。PRODUCT / PRD 其余部分仍为草案（M1–M5 范围已细化）。

## 0. 强制执行原则

### 严格按照 WORKFLOW 开发路线执行

- 必须严格按照根目录 [WORKFLOW.md](WORKFLOW.md) 的阶段依赖、交付产物、完成条件和审核要求执行，不得把它当作可忽略的建议。
- 每次开始任务前，核对当前阶段、前置资料、当前计划和用户授权，说明本轮对应哪个阶段、准备交付什么。
- 前置条件不满足或审核未通过时，不得跳过文档、改变阶段顺序、提前实施或进入依赖该结论的下一阶段。
- 实施时只允许当前小任务内部按授权分工，不得并行启动不同任务编号。
- 认为路线、范围或计划需要调整时，先说明原因、影响与建议，经用户确认后同步文档再执行。

### 有问题先问，不擅自做决策

- 需求不清、文档冲突、异常失败或需要选方案时，先查文档、代码和证据；仍不能明确时向用户提问，说明事实、影响、选项和建议。
- 不得擅自决定迁移路线、首期范围、技术栈、依赖、协议改动、存储结构、权限、包名与签名等未确认事项；写进假设或决策日志不等于获批。
- 已确认规则下的执行与验证无需反复询问；超出既有约定必须先问。

### M0 开工前先规划所有已知里程碑

- 在 [docs/PLAN-ROADMAP.md](docs/PLAN-ROADMAP.md) 一次梳理当前确认范围内的全部里程碑及编号小任务，M0 详细计划写在 [docs/plans/PLAN-M0.md](docs/plans/PLAN-M0.md)。
- 整条路线和 M0 详细计划经用户审核、并明确放行首项后，才开始实施。

### 每次只执行一个小任务：汇报、问亲测、等待

- 一次只领取一个已放行的编号小任务；整份计划获批或“执行 M0”不等于批量放行，不得用并行、预改、子代理或循环绕过。
- 完成后先在当前 PLAN 落盘验证结果、亲测状态和候选下一任务，再汇报并问“这项你要亲测吗？”，然后结束本轮。
- 用户明确跳过亲测并同意继续，才记为“跳过亲测”；沉默、仅说“不测”或旧的整阶段批准都不是放行。

## 1. 项目事实速览（已核实，非决策）

| 项 | 事实 | 依据 |
| --- | --- | --- |
| 迁移目标 | 用户要求：把 orca 的 Android 移动端迁移为 HarmonyOS 原生应用 | 用户 2026-12-01 指示 |
| 被迁移对象 | `../../mobile/`：Expo SDK 58 + React Native 0.88.1 + expo-router，应用版本 0.0.72，Android 包名 `dev.orca.app` | `mobile/package.json`、`mobile/app.json` |
| 规模 | `mobile/app` + `mobile/src` 非测试 TS/TSX 约 3242 个文件、约 38.2 万行；`app/` 55 个路由文件（含 15 个 `.web.tsx`） | 2026-12-01 本地统计 |
| 服务端 | 不新建后端。手机连接已有 Orca 桌面 / Remote Orca Server 的运行时 RPC（直连默认端口 6768）或 Orca Relay；推送经 Orca 云网关 | `mobile/README.md`、`docs/site/content/docs/mobile.mdx` |
| 当前鸿蒙工程 | DevEco 空模板：`com.example.ocraharmony`、targetSdk/compatibleSdk `26.0.0`、仅 `entry` 模块、`phone`、`Index.ets` 为 Hello World、无签名配置 | `AppScope/app.json5`、`build-profile.json5`、`entry/src/main/module.json5` |
| 版本控制 | 本目录 2026-12-02 已 `git init`（分支 `main`），远端 `origin` 为 `https://github.com/lhmile489-design/ocra-harmony.git`（私有仓库）；`E:\WebApp\orca-main` 不是 Git 仓库；`harmony/spikes/` 在仓库之外 | 用户 2026-12-02 指示“推送到这个仓库”；2026-12-06 确认私有 |
| CI / CD | 已接入 GitHub Actions CI（[.github/workflows/ci.yml](.github/workflows/ci.yml)）：云端 `ubuntu-latest` 跑令牌与卫生检查 + 本机 Windows 自托管 Runner（标签 `harmonyos`）跑 `ohpm`、本地单测与未签名 HAP 构建（2026-12-06 Run `#47629998646` 通过）；CD 自动签名发布待 M6 接入 | 用户 2026-12-06 确认采用方案 A、先接 CI |

详细背景见 [PRODUCT.md](PRODUCT.md) 与 [docs/技术设计.md](docs/技术设计.md)。

## 2. 首次接手：先做这些

1. 读本文件与 [WORKFLOW.md](WORKFLOW.md)，核对用户本轮目标与授权。
2. 判断文档状态是“模板 / 草案 / 已确认”，不按文件存在判断进度。
3. 被迁移的 Android 版代码在 `../../mobile/`，桌面端协议与共享契约在 `../../src/shared/`、`../../src/main/runtime/rpc/`。**只读参考**，除非用户单独授权，不修改本子项目以外的任何文件。
4. 先完成 PRODUCT / PRD 确认，再定迁移路线与技术栈（[docs/技术设计.md](docs/技术设计.md) 第 2 节），然后核对 Skills、UI、DESIGN、协议对照与端侧存储，最后进入阶段 09 规划。
5. 已知信息直接整理；事实、建议、假设、未决问题分开写。

## 3. 本项目的阶段映射

本项目是“已有产品的客户端迁移”，WORKFLOW 各阶段按下表理解，不新增第二套流程。

| WORKFLOW 阶段 | 本项目含义 | 当前状态 |
| --- | --- | --- |
| 01 最小工作规则 | 本文件与 README | 已建立，待确认 |
| 02 产品与 PRD | 鸿蒙版定位、首期功能范围（以 Android 现有能力为参照清单） | 首期范围已定（D-002），其余为草案 |
| 03 技术栈 | 迁移路线及 ArkTS 依赖选型 | 路线已定为 C 混合（D-001）；具体库待风险验证后选定 |
| 04 Skills | `.claude/skills/` 已放 26 个目录，需按选定路线审核 | 文件在场，未审核 |
| 05–06 UI 与 DESIGN | 以 Android 版为参照，HDS 组件 + 沉浸光感；DESIGN.md 先行定令牌与准则，设计稿由另一 agent 绘制 | DESIGN.md v0.1 已定；批次 1 设计稿 2026-12-02 审核通过，令牌缺口已补入 |
| 07 技术方案 | 连接、加密、终端渲染、推送、WebView 壳等关键链路与风险验证 | RV-01（R-01/02/03/07）已验收；M0 范围细化排为 M0-01 |
| 08 接口与数据 | [docs/API.md](docs/API.md) 改为“既有协议契约对照”；[docs/数据库设计.md](docs/数据库设计.md) 改为“端侧存储设计”；不设计新后端 | M0 范围排为 M0-02，后续切片随里程碑首项细化 |
| 09 规划 | 全里程碑路线与 M0 详细计划 | v0.1 已同意推进（2026-12-02） |
| 10–13 | DevEco 基础工程、首个真实闭环、按切片迁移、AppGallery 或其他分发 | 未开始 |

## 4. 文档索引与权威来源

| 来源 | 负责的信息 | 何时阅读或完善 |
| --- | --- | --- |
| [README.md](README.md) | 简介、上手、实际命令入口 | 首次接手；工程验证后补命令 |
| [PRODUCT.md](PRODUCT.md) | 鸿蒙版定位、用户、价值、概念、边界 | 产品梳理；方向变化时 |
| [WORKFLOW.md](WORKFLOW.md) | 通用 13 阶段流程、完成标准、TDD、调试与审查 | 首次接手、阶段切换、验收 |
| [DESIGN.md](DESIGN.md) | 全局 UI 准则、令牌、组件映射、设计稿交付要求与约束力 | 出设计稿与前端实现前阅读 |
| [docs/design/](docs/design/README.md) | 已审核设计稿（批次 1：B1-01 至 B1-22）、规格标注、审稿台 | 实现任何页面前阅读对应稿 |
| [docs/PRD.md](docs/PRD.md) | 首期范围、规则、状态与验收 | 需求梳理及实施前 |
| [docs/技术设计.md](docs/技术设计.md) | 迁移路线、选型、架构、风险、质量门禁 | 选型后细化 |
| [docs/API.md](docs/API.md) | 与桌面 / Relay / 推送网关的既有协议对照 | 实施对应能力前 |
| [docs/数据库设计.md](docs/数据库设计.md) | 端侧持久化、凭据保管、缓存设计 | 与协议对照协同 |
| [docs/PLAN-ROADMAP.md](docs/PLAN-ROADMAP.md) | 全里程碑与编号任务路线、当前计划入口 | M0 开工前完成并获确认 |
| [docs/plans/PLAN-M0.md](docs/plans/PLAN-M0.md) | 当期任务、验证、亲测与放行记录 | 对应里程碑开工前细化 |
| `docs/reviews/`（按需） | 独立审查报告 | 有独立报告才建 |
| [docs/decisions.md](docs/decisions.md) | 重要取舍的背景与原因 | 有重要选择时 |
| [docs/发布清单.md](docs/发布清单.md) | 签名、上架、回退与冒烟验证 | 基础工程阶段起准备 |
| [.github/workflows/ci.yml](.github/workflows/ci.yml) | GitHub Actions CI 流水线（云端检查 + 自托管 Runner 构建/单测） | 改动门禁、资源、测试或构建命令时同步核对 |

外部参照（只读）：

| 参照 | 用途 |
| --- | --- |
| `../../mobile/` | Android 版行为、页面与交互的事实来源 |
| `../../mobile/README.md` | 配对、协议版本兼容、Mock Server、发布流程说明 |
| `../../docs/site/content/docs/mobile.mdx` | 面向用户的移动端功能说明 |
| `../../src/shared/` | 移动端与桌面共用的协议、加密、契约代码 |
| `../../src/main/runtime/rpc/server/runtime-rpc-mobile-method-routing.ts` | 桌面允许手机调用的 RPC 方法表 |
| `../../docs/STYLEGUIDE.md`、`../../mobile/src/theme/` | 视觉参照 |
| `../../AGENTS.md` | orca 主仓规则；仅在用户授权改动主仓代码时适用 |

冲突先澄清，不按日期、篇幅或现有代码自行裁决。Android 版代码是“现状证据”，不自动等于鸿蒙版需求。

## 5. 工作边界

- 未获准实施前，不生成业务工程代码、不新增 ohpm 依赖、不改 `AppScope`、`build-profile.json5`、`module.json5` 等工程配置。
- 不修改 `../../mobile/`、`../../src/` 等 orca 主仓文件；若迁移需要桌面端或共享契约改动（例如推送平台、客户端能力声明），先在 PRD / 技术设计中提出，获准后另行执行。
- 不访问或改动 Orca 生产服务（Relay、登录、推送网关）；联调优先使用 `../../mobile/scripts/mock-server.ts` 或用户自己的桌面实例。
- 探索性验证脚本不代表业务获准实施。
- 页面开发严格按已审核设计稿（`docs/design/`，批次 1 于 2026-12-02 审核通过）：布局、文案、组件、尺寸与各状态以稿为准，不自行增删或“优化”；颜色与尺寸只引用令牌；偏差先报告并经用户批准；验收含逐状态截图与设计稿比对。完整规则见 [DESIGN.md](DESIGN.md) 第 10.3 节。

## 6. Skills 准备与使用

- 先看本项目 `.claude/skills/`；缺少时再查 `E:\Agent-skills\AGENT_GUIDE.md`。文件在场不等于运行时会被调用。
- 迁移路线确认后，按路线筛选和补齐，记录来源与版本；不复制整库、不全局安装。
- 只借鉴技能方法，不照搬其自带的路径、提交、自动开工或批量执行流程。

| 技能名称 | 适用任务 | 项目内位置 | 来源或版本 | 准备状态 |
| --- | --- | --- | --- | --- |
| arkts-grammar-standards、arkts-compilation-pitfalls、arkts-error-fixes、arkts-runtime-fix | ArkTS 编写、编译错误、运行时崩溃 | `.claude/skills/` | 来源待核实 | M0 将使用，未审核 |
| harmonyos-development、harmonyos-arkts-engineering、deveco-create-project | 工程结构、构建、DevEco 工程 | `.claude/skills/` | 来源待核实 | M0 将使用，未审核 |
| arkui-knowledge、harmonyos-arkui-app-architecture、harmonyos-page-architecture、harmonyos-animation-gesture、harmonyos-immersive-light、harmonyos-sharekit-and-ui-polish | 页面架构、组件、动效、沉浸光感 | `.claude/skills/` | 来源待核实 | 文件在场，未审核 |
| harmonyos-arkweb-h5 | ArkWeb 承载 Web 页面、JS 桥（若选含 WebView 的路线） | `.claude/skills/` | 来源待核实 | 文件在场，未审核 |
| harmonyos-security-crypto | 端到端加密、凭据保管 | `.claude/skills/` | 来源待核实 | M0 将使用，未审核 |
| harmonyos-location-and-push | Push Kit 推送 | `.claude/skills/` | 来源待核实 | 文件在场，未审核 |
| harmonyos-media-image、harmonyos-markdown-contextmenu、harmonyos-gestures-share、harmonyos-video-playback | 图片附件、Markdown、分享、媒体 | `.claude/skills/` | 来源待核实 | 文件在场，未审核 |
| harmonyos-cross-device、harmonyos-device-sensor、harmonyos-form-and-shortcut、harmonyos-huawei-capabilities、harmonyos-knock-share、harmonyos-smart-reach | 多设备、传感器、卡片、华为特有能力 | `.claude/skills/` | 来源待核实 | 文件在场，可能超出首期范围 |
| harmonyos-dev-guide | 开发指南资料（132 个文件） | `.claude/skills/harmonyos-dev-guide/` | 来源待核实 | **缺少 SKILL.md，不能作为技能加载**，仅可作参考资料 |

## 7. 变更、协作与安全

- 需求、UI、技术、协议或存储变化时，更新对应权威文档及受影响代码与测试。
- 重要取舍按需记 [docs/decisions.md](docs/decisions.md)，同时回写正文；提议与已采纳分开。
- 不擅自提交、推送、建分支或 worktree，不执行破坏性命令，不操作生产数据。
- 配对码、设备令牌、服务器公钥、签名证书与密码不得写进文档、代码示例、日志或测试数据。
- 文本使用 UTF-8 无 BOM；ArkTS 代码遵循项目已选定的风格与 `code-linter.json5`。

## 8. 命令、CI/CD 与验证

- 实际命令只在 [README.md](README.md) 第 6 节维护；未验证的命令明确标注。
- 构建成功不能替代业务验收；截图不能替代真实连接、加密和持久化验证。
- 质量门禁的标准与例外只在 [docs/技术设计.md](docs/技术设计.md) 第 10 节维护，不自行降阈值、跳测试、削弱断言或加屏蔽注释。
- 行为代码默认测试先行；文档、配置、纯视觉和原型按计划说明适用验证。修 bug 先复现再修复，连续三次失败暂停并报告。
- 每项完成、阻塞或切换会话前，把批准基线、任务状态、验证、亲测结论和下一任务放行状态写入当前 PLAN。

### CI / CD 约束

- **CI 阻断与不可弱化**：推送 `main` 或向 `main` 提 PR 必须通过 [.github/workflows/ci.yml](.github/workflows/ci.yml) 的全部 Job（`lint-and-hygiene` 与 `harmony-test-and-build`）。禁止用 `continue-on-error`、删除校验步骤或修改断言脚本绕过失败。
- **CI 与本地门禁同源**：CI 命令必须与 [README.md](README.md) 第 6 节、[docs/技术设计.md](docs/技术设计.md) 第 10 节一致（特别是 `hvigorw test` 必须搭配 `node tools/assert-test-result.mjs` 判定通过；增改质量门禁须同步更新文档与工作流）。
- **自托管 Runner 安全边界**：`harmony-test-and-build` 运行在私有仓库的 Windows 自托管 Runner（标签 `self-hosted, windows, harmonyos`）。Runner 注册 token、凭据与本机路径差异不得写入仓库；若仓库改为公开，必须先停用对外部 PR 自动调度自托管 Runner。
- **CD 与自动发布红线（M6 接入时强制遵守）**：CI 已接入；M6-03 新增 [.github/workflows/release.yml](.github/workflows/release.yml) 受控签名构建（受保护 `v*` Tag 或手动 `workflow_dispatch` + `release` environment 审批；Secrets 注入；`if: always()` 清理临时证书；**不自动上传 AGC**），自动发布 CD 仍未启用。后续接入自动发布 CD 时：① 签名证书（`.p12`/`.cer`/`.p7b`）与密码只存 GitHub Secrets，运行时解码到临时目录并在 `if: always()` 中清理，严禁入库或输出到日志；② 正式包分发/AGC 上架只允许通过受保护版本 Tag 或手动 `workflow_dispatch` + 人工审批触发，禁止普通 `push` 自动发布；③ 发布前须逐项核对 [docs/发布清单.md](docs/发布清单.md)。
- **CI 不替代设备验收**：CI 仅覆盖设计令牌、多语言/编码卫生、本地单测与未签名 HAP 编译，不替代模拟器/真机安装、真实桌面或 Relay 联调、设计稿逐状态截图比对与用户亲测。

## 9. 交付格式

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

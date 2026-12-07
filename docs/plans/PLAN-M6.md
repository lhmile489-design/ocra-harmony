# M6 实施计划：发布准备、全量回归与分发（收口里程碑）

> 状态：**v0.3，2026-12-07 更新；M0–M5 已全部完成（基线提交 `188efe4`）；M6-01 已验收；M6-02 已完成常规基线（真实桌面/B1-14 真机转后续复测）；M6-03 已完成发布准备与签名产物（提交 `c7e1ab0`，CI Run `#47745849909` 通过），现按 [decisions.md](../decisions.md) `D-009` 暂停（功能优先），M6 未签收，AGC 上传与发布收口待 M7 完成后恢复；所有发布准备与签名产物完整保留。**
> 负责人：用户（审阅与放行、真机/真实桌面提供）；主会话 agent（编写提示词、复核交付）；外部执行 agent（按提示词执行）。
> 全项目路线：[PLAN-ROADMAP.md](../PLAN-ROADMAP.md)。本文件只细化 M6，不另抄总路线。
> 被迁移代码 `../../mobile/`、orca 主仓与 `../spikes/` 只读；本目录为 Git 仓库。

## 0. 与路线图的核对

沿用 [PLAN-ROADMAP.md](../PLAN-ROADMAP.md) 第 2 节既有编号（`M6-01` 至 `M6-03`），不改动编号：

- `M6-01`：发布配置与合规收口（包名、版本号/`buildVersion`、图标、签名、`BuildProfile.DEBUG` 探针隔离、`backup_config`/`network_config` 复核、3+1 实际权限与隐私声明、协议拦截更新渠道）
- `M6-02`：全量回归（集中消化 M0–M5 遗留复测与设备 hypium）、IDE Code Linter 基线核查、DESIGN 第 11 节四条件与专项视觉验收、设备/真机冒烟
- `M6-03`：按选定渠道（AGC 邀测/内测签名 `.app`/`.hap`）分发、受控 CD 流水线（`.github/workflows/release.yml`）、[发布清单.md](../发布清单.md) 全部条目闭环与回退准备

M6 **不再新增业务功能**；若回归中发现阻断级缺陷，单独记录并修复复验后再进入分发。

## 1. 目标、范围与授权

- **目标**：把当前可编译、单测全绿的未签名模板工程收口为**正式品牌（`Orca`，沿用已申请 AGC 证书绑定的 `com.example.ocraharmony`）、双轨签名（AGC Release + 本地 Debug）、Release 无调试入口泄漏、合规清晰、经过全量回归与视觉验收**的可分发首期版本，并完成 [发布清单.md](../发布清单.md) 闭环与回退准备。
- **范围**：
  - 应用身份与工程发布配置：`AppScope/app.json5`（`bundleName: "com.example.ocraharmony"` 与已申请 `.p7b` 一致、`vendor: "orca"`、`versionCode: 1000000`、`versionName: "1.0.0"`、`buildVersion: "1"`、`icon: "$media:layered_image"`、`label` 为 `Orca`）、`AppScope/resources/base/media/`（基于 Android `assets/icon.png` 重做 Orca 分层图标）、`build-profile.json5`（接入外部密钥 `E:\WebApp\orca-harmony-keys\` 的 Release 签名与本地 Debug 调试签名，凭据严禁入库）、`entry/src/main/module.json5`（3 项静态权限最小化核对）、`backup_config.json`（改 `allowToBackupRestore: false`）与 `network_config.json` 复核。
  - Release 调试隔离：使用 `BuildProfile.DEBUG` 在 Release 构建中隐藏设置页长按进 `DevToolsPage` 的入口，且不暴露 7 个探针路由；保留源文件供 Debug 调试。
  - 合规与发布文档：按实际 3 项静态权限 + 1 项运行时通知授权编写权限用途与隐私声明；明示首期能力边界（前台状态提醒与本地通知，不含后台云推送，对齐 D-007）；协议不兼容拦截页（B1-22）更新渠道文案对齐 AGC 分发口径。
  - 质量与视觉收口：以 Debug 调试签名跑通 `hvigorw onDeviceTest`（`CryptoDevice` / `StorageDevice` / `TransportDevice`）、DevEco IDE 全量 `G-LINT`、M1–M5 累计遗留项逐项回归、[DESIGN.md](../../DESIGN.md) 第 11 节全页面四条件 + 专项抽样视觉验收、模拟器+真实桌面（及可用真机）冒烟。
  - 分发与回退：以 AGC Release 证书产出正式签名 `.app`/`.hap`、落地受控 CD 流水线 `.github/workflows/release.yml`（Secrets 托管签名）、完成 [发布清单.md](../发布清单.md) 逐项填报与回退预案。
- **不包含**：
  - P1 / P2 功能（HM-F06 至 HM-F14：Chat UI、语音、源码管理、文件、新建工作区、账号用量、Quick Commands、浏览器、Bots/任务/自动化）。
  - 后台远程云推送（M5-03，已按 R-05 / D-007 留待网关支持鸿蒙后另行排期）。
  - 移动 Web 页面包（R-04，按 D-001 首期不接入）与多设备形态（当前仅 `phone`）。
  - 华为应用市场 AppGallery 公开商店上架提审（首期按 D-008 选定 AGC 邀测 / 内部测试分发；公开上架所需的增量交付物在 §6.2 显式留档备查，不阻塞首期）。
- **前置依赖与授权状态**：
  - 已完成前置：M0–M5 全部验收。CI 基线说明：M5 代码提交 `ad96b2a` 因工作流并发取消规则（`concurrency: cancel-in-progress: true`）被紧随推送的文档基线提交 `188efe4` 自动取消；**包含全部 M5 代码与文档的 `188efe4` 已通过完整 CI（Run `#47638536661`，耗时 2m8s，本地单测 170/170、G-BUILD exit 0、G-HYGIENE 352 键一致）**。
  - 已完成拍板：第 7 节全部发布决策已按用户 2026-12-06 授权拍板并记入 [decisions.md](../decisions.md) `D-008`（用户可随时推翻）。
  - **放行状态**：M6-01 已验收；M6-02 已完成常规基线（真实桌面/B1-14 真机列为后续复测）；**M6-03 已按 D-009 暂停（功能优先）且 M6 未签收**——AGC 上传、覆盖升级、真实桌面/B1-14 真机复测与发布签收全部挂起，既有发布准备与签名产物保留，下一阶段转入 [PLAN-M7.md](PLAN-M7.md)。

## 2. 前置资料与现状

| 资料 | 路径与版本 | 本里程碑用途 |
| --- | --- | --- |
| 发布清单 | [发布清单.md](../发布清单.md)（含第 7 节 HarmonyOS 专项） | M6-03 最终发布门禁逐项核对与结果记录 |
| 设计规范与设计稿 | [DESIGN.md](../../DESIGN.md) 第 10.3/11 节、[design/README.md](../design/README.md) 第 3/4/5 节 | 四条件视觉验收、专项抽样清单、设计问题 5（品牌/渠道）、已批准偏差核对 |
| 规则与门禁 | [CLAUDE.md](../../CLAUDE.md) 第 8 节、[技术设计.md](../技术设计.md) 第 5/10 节 | CI/CD 红线、G-BUILD / G-LINT / G-TEST / G-HYGIENE / G-CI 标准与例外 |
| 存储与安全 | [数据库设计.md](../数据库设计.md) 第 5/6 节、[decisions.md](../decisions.md) D-001 至 D-008 | 凭据备份复核、明文 `ws://` 声明、本地报告（D-005）、Relay 分储（D-006）、无云推送边界（D-007）、M6 发布决策（D-008） |
| 前序验收与遗留账本 | [PLAN-M0.md](PLAN-M0.md) 至 [PLAN-M5.md](PLAN-M5.md) | 汇总各里程碑“已接受遗留项”，作为 M6-02 回归清单输入 |
| CI 流水线与命令 | [.github/workflows/ci.yml](../../.github/workflows/ci.yml)、[README.md](../../README.md) 第 6/7 节 | 自动化门禁、Release 构建命令与自托管 Runner 基线 |

已核实的工程与遗留现状（2026-12-06，基于提交 `188efe4`）：

| 事实 | 依据 | 对 M6 的影响 |
| --- | --- | --- |
| **应用身份与图标仍为 DevEco 模板值，且 AGC 发布证书已申请**：`AppScope/app.json5` 为 `bundleName: "com.example.ocraharmony"`、`vendor: "example"`、`versionCode: 1000000`、`versionName: "1.0.0"`、`buildVersion: "1"`、`app_name: "ocraHarmony"`；用户已申请的 `ocra-prodRelease.p7b` 绑定 `com.example.ocraharmony`（`release` + `app_gallery`，有效期 2026-12-06 至 2029-12-06），已安全移至仓库外 `E:\WebApp\orca-harmony-keys\`；`AppScope` 现有分层图标仍为模板图 | `AppScope/app.json5:1-11`、`E:\WebApp\orca-harmony-keys\ocra-prodRelease.p7b`、`AppScope/resources/base/media/*` | M6-01 按修订后 D-008 沿用 `com.example.ocraharmony` 避免重申证书，仅改 `vendor: "orca"`、显示名 `Orca` 与基于 `../../mobile/assets/icon.png` 重做的 Orca 分层图标；同时另配 Debug 调试签名供 `hdc install` 与 `onDeviceTest` 使用 |
| **签名与 Release 构建尚未接入**：`build-profile.json5` 中 `signingConfigs: []` 为空；`buildModeSet` 已含 `debug` / `release`，但现有 CI（`.github/workflows/ci.yml`）仅默认构建 debug 未签名 HAP；设备 hypium（`onDeviceTest`）阻塞于签名 | `build-profile.json5:3-26`、[ci.yml](../../.github/workflows/ci.yml) | M6-01 补齐本地签名配置方式（证书与密码严禁入库）、实测 `-p buildMode=release` 构建并解锁 M6-02 `hvigorw onDeviceTest` |
| **构建产物已生成 `BuildProfile.ets`**：`entry/build/default/generated/profile/default/BuildProfile.ets` 导出 `DEBUG`、`BUILD_MODE_NAME`、`VERSION_CODE`、`VERSION_NAME`、`BUILD_VERSION`、`BUNDLE_NAME` | `entry/build/default/generated/profile/default/BuildProfile.ets:1-27` | M6-01 验证编译期 import 路径后，用 `BuildProfile.DEBUG` 精确守卫 `SettingsPage` 隐藏入口与 `HomeFrame` 7 个探针路由 |
| **7 个开发探针页与 Mock 夹具在主 HAP 中**：`DevToolsPage`、`ProbePage`、`CryptoProbePage`、`StorageProbePage`、`TransportProbePage`、`RelayProbePage`、`TerminalProbePage` 及 `MockServerFixture.ets` | `entry/src/main/ets/pages/`、`features/settings/SettingsPage.ets` | 按 D-008：Release 构建通过 `BuildProfile.DEBUG` 做到运行时不可进入、无入口暴露；保留源文件供 Debug 联调，不物理删除 |
| **实际权限为“3 静态 + 1 运行时”**：`module.json5` 仅声明 `INTERNET`、`GET_NETWORK_INFO`、`CAMERA`（含 `reason` 与 `when: inuse`）；通知走运行时 `NotificationKit` 授权，无 manifest 权限、无麦克风/相册/后台保活权限 | `entry/src/main/module.json5:13-30` | M6-01 隐私声明与 [发布清单.md](../发布清单.md) 严格按实际 3+1 口径逐项对应，纠正发布清单模板中泛写的麦克风/相册字样 |
| **备份与明文配置现状**：`network_config.json` 配置 `cleartextTrafficPermitted: true`（局域网 `ws://` 直连，内层全 E2EE）；`backup_config.json` 当前为 `allowToBackupRestore: true` | `entry/src/main/resources/base/profile/network_config.json`、`backup_config.json` | M6-01 按 D-008 将 `allowToBackupRestore` 改为 `false`（对齐 Android），复核 Asset 卸载清除与备份说明，并编写 `ws://` E2EE 安全说明 |
| **协议拦截页更新按钮**：`ProtocolBlockPage.ets`“前往更新”已按 AGC 渠道更新文案 | `features/hosts/ProtocolBlockPage.ets`、`resources/*/element/string.json`（`m3_059`/`m3_061`） | M6-01 按 D-008 统一为 AGC 测试渠道文案，消除“M6 提供”占位话术；M6-03 拿到正式邀测/应用详情链接后再补 `openLink` 跳转 |
| **G-LINT 仅 IDE 可用**：`codelinter` CLI 实测扫描 0 文件，尚未在 DevEco Studio 运行全量扫描 | [技术设计.md](../技术设计.md) 第 10 节、`code-linter.json5` | M6-02 在 DevEco Studio 内人工跑全工程 Code Linter，确认 `@security/*` 零错误并归档记录 |

## 3. 任务清单

| 编号 | 目标与范围 | 前置 | 交付物 | 验收要点 | 状态 |
| --- | --- | --- | --- | --- | --- |
| M6-01 | 发布配置、双轨签名、Release 隔离与合规收口：按修订后 D-008 保持 `bundleName: "com.example.ocraharmony"`（对齐已申请 `ocra-prodRelease.p7b`），更新 `vendor: "orca"`、中/英显示名 `Orca`、`versionName: "1.0.0"` / `versionCode: 1000000` / `buildVersion: "1"`、重做 Orca 分层图标；接入仓库外 `E:\WebApp\orca-harmony-keys\` 的 AGC Release 签名（`-p buildMode=release`，打 `.app`/`.hap`）并配套本地 Debug 调试签名（解锁 `hdc install` 与 `onDeviceTest`），证书密码绝不入库；用 `BuildProfile.DEBUG` 隔离 `SettingsPage` 长按入口与 `HomeFrame` 7 个探针路由；将 `backup_config.json` 改为 `allowToBackupRestore: false`；更新 B1-22 协议拦截页更新文案；产出 3+1 实际权限清单、隐私声明与首期发布说明 | M5 验收；D-008 修订已确认；用户明确放行 M6-01 | `AppScope/app.json5`、Orca 分层图标与 `string.json`（中/英）、`backup_config.json`、`BuildProfile.DEBUG` 隔离改动、`ProtocolBlockPage` 更新文案、`hvigorfile.ts` 外部签名动态注入、双轨签名构建命令回写 [README.md](../../README.md) 第 6 节、隐私与权限声明文档、[发布清单.md](../发布清单.md) §1/2/7 预填 | AGC Release 签名构建（`assembleHap` 与 `assembleApp` `-p buildMode=release`）成功产出正式签名包；Debug 签名包构建成功可解锁 `hdc install` 与 `onDeviceTest`；Release 包无法触发 `DevTools`/探针页，Debug 包仍可用探针；权限与隐私声明 100% 对应实际 3+1 权限；`check-ci-hygiene.mjs` 与 `git diff` 确认零证书/零密码入库；CI 全绿 | 已验收（2026-12-06 用户确认） |
| M6-02 | 全量回归、IDE Lint、四条件与专项视觉验收、设备/真机冒烟：用签名包跑通 `hvigorw onDeviceTest`（`CryptoDevice`/`StorageDevice`/`TransportDevice`）；在 DevEco Studio 运行全工程 Code Linter（`G-LINT`）；逐项核销第 4 节 M0–M5 遗留清单（含真实桌面直连+Relay、短有效期测试凭据验证 Relay 轮换、设备通知权限/本地通知/角标/WantAgent/真实通知流、66 条人工英文文案校对）；按第 6.1 节明确口径完成批次 1 全页面四条件 + 专项抽样视觉验收；在模拟器+真实桌面（以及用户若提供的真机）完成全流程冒烟 | M6-01 验收 | M6-02 全量回归与视觉验收报告、证据目录 `docs/plans/evidence/m6-02/`、设备 hypium 与 IDE Code Linter 记录、英文文案校对记录、缺陷修复与复验记录 | `onDeviceTest` 全过；IDE `G-LINT` 零阻断错误；第 4 节遗留表与第 6.1 节视觉矩阵逐项有实际结果（通过 / 修复后通过 / 用户书面接受豁免）；常规回归项通过；真实桌面/B1-14 真机后续复测 | 已完成（含后续复测） |
| M6-03 | AGC 内测分发、受控 CD 流水线与发布清单闭环：按 D-008 产出最终 AGC Release 签名 `.app`/`.hap` 及 SHA-256 校验值并按 AGC 邀测/内部测试渠道分发；落地受控 CD 流水线 `.github/workflows/release.yml`（严格遵守 [CLAUDE.md](../../CLAUDE.md) 第 8 节红线：Secrets 动态注入签名、`if: always()` 清理临时证书、仅受保护 Tag `v*` 或手动 `workflow_dispatch` 触发）；逐项填报并闭环 [发布清单.md](../发布清单.md) 第 1–7 节与回退手册；保留 AppGallery 公开上架增量清单（§6.2）供后续复用 | M6-02 验收 | 最终 AGC Release 签名 `.app`/`.hap` + SHA-256、`.github/workflows/release.yml`（及 Secrets 配置指引）、完整闭环的 [发布清单.md](../发布清单.md)、首期发布说明与回退方案、M6 结项记录 | [发布清单.md](../发布清单.md) 全部适用项有实测结论且不适用项说明原因；签名包全新安装与覆盖升级验证通过；CD 流水线符合安全红线且不泄漏凭据；回退方案清晰可执行；用户签收首期发布 | **已暂停（功能优先；准备产物保留，未签收）** |

## 4. M0–M5 遗留复测汇总（M6-02 逐项核销）

| 来源 | 遗留项 | M6-02 验收与测试方法（已定口径） |
| --- | --- | --- |
| M0 | `hvigorw onDeviceTest`（`CryptoDevice` / `StorageDevice` / `TransportDevice`） | 已完成（2026-12-06）：Mate 90 Pro 模拟器 15/15；修复测试上下文（`getCurrentTopAbility()`）与测试存储名 `orca_store_test`；证据 `docs/plans/evidence/m6-02/onDeviceTest-summary.txt` |
| M0 | `G-LINT`（DevEco IDE Code Linter，`code-linter.json5`） | 已用 DevEco Studio 26.2 CLI 对 `entry/src/main/ets`、`entry/src/ohosTest`、`entry/src/test` 全量扫描：0 defects（main 初次 1 处 `await-thenable` 已修复）；IDE 复核可选 |
| M0 | Asset 凭据备份语义复核 | M6-01 将 `backup_config.json` 改 `allowToBackupRestore: false` 并复核官方/实测边界落盘 |
| M1–M2 | 真实桌面端到端：agent 继续、终端标签增删/批量关闭、PTY 视口与字号/字体联动、长按选择复制、中文 IME 候选词组合 | 连接用户真实 Orca 桌面逐项操作并留截图/日志证据 |
| M2–M3 | 真实宿主 30 分钟持续输出与内存趋势 | 优先真实桌面复测；若受限于桌面时间窗口，须由用户书面确认维持 M3-07 Mock 验收结论 |
| M3 | 66 条人工英文文案校对；320 vp 窄屏 `Automations` 换行等微调；2 分钟后台/锁屏/Wi-Fi 切换/桌面重启；脱敏单测复核与 B1-15 至 B1-21 视觉比对 | 逐条审阅 `en_US/element/string.json` 初稿并修正；设备实测恢复场景与截图比对 |
| M4 | 真实桌面 Relay 回切探测（15 s）、直连升级 Relay、Relay resume 重启与 4401/4404/4409/4503 关闭码记录；**Relay 凭据轮换（7 天窗口）** | 回切/直连升级/resume 以真实桌面+授权 Relay 实测；**7 天轮换窗口**采用“本地单测 + 注入短有效期测试凭据（模拟距到期 ≤7 天）验证完整轮换链路”，真实 30 天线上凭据自然到期记为环境限制豁免，不为此空等 23 天 |
| M5 | 设备通知权限弹窗与系统设置返回刷新、本地通知发布/取消/角标、有声/静音槽位差异、WantAgent 冷/热启动参数透传、真实 `notifications.subscribe` 与 `getMissedSince`、降级状态边沿检测；B1-14 六态与 B1-02 步骤 2 视觉比对 | 签名包在模拟器（及可用真机）联真实桌面实测并留证据 |

## 5. 交付边界与安全红线

- **不新增无关 ohpm 依赖**；不修改 `../../mobile/`、`../../src/` 与 Orca 生产服务端。
- **凭据与签名安全红线**：`.p12`、`.p7b`、`.cer`、`.csr`、`.jks`、`.keystore`、签名密码、AGC Client Secret、真实设备令牌、真实配对码与 Runner 注册 token **严禁入 Git 仓库、文档、日志或截图**；交付前必跑 `node tools/check-ci-hygiene.mjs` 与 `git diff` 审计。
- **Release 签名与构建命令口径**：
  - 现有 CI（`.github/workflows/ci.yml`）继续负责每次 `push`/`PR` 的 Debug 单测与未签名构建（不依赖签名 Secrets）。
  - Release 签名构建命令：`& $HVIGORW assembleHap --mode module -p product=default -p buildMode=release --no-daemon` 与 `& $HVIGORW assembleApp --mode project -p product=default -p buildMode=release --no-daemon`（引用仓库外 `E:\WebApp\orca-harmony-keys\` 的 AGC 发布证书；`app_gallery` Release 包供 AGC 邀测/上架，不用于直接 `hdc install`）；设备调试安装与 `hvigorw onDeviceTest` 使用独立 Debug 调试签名。所有密码仅通过本地不入库配置或 CI Secrets 运行时注入，严禁写入受版本控制的 `build-profile.json5`。
- **CD 红线（M6-03）**：严格遵守 [CLAUDE.md](../../CLAUDE.md) 第 8 节——Secrets 注入、构建后 `if: always()` 清理临时证书、仅受保护 Tag `v*` 或手动 `workflow_dispatch` 触发，禁止普通 `push` 自动发布。
- **诚实披露范围**：发布说明与隐私声明如实说明首期能力（直连 + Relay、终端会话、设置/诊断、前台状态提醒与本地通知），明确不含后台云推送（D-007）与 P1/P2 功能，不以模拟器冒充真机通过。

## 6. 质量门禁与视觉验收口径

- 继承 [技术设计.md](../技术设计.md) 第 10 节与 [CLAUDE.md](../../CLAUDE.md) 第 8 节：`G-BUILD`、`G-TEST`、`G-HYGIENE`、`G-CI`、`G-PROTO`、`G-LINT`（IDE）。
- **M6-01**：Release 签名构建成功并全新安装启动；`G-HYGIENE` / `G-TEST` / `G-BUILD` / `G-CI` 全绿；`BuildProfile.DEBUG` 隔离在 Release/Debug 双包实测验证；零凭据入库。
- **M6-02**：`hvigorw onDeviceTest` 全过；IDE `G-LINT` 零阻断错误；完成第 6.1 节视觉矩阵与第 4 节遗留核销；完成模拟器+真实桌面（及可用真机）冒烟。
- **M6-03**：[发布清单.md](../发布清单.md) 第 1–7 节闭环；签名 `.hap` 全新安装与覆盖升级验证通过；CD 流水线安全检查通过。

### 6.1 M6-02 视觉验收矩阵与证据格式（消除口径歧义）

为对齐 [DESIGN.md](../../DESIGN.md) 第 11 节与 [design/README.md](../design/README.md) 专项抽样，M6-02 视觉验收分两层执行：

1. **全页面基础四条件（覆盖批次 1 全部 22 组：B1-01 至 B1-22）**：在基准宽 `360 vp` 下逐页检查 **① 浅色、② 深色、③ 系统字号放大、④ 支持与不支持沉浸光感（`MaterialUtil` 降级）** 四种条件的对齐、溢出、截断、可读性与状态一致性，并与已审核设计稿及已批准偏差（[design/README.md](../design/README.md) 第 3 节）核对。
2. **专项抽样并排比对（严格对齐 [design/README.md](../design/README.md) 专项校验表）**：
   - `320 vp` 窄屏防溢出：`B1-10`（主机工作区）、`B1-11`（会话页）浅/深两版；
   - 不支持沉浸光感降级专项：`B1-06`（首页框架）、`B1-03`（粘贴配对码弹层）浅/深两版；
   - 英文文案长度专项：`B1-02`（首次引导）、`B1-07`（动态 Tab 含底栏 `Automations`）、`B1-15`（设置首页）浅/深两版（辅以全量 `en_US/element/string.json` 66 条人工初稿文字校对）。
3. **证据归档规范**：所有截图统一存入 `docs/plans/evidence/m6-02/`，命名 `<页面编号>-<条件>-<语言>.jpeg`（如 `B1-11-dark-w320-zh.jpeg`），在 PLAN-M6 第 10 节附逐页验收表（页面编号、四条件结论、专项结论、已知批准偏差、截图路径）。

### 6.2 后续切换 AppGallery 上架的增量交付清单（首期不阻塞，M6-03 留档）

若后续决定从内测签名 `.hap` 升级为华为应用市场 AppGallery 正式上架，需补充以下增量项：

- AGC 正式发布证书与 `.app` 产物（`hvigorw assembleApp --mode project -p product=default -p buildMode=release --no-daemon`）；
- 公网可访问的隐私政策 URL（对齐 3 静态权限 + 运行时通知 + 局域网 `ws://` E2EE 说明）；
- AppGallery 商店素材（图标、截图、应用介绍、分级问卷）、软件著作权/ICP 备案等上架资质与审核周期；
- 将 B1-22 协议拦截页“前往更新”链接切至 AppGallery 应用详情页。

## 7. 发布决策结论（已拍板，记为 D-008）

依据用户 2026-12-06 授权（“你来补充说明以及拍板”），以下 7 项发布决策已定案并同步 [decisions.md](../decisions.md) `D-008`（用户可随时调整）：

| 编号 | 事项 | 已拍板结论（D-008） | 影响与备注 |
| --- | --- | --- | --- |
| 1 | 目标分发渠道 | **AGC 邀测 / 内部测试分发（基于已申请的 `app_gallery` Release 证书）**，产出正式签名 `.app`/`.hap`；后续补齐 §6.2 增量项即可提审 AppGallery | 直接复用已申请的 `ocra-prodRelease.p7b`；B1-22 更新文案按 AGC 分发口径 |
| 2 | 正式应用身份与版本 | `bundleName: "com.example.ocraharmony"`（与已申请 `.p7b` 绑定一致）、`vendor: "orca"`、应用名 **`Orca`**（中/英一致）、`versionName: "1.0.0"`、`versionCode: 1000000`、`buildVersion: "1"` | 零重申证书且保留测试包数据兼容；后续发版 `versionCode` 与 `buildVersion` 递增；公开上架 AppGallery 时再评估更换品牌包名 |
| 3 | 应用图标 | **基于 `../../mobile/assets/icon.png` 重做 Orca 分层图标**（替换 `AppScope/resources/base/media/background.png` 与 `foreground.png`） | 替换当前 DevEco 默认模板图标，与 `orca_splash.png` 及 Android 品牌一致 |
| 4 | 签名方式与 CD 策略 | **双轨签名（仓库外 `E:\WebApp\orca-harmony-keys\` 的 AGC Release 证书 + 本地 Debug 调试签名）+ M6-03 接入受控 GitHub Actions CD**（`.github/workflows/release.yml`，Secrets 动态注入、`if: always()` 清理临时证书、仅受保护 Tag `v*` / 手动触发） | Release 证书用于 AGC 正式打包，Debug 签名用于模拟器/真机 `hdc install` 与解锁 `onDeviceTest`；`.gitignore` 与 `check-ci-hygiene.mjs` 已加固 `/docs/key/` 守卫 |
| 5 | 7 个开发探针页与 `MockServerFixture` | **`BuildProfile.DEBUG` 条件隔离**（Release 隐藏设置长按入口且不暴露 7 个探针路由；保留源文件供 Debug 使用，不物理删除） | 兼顾正式包零调试暴露与后续 P1 开发可测性；M6-01 核实 `BuildProfile` 编译期 import 路径 |
| 6 | M6-02 是否有可用真机 | **以签名模拟器 + 真实 Orca 桌面为必选基线；真机冒烟为可升级项** | 若 M6-02 执行时用户提供真机则追加真机冒烟；若无真机，Wi-Fi↔移动切换/锁屏/相机/通知槽位真机项须显式记为“无真机条件、用户书面接受延后”，不以模拟器冒充真机 |
| 7 | `backup_config.json` 与目录名 `ocraHarmony` | **`allowToBackupRestore` 改为 `false`**（对齐 Android `allowBackup: false`）；**本地目录名 `ocraHarmony` 保持不变** | 降低备份/迁移安全面；不改目录名避免破坏既有脚本、CI 与文档路径 |

## 8. 批准记录

| 批准标识 | 内容与范围 | 依据和时间 | 限制 | 影响任务 |
| --- | --- | --- | --- | --- |
| A-M6-DECISIONS | 补充 M6 审查 1–9 项说明，并按 D-008 拍板第 7 节全部 7 项发布决策 | 用户 2026-12-06 回复“你来补充说明以及拍板” | 仅确认计划与发布决策（用户可随时推翻）；**M6-01 尚未放行**，不得修改工程配置或业务代码 | M6-01 至 M6-03（规划层） |
| A-M6-CERT-ALIGN | 迁移 AGC 证书至 `E:\WebApp\orca-harmony-keys\`、加固 `.gitignore`/`check-ci-hygiene.mjs`、按 `ocra-prodRelease.p7b`（`com.example.ocraharmony`/`release`/`app_gallery`）修订 D-008 与双轨签名策略 | 用户 2026-12-06 回复“使用你建议的即可” | **M6-01 仍待明确放行**；证书与密码严禁入库 | M6-01 至 M6-03（规划层） |
| A-M6-01-RELEASE | 放行 `M6-01` 并按计划执行 | 用户 2026-12-06 回复“已全面更新，可以执行M6的计划了” | 仅 M6-01；M6-02 / M6-03 未放行 | M6-01 |
| A-M6-02-RELEASE | 验收 M6-01 并放行 `M6-02` | 用户 2026-12-06 回复“任务已经完成 开始下一个任务” | 仅 M6-02；M6-03 未放行 | M6-02 |
| A-M6-03-RELEASE | 验收 M6-02（真实桌面/B1-14 真机转后续复测）并执行 M6-03 | 用户 2026-12-07 回复“执行下一个任务” | 仅 M6-03 准备；AGC 上传 / 对外发布需再次确认 | M6-03 |
| A-M6-03-PAUSE | 暂停 M6-03 发布验收与分发，M6 保持未签收，保留既有发布准备与签名产物，转向 M7 全量功能对等规划（D-009） | 用户 2026-12-07 指示暂停 M6-03 并编写 M7 计划 | AGC 上传、真实桌面/B1-14 真机、覆盖升级与发布签收暂不执行，待 M7 后恢复 | M6-03（暂停）、M7 |

## 9. M6-01 精确执行说明（放行后）

- **目标**：按修订后 D-008 完成全部发布配置、AGC Release 与本地 Debug 双轨签名验证、`BuildProfile.DEBUG` 调试隔离与合规收口，为 M6-02 设备 hypium 与全量回归扫清前置阻塞。
- **前置**：用户明确放行 `M6-01`；AGC Release 证书已就位（`E:\WebApp\orca-harmony-keys\`），另需确认用于调试安装与 `onDeviceTest` 的本地 Debug 签名（DevEco 自动签名或 AGC Debug Profile）。
- **产出**：
  1. 应用身份与图标：保持 `AppScope/app.json5` 的 `bundleName: "com.example.ocraharmony"`（与已申请 `.p7b` 一致），更新 `vendor: "orca"`、`versionName: "1.0.0"`、`versionCode: 1000000`、`buildVersion: "1"`、`AppScope/resources/base/element/string.json`（及 `en_US` 应用名 `Orca`），基于 `../../mobile/assets/icon.png` 重做 `AppScope/resources/base/media/background.png` 与 `foreground.png`。
  2. 双轨签名与命令：验证外部目录 `E:\WebApp\orca-harmony-keys\` 的 AGC Release 签名构建（`assembleHap` 与 `assembleApp`，`-p buildMode=release`）及本地 Debug 调试签名构建（绝不把证书/密码写入受版本控制文件），在 [README.md](../../README.md) 第 6 节登记 `HM-BUILD-RELEASE` 与签名校验步骤。
  3. 调试隔离：核实 `BuildProfile` import 路径，在 `SettingsPage.ets` 与 `HomeFrame.ets` 用 `BuildProfile.DEBUG` 隔离长按入口与 7 个探针路由；实测 Debug 包可进入、Release 包不可进入。
  4. 合规与文案：将 `entry/src/main/resources/base/profile/backup_config.json` 改为 `allowToBackupRestore: false`；核对 `module.json5` 3 项静态权限 + 1 项运行时通知授权；更新 `ProtocolBlockPage.ets` AGC 分发更新文案；产出首期权限用途与隐私声明文档、发布说明（明示 D-007 无后台云推送与 `ws://` E2EE）。
  5. 门禁验证：`HM-TOKENS`、`HM-HYGIENE`（确认零证书/密码跟踪）、`HM-TEST`（170+ 用例全过）、AGC Release 签名打包与 Debug 签名包安装启动均通过。
- **完成条件**：上述产出与证据回写本文件第 10/11 节，交用户确认后再考虑放行 `M6-02`。

## 10. 审查、质量门禁与异常记录

| 任务 | 产物与范围 | 自查 / 独立审查 | 发现与严重性 | 修复与证据 | 轮次 | 用户需确认 | 状态 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| M6-01 | 完整交付：应用身份/图标、`backup_config`、`BuildProfile.DEBUG` 隔离、B1-22 AGC 文案、清理 `docs/key/` 残留、隐私与发布文档、`hvigorfile.ts` 外部双轨签名注入（Debug 签名 HAP + AGC Release 签名 HAP/APP） | 自查（双轨签名构建、未签名 CI 回归、170/170 单测、令牌、卫生与零秘密核查） | 无阻断；Debug 签名包设备安装、图标遮罩与 `onDeviceTest` 留 M6-02 在连机/模拟器下实跑 | Debug signed HAP (5.13 MB)、Release signed HAP (3.53 MB)、Release signed APP (1.96 MB) 均构建通过；`build-profile.json5` 零密码 | 3 | 审阅并确认验收 M6-01，决定是否放行 M6-02 | 已验收 |
| M6-02 | 进行中：G-LINT 0 defects；`onDeviceTest` 15/15；签名包安装启动；视觉覆盖 21 页；3 项视觉问题已修复；字号跟随系统已补；320 vp 已覆盖 B1-10/B1-11；B1-01 设计稿资源级比对通过；中英文里程碑占位已清理；66 条英文语义校对完成（5 处术语修正）；B1-14 正常态转真机补测 | 自查 | lint 1、Preferences 上下文 1、视觉 3 已修复；Debug 视觉入口已加；320 容器已恢复；占位与英文术语已修 | 证据 `docs/plans/evidence/m6-02/`；详见 [visual-report.md](../plans/evidence/m6-02/visual-report.md) | 11 | 待真实桌面、B1-14 真机 | 已完成（含后续复测） |
| M6-03 | 已暂停（产物保留）：release.yml、最终 AGC Release 签名 HAP/APP（SHA 记录）、发布清单预填、回退方案 | 自查（本地签名构建、YAML / 卫生检查） | 无阻断；AGC 上传 / 覆盖升级 / 真实桌面 / B1-14 均按 D-009 暂缓未闭环 | HAP 3,541,709 B / APP 1,966,537 B；SHA 见 [首期发布说明](../首期发布说明.md)；`release.yml` 已写入；提交 `c046628`/`c7e1ab0` CI 全绿 | 1 | M6 未签收；待 M7 完成后再决定恢复收口与 AGC 上传 | **已暂停（未签收，产物保留）** |

## 11. 恢复入口与账本

### 下次会话先读

- 当前里程碑：**M6 已按 `D-009` 暂停（功能优先）且未签收**，已切换至 **M7（计划已确认）**（[PLAN-M7.md](PLAN-M7.md) v0.2，`M7-01` 未放行）。
- M6 保留现状：M6-01 已验收；M6-02 已完成常规基线（G-LINT 0 defects、`onDeviceTest` 15/15、视觉 21 页 + 320/字号/英文校对）；M6-03 已完成受控 `.github/workflows/release.yml`、最终 AGC Release 签名 HAP/APP + SHA-256、发布清单预填与回退方案（基线提交 `c046628` 与 `c7e1ab0` 已推送，CI 全绿）。
- 暂缓项（待 M7 完成后恢复 M6-03 时闭环）：GitHub Secrets 与 `release` environment 配置、AGC 上传 `.app` 与覆盖升级验证、真实桌面直连/Relay/通知流与 B1-14 真机复测、最终发布签收。
- 下一步恢复入口：请阅读 [PLAN-M7.md](PLAN-M7.md) 第 8、9、11 节。

| 时间 | 任务与状态变化 | 文件 / 交接产物 | 验证与证据 | 亲测状态与用户反馈 | 候选下一任务 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-06 | 建立 PLAN-M6 v0.1 草案；待确认 | 本文件；[PLAN-ROADMAP.md](../PLAN-ROADMAP.md)、[CLAUDE.md](../../CLAUDE.md) | 依据 M0–M5 遗留清单、工程配置、DESIGN §11、发布清单与 CI 基线 `188efe4` 核实 | — | M6-01（未放行） |
| 2026-12-06 | 补充审查 1–9 项说明并按用户授权拍板 D-008（v0.2） | 本文件；[decisions.md](../decisions.md) `D-008`、[PLAN-ROADMAP.md](../PLAN-ROADMAP.md)、[CLAUDE.md](../../CLAUDE.md) | 用户回复“你来补充说明以及拍板”；核实 `AppScope` 模板图标、`BuildProfile.ets`、`ad96b2a`/`188efe4` CI 状态 | 待用户审阅并放行 M6-01 | M6-01（未放行） |
| 2026-12-06 | 迁移 AGC 发布证书至仓库外 `E:\WebApp\orca-harmony-keys\`，加固 `.gitignore`/`check-ci-hygiene.mjs`，修订 D-008 与 PLAN-M6（v0.3） | 本文件；[decisions.md](../decisions.md) `D-008`、[PLAN-ROADMAP.md](../PLAN-ROADMAP.md)、`.gitignore`、`tools/check-ci-hygiene.mjs` | 核实 `ocra-prodRelease.p7b` 为 `com.example.ocraharmony`/`release`/`app_gallery`；9 个密钥文件 SHA256 无损迁移；用户回复“使用你建议的即可” | 等待用户明确放行 M6-01 | M6-01（未放行） |
| 2026-12-06 | M6-01 放行并部分完成：应用身份/图标、`backup_config`、`BuildProfile.DEBUG` 隔离、隐私与发布文档、Release 未签名构建 | `AppScope/app.json5`、`AppScope` 图标与 `string.json`、`backup_config.json`、`SettingsPage.ets`/`HomeFrame.ets`、[隐私与权限声明.md](../隐私与权限声明.md)、[首期发布说明.md](../首期发布说明.md)、[发布清单.md](../发布清单.md)、[README.md](../../README.md) | 本地单测 170/170；Debug/Release 未签名构建 exit 0，Release `DEBUG=false`；HM-TOKENS / HM-HYGIENE 通过 | 待用户提供签名材料与分发口径；未亲测 | M6-01 续（签名/B1-22） |
| 2026-12-06 | 按用户授权裁决 M6-01 全部 6 项问题并收尾非凭据项：统一 AGC 口径、更新 B1-22 中英 AGC 文案、清除 `docs/key/` 残留副本、保留 `EntryBackupAbility`、图标遮罩并入 M6-02 | 本文件、`entry/src/main/resources/{base,en_US}/element/string.json` | 清除 `docs/key/` 前已逐字节 SHA-256 核对 `E:\WebApp\orca-harmony-keys\`（9 文件完好）；全量门禁复跑见当轮记录 | 仅剩签名口令与 Debug 自动签名需用户本人操作 | M6-01 签名收尾 / M6-02（未放行） |
| 2026-12-06 | M6-01 双轨外部签名闭环完成：新增 `hvigorfile.ts` 按环境变量读取仓库外加密配置 `signing.local.json`，实测 Debug 签名 HAP + AGC Release 签名 HAP/APP 全部通过，回写 README | `hvigorfile.ts`、[README.md](../../README.md)、本文件 | Debug signed HAP 5,132,545 B；Release signed HAP 3,534,066 B；Release signed APP 1,964,091 B；默认未签名 CI 回归 + 170/170 单测 + 卫生/零密码核查通过 | 待用户验收 M6-01 | M6-02（未放行） |
| 2026-12-06 | 用户确认 M6-01 完成并放行 M6-02；开始 M6-02 设备/视觉回归准备 | 本文件 | `hdc list targets` 当前无可用设备；M6-02 需先启动模拟器/连接真机 | 用户已确认 M6-01；M6-02 未亲测 | M6-02 进行中 |
| 2026-12-06 | M6-02 G-LINT 完成：DevEco 26.2 CLI 全量扫描 main / ohosTest / test | `entry/src/main/ets/features/pairing/RelayPairingRecovery.ets`、`docs/plans/evidence/m6-02/`、[README.md](../../README.md) | main 初次 1 处 `@typescript-eslint/await-thenable` 已修复；复扫 0 defects；Debug/Release 构建 exit 0、170/170 单测通过 | 未亲测 | M6-02 续（设备/视觉） |
| 2026-12-06 | M6-02 设备前置阻塞：模拟器许可未接受 | 本文件 | 26.1 / 26.2 `Emulator.exe -license` 均提示 2 份许可协议；`hdc list targets` 无设备；真实 Orca 桌面 6768 已监听 | 待用户接受许可或连接真机 | M6-02 续 |
| 2026-12-06 | 模拟器许可接受后仍无法启动；定位为内存不足 | 本文件 | `Emulator.exe -license accept` 返回“All licenses have been automatically accepted”；`-start` 仍报 `Unable to start the emulator`；空闲内存 3.4GB / 实例 4096MB / DevEco Studio 3.9GB；`hdc list targets` 无设备 | 待用户关闭 IDE、同意降 RAM 或连接真机 | M6-02 续 |
| 2026-12-06 | M6-02 设备链路打通：`-hvd` 启动模拟器，签名 Debug HAP 安装启动；`onDeviceTest` 15/15 | `entry/src/main/ets/core/store/PreferencesKeyValueStore.ets`、`entry/src/ohosTest/ets/test/StorageDevice.test.ets`、`TransportDevice.test.ets`、`docs/plans/evidence/m6-02/`、[README.md](../../README.md) | 模拟器 `127.0.0.1:5555 TCP`；安装/启动成功；`Tests run: 15, Failure: 0, Error: 0, Pass: 15`；修复 `getAppContext()` 无效上下文为 `getCurrentTopAbility()`，测试存储名 `orca_store_test`；G-LINT 复扫 0 defects | 用户已授权卸载旧包；设备测试未亲测 | M6-02 续（视觉/桌面） |
| 2026-12-06 | 视觉验收第一轮：Mock Host 配对成功，完成 19 页 dark/light + 英文样例截图；发现 3 项 | `docs/plans/evidence/m6-02/`（visual-report.md 与截图） | 模拟器 `127.0.0.1:5555`；Mock Server 6769；发现语言切换首页不刷新、`Computer` 单复数、`Automations` 换行；其余页面未见阻断偏差 | 未亲测；3 项待用户批准修复 | M6-02 续（视觉/桌面） |
| 2026-12-06 | 按用户批准修复视觉 3 项并复测（方案 A：长标签 10fp） | `entry/src/main/ets/features/home/HomeFrame.ets`、`entry/src/main/resources/en_US/element/string.json`、`docs/plans/evidence/m6-02/visual-report.md`、`B1-07-feed-light-{en-fixed,zh-after-switch}.png` | 中→英→中即时刷新；英文显示 `Active`/`Computers`；`Automations` 单行；签名 Debug HAP 重建安装成功；G-LINT 0 defects；HM-HYGIENE / HM-TOKENS 通过 | 未亲测 | M6-02 续（剩余专项/桌面） |
| 2026-12-06 | 补 B1-05 浅色与 B1-06/B1-03 无材质抽样；恢复正常构建 | `docs/plans/evidence/m6-02/B1-05-pair-confirm-light.png`、`B1-06-home-frame-light-nomaterial.png`、`B1-03-pair-code-light-nomaterial.png`、`HomeFrame.ets` | `FORCE_NO_MATERIAL=true` 临时构建截图后恢复 `false`，正常签名包重建安装；设备仍在线 | 未亲测 | M6-02 续（320vp/字号/剩余页/桌面） |
| 2026-12-06 | 补字号跟随系统配置与关键页字号放大；尝试 320 vp 受模拟器限制；补 B1-02 浅色步骤 1/2 | `AppScope/app.json5`、`AppScope/resources/base/profile/configuration.json`、`docs/plans/evidence/m6-02/*-fontlarge.png`、`B1-02-onboarding-light*.png` | 系统字体最大时 B1-07/10/11/15 字号放大；系统字体恢复 2 级/普通布局；改实例密度/list 未改变实际视口，320 vp 未覆盖；B1-02 浅色步骤 1/2 已截图 | 未亲测 | M6-02 续（剩余页/真实桌面） |
| 2026-12-06 | 加临时 Debug 视觉入口并补 B1-02/09/13/22 深浅截图；调研 320 vp 预览器 | `entry/src/main/ets/pages/DevToolsPage.ets`、`SessionPage.ets`、`HomeFrame.ets`、`docs/plans/evidence/m6-02/B1-{02,09,13,22}-*.png` | Debug 入口：Host edit / Session text size / Protocol mobile/desktop / Onboarding；B1-02 深色步骤 1、B1-09 编辑、B1-13、B1-22 手机/桌面过旧、深浅两版截图；预览器独立沙箱不共享 Mock Host，320 vp 正常态无法复现 | 未亲测 | M6-02 续（320vp 方案/真实桌面） |
| 2026-12-06 | 按用户选择方案 1：Debug 320 vp 宽度容器覆盖 B1-10/B1-11 深浅 | `HomeFrame.ets`（`FORCE_WIDTH_320`）、`docs/plans/evidence/m6-02/B1-{10,11}-*-w320.png` | 内容宽 320 vp，真实 Mock Host；裁剪 1120×2730；`FORCE_WIDTH_320` 恢复 false，正常签名包重建安装；应用恢复浅色 | 未亲测 | M6-02 续（B1-01/真实桌面/英文） |
| 2026-12-06 | 尝试 B1-14 已开启正常态；系统通知权限未能开启 | `docs/plans/evidence/m6-02/B1-14-notifications-light.png` | 进入系统通知设置页切换“允许通知”并确认后，应用仍显示“通知已关闭”（`isNotificationEnabled` false）；记录为模拟器系统权限限制，待真机复核 | 未亲测 | M6-02 续（B1-14 正常态/真实桌面） |
| 2026-12-06 | B1-01 设计稿资源级比对；清理中英文里程碑占位；B1-14 转真机补测 | `docs/plans/evidence/m6-02/visual-report.md`、`entry/src/main/resources/{base,en_US}/element/string.json` | `start_window_bg` 两主题 #111、`orca_splash` 400×255 约 114 vp vs 设计 112 vp；7 组中英文占位替换；JSON/Hygiene 通过；正常签名包重建安装 | 未亲测；B1-14 真机待补 | M6-02 续（真实桌面/英文语义） |
| 2026-12-06 | 66 条英文语义校对完成：配对/引导/协议/主机编辑约 73 键逐条审阅 | `entry/src/main/resources/en_US/element/string.json`、`docs/plans/evidence/m6-02/visual-report.md` | B1-02 英文步骤 1 与设计稿逐字一致；主机编辑页 5 处 Host→Computer（`Computer removed`、`Remove computer?`、`Remove computer`、`Computer did not provide version info`、`Computer not found`）；无中文字符/里程碑占位；JSON/Hygiene 通过；签名包重建安装 | 未亲测 | M6-02 续（真实桌面/B1-14 真机） |
| 2026-12-07 | 用户指示“执行下一个任务”；M6-02 按当前交付收口（真实桌面/B1-14 真机后续复测），M6-03 放行并开始 | 本文件 | M6-02 视觉/设备/英文校对完成；M6-03 进入发布准备 | 用户指示继续；M6-02 未亲测 | M6-03 进行中 |
| 2026-12-07 | M6-03 发布准备：release.yml + 最终 AGC Release 签名 HAP/APP + SHA + 发布清单/回退方案 | `.github/workflows/release.yml`、[发布清单.md](../发布清单.md)、[首期发布说明.md](../首期发布说明.md)、[回退方案.md](../回退方案.md)、[README.md](../../README.md)、本文件 | 本地 `SignHap`/`SignApp` exit 0；HAP 3,541,709 B SHA `5813585409f467a8d86a7b2f7c5f47fd68aa96f43042a3ce4339f4e2b8c55854`；APP 1,966,537 B SHA `83205abc59dca3858e9e1c7c80632a2b74f27d281302e49110f8a20577f859a7`；BuildProfile `DEBUG=false`；HM-HYGIENE 通过 | 待用户配置 Secrets / AGC 上传 / 签收 | M6-03 收尾 |
| 2026-12-07 | 提交并推送 M6 代码与发布准备（`c046628`）；CI Run #47745849909 通过 | 提交 `c046628`；本文件；[发布清单.md](../发布清单.md) | `Design Tokens & Hygiene` success；`HarmonyOS Unit Test & Unsigned HAP Build` success（2m51s） | 用户指示提交推送；M6-02 未亲测 | M6-03 收尾（AGC / 签收） |
| 2026-12-06 | 模拟器后台 1 小时窗口到期停止；正常包已安装，应用数据保留 | 本文件 | 后台任务 `bmszvjj0m` 到期被杀；`hdc` 设备离线；重启命令见 README `HM-EMULATOR` | 待用户决定是否继续重启 | M6-02 续 |
| 2026-12-07 | 提交并推送 M6 文档基线（`c7e1ab0`），两轮 CI 全绿；依据 `D-009` 暂停 M6-03（M6 未签收，发布准备与签名产物完整保留），建立并确认 `PLAN-M7.md` v0.2 | 提交 `c7e1ab0`；本文件；[decisions.md](../decisions.md) `D-009`、[PLAN-M7.md](PLAN-M7.md)、[PLAN-ROADMAP.md](../PLAN-ROADMAP.md)、[PRD.md](../PRD.md)、[design/README.md](../design/README.md)、[CLAUDE.md](../../CLAUDE.md) | `c7e1ab0` 已同步远端且 CI 全绿；M6-03 产物原样保留，AGC 上传/真机/真实桌面/签收暂缓；`A-M7-PLAN` 已确认 | 用户决定功能优先转向 M7 并确认全部建议决策 | M7-01（未放行，见 PLAN-M7） |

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

完成条件：M6-01 至 M6-03 全部验收；[发布清单.md](../发布清单.md) 全部适用条目闭环；第 6.1 节四条件与专项视觉验收及冒烟有实际证据；最终签名 `.hap` 与回退方案交付并经用户签收。

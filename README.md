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

> 以下命令均在 2026-12-02 由 M0-03 实际运行（Windows 11、DevEco Studio api26.1、HarmonyOS SDK API 26.0.0.105、Mate 90 Pro 模拟器）。只列实际运行成功的命令；未跑通的标“未验证”并注明原因。

先设置 SDK 环境变量（每个新终端一次）：

```powershell
$env:DEVECO_SDK_HOME = 'D:\Program Files\Huawei\api26.1\DevEco Studio\sdk'
$HVIGORW = 'D:\Program Files\Huawei\api26.1\DevEco Studio\tools\hvigor\bin\hvigorw.bat'
$HDC = 'D:\Program Files\Huawei\api26.1\DevEco Studio\sdk\default\openharmony\toolchains\hdc.exe'
```

工具版本（实测）：hvigor 6.26.8；ohpm 3.4.0（`tools/ohpm/bin/ohpm.bat`）；hdc 3.2.0f（api26.1 SDK 内）；Node v25.4.0（仓库要求 24+，25 可用，见风险表）。

| 命令标识 | 操作 | 实际命令或脚本入口 | 前置条件与验证状态 |
| --- | --- | --- | --- |
| HM-INSTALL | 安装 ohpm 依赖 | DevEco Studio 同步生成 `oh_modules/`；未单独运行 `ohpm install` | 当前依赖已就位；`ohpm install` 未验证 |
| HM-BUILD | 构建 HAP | `& $HVIGORW assembleHap --mode module -p product=default --no-daemon` | **已验证（2026-12-05）**：exit 0，`BUILD SUCCESSFUL`，产物 `entry/build/default/outputs/default/entry-default-unsigned.hap`。警告基线：10 个唯一 syscap 提示 + `core/crypto` 的可抛异常提示 + `getContext`/`showToast` 弃用提示；无 ArkTS 错误；1 条 hvigor 警告“未配置 signingConfigs，跳过签名”（预期） |
| HM-RUN | 在模拟器安装并启动 | `& $HDC install -r entry/build/default/outputs/default/entry-default-unsigned.hap`；`& $HDC shell "aa force-stop com.example.ocraharmony; aa start -a EntryAbility -b com.example.ocraharmony"` | **已验证（2026-12-05）**：Mate 90 Pro（HarmonyOS 7.0.0 / API 26）上 unsigned HAP 安装成功；首页 B1-06、配对弹层、引导与深链配对均运行。真机与其他镜像未验证 |
| HM-DEEPLINK | 深链接唤起配对确认 | `& $HDC shell "aa start -a EntryAbility -b com.example.ocraharmony -U \"orca://pair?code=<配对码>\""` | **已验证（2026-12-05）**：冷启动与前台（`onNewWant`）均可进入 B1-05 确认页；不要在日志或文档中保存真实配对码 |
| HM-LINT | 代码检查 | **仅 IDE**：DevEco Studio 内对工程运行 Code Linter（配置 `code-linter.json5`）。CLI 尝试：`node "D:/Program Files/Huawei/api26.1/DevEco Studio/plugins/codelinter/run/index.js" -c code-linter.json5 -e error,warn .` | **CLI 不可用（2026-12-02）**：codelinter 6.0.240 可启动，但对 `.`、`entry`、`entry/src/main/ets`、单文件、`-l ets/ts`、JSON 输出等组合均返回 `[]`/`No defects`（实际扫描 0 个文件）。IDE 入口未人工执行，**未验证** |
| HM-TEST | 本地单测 | `& $HVIGORW test --mode module -p module=entry@default -p product=default --no-daemon`，然后 `node tools/assert-test-result.mjs` | **已验证（2026-12-06）**：`Tests run: 170, Failure: 0, Error: 0, Pass: 170`，checker exit 0（M4-02A 33 例；M4-02B 30 例；M4-03A 5 例；M4-03B 8 例；M5-02 16 例）。注意：**hvigor 在断言失败时仍 exit 0**，门禁必须用 `tools/assert-test-result.mjs` 解析结果（故意失败时该脚本 exit 1） |
| HM-TEST（设备） | 设备测试 | `& $HVIGORW onDeviceTest --mode module -p product=default --no-daemon` | **阻塞于签名（2026-12-02）**：报错 `entry-default-signed.hap does not exist. Check whether the hap/hsp package is signed.`。需先决定签名方式（见 PLAN-M0 待办），未验证 |
| HM-TOKENS | 设计令牌比对 | `node tools/compare-design-tokens.mjs` | **已验证（2026-12-02）**：68 个颜色令牌 ×2 主题 + 34 个尺寸令牌与 DESIGN.md 第 3 节逐项一致；故意改错一个值后 exit 1，撤回后恢复 0 |
| HM-HYGIENE | CI 卫生检查（多语言键 / UTF-8 无 BOM / SVG / 敏感文件） | `node tools/check-ci-hygiene.mjs` | **已验证（2026-12-06）**：检查 `base`/`en_US` 字符串键完全一致、文本 UTF-8 无 BOM 且无替换字符、SVG 纯 ASCII、Git 未跟踪证书或 `local.properties` |
| HM-TERMINAL-ASSET | 重新生成终端 rawfile 页面 | 在 `../../mobile/` 下：`npx tsx ../harmony/ocraHarmony/tools/build-terminal-rawfile.ts` | **已验证（2026-12-05）**：从 mobile 的 xterm 源生成 `entry/src/main/resources/rawfile/terminal/index.html`（约 2.4 MB）；不新增 ohpm 依赖，运行时不在线加载 |
| ORCA-MOCK | 不依赖桌面的模拟服务端 | 在 `../../mobile/` 下：`$env:PORT = 6769; pnpm mock-server`（pnpm 未全局安装时用 `npx --yes pnpm@12.18.0 mock-server`） | **已验证（2026-12-02）**：端口 6769 监听；模拟器访问地址 **`ws://10.0.2.2:6769`**。本机 6768 被真实 Orca 桌面占用，**不要**用 6768。令牌为 Mock 固定测试值 `mock-device-token`（非真实设备令牌）。**固定主机公钥**：Mock 启动所用 key file 必须与 `core/transport/testing/MockServerFixture.ets` 的公钥一致；若重新生成 key file，需同步 fixture，否则传输自检与配对会因公钥不匹配失败。私钥不得入库 |
| ORCA-DESKTOP | 真实桌面联调 | 在 `../../` 下 `pnpm install`、`pnpm dev` | 见 `../../mobile/README.md`；未在本项目验证 |

> M0 自检入口：首页「加密向量自检」「存储自检」「传输自检」分别对应 `CryptoProbe` / `StorageProbe` / `TransportProbe`（工程脚手架，非设计稿页面）。传输自检需 Mock Server 运行；存储自检的重启验证需 force-stop 后重跑。

### 6.1 设计令牌资源约定（M0-03 提出，待用户确认）

令牌唯一来源是 [DESIGN.md](DESIGN.md) 第 3 节；资源文件由 `tools/compare-design-tokens.mjs` 逐项校验（多、缺、值不符均失败）。命名与换算规则：

- **颜色**（第 3.2–3.5 节）：令牌名原样写入 `resources/base/element/color.json` 与 `resources/dark/element/color.json`；`rgba(r,g,b,a)` 换算为 `#AARRGGBB`（alpha 四舍五入到两位十六进制，如 `rgba(0,0,0,0.40)` → `#66000000`）。
- **长度**（第 3.6、3.7、3.9 节的 vp 值）：令牌名原样写入 `float.json`，值带 `vp`。
- **字号**（第 3.8 节复合“字号 / 字重”，如 `text_body` = 14 / 400）：拆为 **`<token>_size`**（`14fp`）与 **`<token>_weight`**（无单位整数 `400`，供 `fontWeight` 使用）；两者均为 float 资源。
- **非长度类**（`pressed_opacity`、`disabled_opacity`、`ease_out`、`duration_*`，以及含 `ms` 的值）不落资源，脚本跳过并列出。
- 资源中不允许出现 DESIGN.md 未定义的令牌；模板遗留的 `start_window_background` 已删除，`startWindowBackground` 改为引用 `start_window_bg`。

不要把其他项目命令未经验证就填成可用操作。不在此文件写真实密钥、配对码或设备令牌。

## 7. CI 工作流与自托管 Runner 接入

工作流定义在 [.github/workflows/ci.yml](.github/workflows/ci.yml)，触发条件为推送 `main`、向 `main` 提 PR 及手动触发（`workflow_dispatch`）：

1. **Job 1（`lint-and-hygiene`，GitHub 云端 `ubuntu-latest`）**：运行 `HM-TOKENS`（设计令牌比对）与 `HM-HYGIENE`（多语言键、UTF-8 无 BOM、SVG ASCII、敏感文件守卫）。
2. **Job 2（`harmony-test-and-build`，Windows 自托管 Runner，标签 `self-hosted, windows, harmonyos`）**：依赖 Job 1 通过后执行 `ohpm install --all` → `HM-TEST`（`hvigorw test` + `tools/assert-test-result.mjs`）→ `HM-BUILD`（`hvigorw assembleHap`），并上传测试报告与 `entry-default-unsigned.hap` 产物（保留 14 天）。

### 7.1 首次注册本机 Windows Self-hosted Runner（私有仓库）

1. 打开 GitHub 仓库 → **Settings → Actions → Runners → New self-hosted runner**，系统选择 **Windows / x64**。
2. 在本机新建固定目录（如 `C:\actions-runner`，避免含中文或空格路径），按 GitHub 页面给出的 PowerShell 命令下载解压并执行 `.\config.cmd`。
3. 配置向导问到自定义标签（additional labels）时，务必填入 **`harmonyos`**（与工作流中的 `runs-on: [self-hosted, windows, harmonyos]` 对应）。
4. 若 DevEco Studio 不在默认路径 `D:\Program Files\Huawei\api26.1\DevEco Studio`，可在仓库 **Settings → Secrets and variables → Actions → Variables** 新增变量 `DEVECO_STUDIO_HOME` 指向实际安装目录。
5. 运行 `.\run.cmd` 启动监听（如需开机常驻，可在管理员 PowerShell 中重新配置为 Windows 服务）。

### 7.2 后续待补充（CD 与签名）

- 签名配置方式与正式发布流水线（不提交证书与密码，经 GitHub Secrets 动态注入签名并打 Release `.hap`/`.app`，归 M6）。
- 联调方式（Mock Server、真实桌面、Relay）与常见问题。

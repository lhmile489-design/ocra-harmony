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
| HM-BUILD-RELEASE | Release 构建（未签名验证） | `& $HVIGORW assembleHap --mode module -p product=default -p buildMode=release --no-daemon` | **已验证（2026-12-06）**：exit 0，`BUILD SUCCESSFUL`，生成的 `BuildProfile.ets` 为 `BUILD_MODE_NAME='release'` / `DEBUG=false`；产物 `entry-default-unsigned.hap`。签名构建见 `HM-BUILD-RELEASE-SIGNED` |
| HM-BUILD-DEBUG-SIGNED | Debug 签名构建（外部配置注入） | `$env:ORCA_SIGNING_CONFIG='<仓库外 signing.local.json>'; $env:ORCA_SIGNING_PROFILE='debug'; & $HVIGORW assembleHap --mode module -p product=default --no-daemon` | **已验证（2026-12-06）**：exit 0，`SignHap` 成功，产物 `entry/build/default/outputs/default/entry-default-signed.hap`（5,132,545 B）；签名由 [hvigorfile.ts](hvigorfile.ts) 从仓库外 JSON 动态注入，`build-profile.json5` 无密码入库 |
| HM-BUILD-RELEASE-SIGNED | AGC Release 签名构建（HAP + APP） | `$env:ORCA_SIGNING_CONFIG='<仓库外 signing.local.json>'; $env:ORCA_SIGNING_PROFILE='release'; & $HVIGORW assembleHap --mode module -p product=default -p buildMode=release --no-daemon`；`& $HVIGORW assembleApp --mode project -p product=default -p buildMode=release --no-daemon` | **已验证（2026-12-07）**：均 exit 0，`SignHap`/`SignApp` 成功；HAP 3,541,709 B SHA-256 `5813585409f467a8d86a7b2f7c5f47fd68aa96f43042a3ce4339f4e2b8c55854`，APP 1,966,537 B SHA-256 `83205abc59dca3858e9e1c7c80632a2b74f27d281302e49110f8a20577f859a7`；产物在仓库外 `E:\WebApp\orca-harmony-keys\release-artifacts\`。证书与密码仅存仓库外，严禁入库 |
| HM-EMULATOR | 启动模拟器 | `& "D:\Program Files\Huawei\api26.1\DevEco Studio\tools\emulator\Emulator.exe" -hvd "Mate 90 Pro" -path "E:/HUAWEI/huaweiDrive" -imageRoot "E:/HarmonyDevEco/sdk"` | **已验证（2026-12-06）**：`-hvd` + `-path`（实例父目录）可启动 Mate 90 Pro；`-start` / `-instancePath` 组合报 `Unable to start the emulator`。启动后 `hdc list targets` 出现 `127.0.0.1:5555 TCP`，冷启动约 2 分钟 |
| HM-RUN | 在模拟器安装并启动 | `& $HDC install -r entry/build/default/outputs/default/entry-default-unsigned.hap`；`& $HDC shell "aa force-stop com.example.ocraharmony; aa start -a EntryAbility -b com.example.ocraharmony"` | **已验证（2026-12-05）**：Mate 90 Pro（HarmonyOS 7.0.0 / API 26）上 unsigned HAP 安装成功；首页 B1-06、配对弹层、引导与深链配对均运行。真机与其他镜像未验证 |
| HM-DEEPLINK | 深链接唤起配对确认 | `& $HDC shell "aa start -a EntryAbility -b com.example.ocraharmony -U \"orca://pair?code=<配对码>\""` | **已验证（2026-12-05）**：冷启动与前台（`onNewWant`）均可进入 B1-05 确认页；不要在日志或文档中保存真实配对码 |
| HM-LINT | 代码检查（Code Linter） | `node "D:/Program Files/Huawei/DevEco Studio26.2/plugins/codelinter/run/index.js" -c code-linter.json5 -e error,warn entry/src/main/ets`（对 `entry/src/ohosTest`、`entry/src/test` 分别执行） | **已验证（2026-12-06）**：DevEco Studio 26.2 CLI 可扫描；main / ohosTest / test 均 `No defects`、exit 0。main 初次发现 1 处 `@typescript-eslint/await-thenable`（`RelayPairingRecovery.ets`），修复后复扫 0 defects。旧 api26.1 CLI（6.0.240）仍扫描 0 文件，勿用；IDE 复核可选 |
| HM-TEST | 本地单测 | `& $HVIGORW test --mode module -p module=entry@default -p product=default --no-daemon`，然后 `node tools/assert-test-result.mjs` | **已验证（2026-12-06）**：`Tests run: 170, Failure: 0, Error: 0, Pass: 170`，checker exit 0（M4-02A 33 例；M4-02B 30 例；M4-03A 5 例；M4-03B 8 例；M5-02 16 例）。注意：**hvigor 在断言失败时仍 exit 0**，门禁必须用 `tools/assert-test-result.mjs` 解析结果（故意失败时该脚本 exit 1） |
| HM-TEST（设备） | 设备测试 | `$env:ORCA_SIGNING_CONFIG='<仓库外 signing.local.json>'; $env:ORCA_SIGNING_PROFILE='debug'; & $HVIGORW onDeviceTest --mode module -p product=default --no-daemon` | **已验证（2026-12-06）**：Mate 90 Pro 模拟器（API 26）`Tests run: 15, Failure: 0, Error: 0, Pass: 15`；需 Mock Server 监听 6769；证据 `docs/plans/evidence/m6-02/onDeviceTest-summary.txt`。测试上下文用 `getCurrentTopAbility()`，测试存储名用 `orca_store_test` |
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

## 8. 发布签名工作流（M6-03）

发布工作流定义在 [.github/workflows/release.yml](.github/workflows/release.yml)：

- **触发**：受保护版本 Tag `v*`，或手动 `workflow_dispatch`（输入 `confirm=RELEASE`）。普通 `push` 不触发。
- **人工审批**：`signed-release` Job 绑定 GitHub Environment **`release`**，需在仓库 Settings → Environments 配置 Required reviewers；Secrets 存放在该 Environment 或仓库 Secrets。
- **运行环境**：`self-hosted, windows, harmonyos`；`DEVECO_STUDIO_HOME` 变量与 CI 共用。
- **签名 Secrets**（名称固定，值严禁入库 / 写入文档）：
  - `ORCA_RELEASE_P12_BASE64`、`ORCA_RELEASE_P7B_BASE64`、`ORCA_RELEASE_CER_BASE64`：三个证书文件的 Base64。
  - `ORCA_RELEASE_P12_PASSWORD`、`ORCA_RELEASE_KEY_PASSWORD`：**与仓库外 `signing.local.json` 中相同的加密值**（不是明文口令）。
  - `ORCA_RELEASE_KEY_ALIAS`：`.p12` 的 key alias。
  - `ORCA_RELEASE_MATERIAL_ZIP_BASE64`：仓库外 `material/` 目录压缩为 zip 后的 Base64。hvigor 签名插件要求 `signing.local.json` 同目录存在 `material/`；zip 必须包含 `material` 文件夹本身，不是其内容散文件。

  生成 material zip 的 Base64（在 PowerShell 中执行，输出只写入 GitHub Secret，不落盘、不入库）：

  ```powershell
  Compress-Archive -Path 'E:\WebApp\orca-harmony-keys\material' -DestinationPath "$env:TEMP\orca-material.zip" -Force
  [Convert]::ToBase64String([IO.File]::ReadAllBytes("$env:TEMP\orca-material.zip"))
  ```
- **产物**：`orca-release-signed` artifact，含 `entry-default-signed.hap`、`ocraHarmony-default-signed.app`、`SHA256SUMS.txt`；保留 30 天。
- **安全红线**：签名材料只解码到 `$RUNNER_TEMP\orca-release-signing`，Job 结束 `if: always()` 删除；`build-profile.json5` 不写入密码；工作流不自动上传 AGC / 不自动创建对外发布。
- **AGC 分发**：由用户在 AGC 控制台上传签名 `.app` 并配置内测链接；上传后按 [发布清单.md](docs/发布清单.md) 与 [回退方案.md](docs/回退方案.md) 记录。
- **本地等价验证**：`HM-BUILD-RELEASE-SIGNED` 已用仓库外配置构建并通过；GitHub Actions 运行需用户先配置 Secrets / `release` environment。

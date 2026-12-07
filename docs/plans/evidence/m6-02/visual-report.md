# M6-02 视觉验收记录（第一轮）

> 状态：进行中（2026-12-06）。环境：Mate 90 Pro 模拟器（API 26，1280×2832，560 dpi，约 365.7 vp 宽）；签名 Debug HAP；应用 v1.0.0（1000000）；Mock Server 监听 6769；主题由应用“外观”切换，语言由应用“外观”切换。本文只记录已实际截图或确认的项，未覆盖项明确列出。

## 1. 已覆盖页面与证据

| 页面 | 已覆盖条件 | 证据文件 | 结论 |
| --- | --- | --- | --- |
| B1-01 启动页 | 设计稿资源级比对 | `docs/design/B1-01-splash-light.png`、`B1-01-splash-dark.png`、`entry/src/main/resources/base/media/orca_splash.png` | `start_window_bg` 两主题均 #111；`orca_splash` 400×255 白色 Orca 标识，按 560 dpi 约 114 vp（设计 112 vp），系统启动窗口居中；未实机截屏，按用户指示以设计稿比对 |
| B1-02 首次引导 | 深色步骤 1 + 通知步骤；浅色步骤 1 + 通知步骤 | `B1-02-onboarding-dark.png`、`B1-02-onboarding-dark-notifications.png`、`B1-02-onboarding-light.png`、`B1-02-onboarding-light-notifications.png` | 已截图 |
| B1-03 配对码弹层 | 深色/浅色、中文；浅色无材质 | `B1-03-pair-code-dark.png`、`B1-03-pair-code-light.png`、`B1-03-pair-code-light-nomaterial.png` | 已截图 |
| B1-04 扫码配对 | 深色/浅色、中文（相机不可用态） | `B1-04-pair-scan-dark.png`、`B1-04-pair-scan-light.png` | 已截图；相机正常取景态需真机 |
| B1-05 配对确认 | 深色/浅色、中文 | `B1-05-pair-confirm-dark.png`、`B1-05-pair-confirm-light.png` | 已截图 |
| B1-06 首页框架 | 深色、中文；浅色无材质 | `B1-06-home-frame-dark.png`、`B1-06-home-frame-light-nomaterial.png` | 深色与 B1-07 同帧；无材质为临时构建 |
| B1-07 动态 Tab | 深色/浅色、中文；浅色英文（修复前/后）；浅色字号放大 | `B1-07-feed-dark.png`、`B1-07-feed-light.png`、`B1-07-feed-light-en-before-restart.png`、`B1-07-feed-light-en-fixed.png`、`B1-07-feed-light-zh-after-switch.png`、`B1-07-feed-light-fontlarge.png` | 3 项已修复并复测；字号放大已覆盖 |
| B1-08 智能体 Tab | 深色/浅色、中文 | `B1-08-agents-dark.png`、`B1-08-agents-light.png` | 已截图；Mock 数据仅 1 个活跃 agent |
| B1-09 主机菜单/编辑 | 深色/浅色、中文 | `B1-09-host-menu-dark.png`、`B1-09-host-menu-light.png`、`B1-09-host-edit-dark.png`、`B1-09-host-edit-light.png` | 菜单与编辑页均已截图（编辑页经临时 DevTools 入口） |
| B1-10 主机工作区 | 深色/浅色、中文；浅色字号放大；320 vp 深/浅 | `B1-10-host-workspaces-dark.png`、`B1-10-host-workspaces-light.png`、`B1-10-host-workspaces-light-fontlarge.png`、`B1-10-host-workspaces-dark-w320.png`、`B1-10-host-workspaces-light-w320.png` | 已截图；320 为 Debug 宽度容器内容宽 320 vp |
| B1-11 会话页 | 深色/浅色、中文；浅色字号放大；320 vp 深/浅 | `B1-11-session-dark.png`、`B1-11-session-light.png`、`B1-11-session-light-fontlarge.png`、`B1-11-session-dark-w320.png`、`B1-11-session-light-w320.png` | 已截图；终端由 Mock Server 提供；320 为 Debug 宽度容器 |
| B1-12 会话标签菜单 | 深色/浅色、中文 | `B1-12-tab-menu-dark.png`、`B1-12-tab-menu-light.png` | 已截图 |
| B1-13 终端文字大小 | 深色/浅色、中文 | `B1-13-text-size-dark.png`、`B1-13-text-size-light.png` | 已截图（经临时 DevTools 入口） |
| B1-14 通知设置 | 深色/浅色引导态；浅色系统禁用错误态；已开启态真机补测 | `B1-14-notifications-dark-optin.png`、`B1-14-notifications-light-optin.png`、`B1-14-notifications-light.png` | 模拟器系统通知权限仍为关闭；已开启正常态按用户指示转真机补测 |
| B1-15 设置首页 | 深色/浅色、中文；浅色英文；浅色字号放大 | `B1-15-settings-dark.png`、`B1-15-settings-light.png`、`B1-15-settings-light-en.png`、`B1-15-settings-light-fontlarge.png` | 已截图 |
| B1-16 外观与语言 | 深色/浅色、中文；浅色英文 | `B1-16-appearance-dark.png`、`B1-16-appearance-light.png`、`B1-16-appearance-light-en.png` | 已截图 |
| B1-17 终端设置 | 深色/浅色、中文 | `B1-17-settings-terminal-dark.png`、`B1-17-settings-terminal-light.png` | 已截图 |
| B1-18 终端按键 | 深色/浅色、中文 | `B1-18-settings-keys-dark.png`、`B1-18-settings-keys-light.png` | 已截图 |
| B1-19 故障排查 | 深色/浅色、中文 | `B1-19-settings-troubleshoot-dark.png`、`B1-19-settings-troubleshoot-light.png` | 已截图 |
| B1-20 关于 | 深色/浅色、中文 | `B1-20-settings-about-dark.png`、`B1-20-settings-about-light.png` | 版本 v1.0.0 (1000000) |
| B1-21 连接日志 | 深色/浅色、中文 | `B1-21-settings-log-dark.png`、`B1-21-settings-log-light.png` | 已截图 |
| B1-22 协议拦截 | 深色/浅色；手机过旧/桌面过旧 | `B1-22-protocol-block-dark.png`、`B1-22-protocol-block-dark-error.png`、`B1-22-protocol-block-light.png`、`B1-22-protocol-block-light-error.png` | 已截图（经临时 DevTools 入口） |
| 启动器图标/名称 | 深色/浅色 | `m6-02-launcher-orca.png`、`m6-02-launcher-orca-light.png` | Orca 图标与名称显示正常 |

未覆盖：B1-14 已开启正常态（按用户指示真机补测）；全页面字号放大未逐页截图，关键页 B1-07/10/11/15 已覆盖；320 vp 为 Debug 宽度容器内容宽近似，非真实 320 vp 设备。B1-01 已按设计稿资源级比对。

## 2. 发现

### 2.1 语言切换后首页内容不刷新（重要，已修复）

- 修复：`HomeFrame` 的 `HdsTabs` 五个 `TabContent` 与非材质 `flatNavigation` 均以 `ForEach([languageTick])` 重建内容；底栏标签继续随语言刷新。
- 复测：中文→English→中文均即时刷新，无需重启。证据：`B1-07-feed-light-zh-after-switch.png`、`B1-07-feed-light-en-fixed.png`。


- 现象：在“外观”中从中文切到 English 后，底栏与设置页立即变英文，但首页动态 Tab 的分组标题仍显示“活跃”“电脑”；强制停止并重启应用后才显示“Active”“Computer”。证据：`B1-07-feed-light-en-before-restart.png` 与 `B1-07-feed-light-en.png`。
- 根因推断：`HdsTabs` 的 `TabContent` 已预加载并按 `tabPage` 缓存；`HomeFrame` 的 `languageTick` 只用于底栏 `ForEach` 的 key，未使 Tab 内容重建。
- 建议修复：将每个 `TabContent` 的内容用 `ForEach([this.languageTick], ...)` 或等效 key 包裹，使语言变化时重建内容；修复后复测“中文→English→中文”即时刷新。需先获设计/行为变更批准。

### 2.2 英文“电脑”分组单复数（中，已修复）

- 修复：`en_US` 的 `m3_007` 由 `Computer` 改为 `Computers`；修复后首页显示 `Computers`（`B1-07-feed-light-en-fixed.png`）。


- 设计稿 B1-07 英文为 `Computers`；`en_US` 的 `m3_007` 当前为 `Computer`。建议改为 `Computers`（与设计稿一致，属文案修正）。

### 2.3 底栏 `Automations` 在 365.7 vp 换行（中，已按方案 A 修复）

- 修复：`tabBarItem` 对长度 > 8 的标签使用 10 fp，其余保持 `text_caption` 11 fp；同时设置 `maxLines(1)` 与省略号兜底。用户已批准该令牌例外。
- 复测：`Automations` 单行显示（`B1-07-feed-light-en-fixed.png`）。


- 现象：底栏第五项显示为两行 `Automation` / `s`；设计稿 B1-07 英文为单行 `Automations`。证据：`B1-07-feed-light-en.png`。
- 这是设计稿“英文长度专项”要求覆盖的页面。可选修复：
  1. 仅对长标签使用 10 fp（会偏离 `text_caption` 11 fp 令牌，需批准并新增/说明例外）；
  2. 将 `HdsTabs` 的 `barSideMargin` 由 12 调整为 8，给标签更多宽度（偏离底栏 12 vp 边距）；
  3. `maxLines(1)` + 省略号（会显示 `Automation…`，偏离设计稿完整文案）。
- 建议优先评估 1 或 2，并在 320 vp 下复测；未获批准前不改。

### 2.4 数据差异（说明，非缺陷）

- 设计稿 B1-07 英文含 `Bots` 分组、`Active 3`；Mock Server 只有 1 个活跃 agent、无 Bots，因此实际页面显示 `Active 1` 且不显示 Bots 分组。属于测试数据差异，需在真机/真实桌面复核时使用真实数据再比对。

### 2.5 临时调试入口（DevTools）

- 在 Debug 专用 `DevToolsPage` 新增：Host edit、Session text size、Protocol mobile too old、Protocol desktop too old、Onboarding。
- 仅 Debug 可达（Release 隐藏 DevTools 长按入口与 7 个探针路由），用于 B1-09 编辑页、B1-13 文字大小、B1-22 手机/桌面过旧、B1-02 深色步骤 1 的截图；发布包不受影响。
- 这些入口为临时视觉验证入口，M6-02 结束后是否移除待定。

### 2.6 320 vp 覆盖方式（方案 1）

- 用户选择方案 1：在模拟器加临时 `FORCE_WIDTH_320` Debug 宽度容器，内容宽 320 vp，使用真实 Mock Host。
- 已截取 B1-10/B1-11 的 320 vp 深/浅四张，统一裁剪为 1120×2730（320×780 vp @ 560 dpi）；物理屏幕仍为 365.7 vp，左右留背景边距，**不是真实 320 vp 设备**。
- 已恢复 `FORCE_WIDTH_320=false` 并重建安装正常包；如需发布前严格 320 vp 真机证据，仍建议补一台 320 vp 设备复核。

### 2.7 B1-01 启动页资源级比对

- `startWindowBackground` 引用 `start_window_bg`，base/dark 均为 `#111111`，与设计稿 B1-01 两主题背景一致。
- `startWindowIcon` 引用 `orca_splash.png`（400×255，白色 Orca 标识，透明底）；560 dpi 下约 114 vp 宽，设计稿标识宽 112 vp，系统启动窗口居中显示。
- 未实机截到系统启动窗口（存在时间短），按用户 2026-12-06 指示以设计稿比对，结论为资源级一致。

### 2.8 英文文案机械校对

- 扫描 `en_US`：除 `devtools_language_zh`（“简体中文”语言名本身）外无中文字符；无 `M1/M2/M3/M6` 开发里程碑占位。
- 已移除/替换中英文里程碑占位：新建工作区、新功能 FAB、主机页、网络诊断、断线重连、终端设置等，统一为“后续版本提供 / future version”。
- 已修复 `Computers` 单复数与底栏 `Automations` 换行；英文样例 B1-07/B1-15 已截图。
- 66 条语义校对已完成（按其涉及的配对/引导/协议/主机编辑 en_US 约 73 键逐条审阅）：B1-02 英文步骤 1 与设计稿逐字一致；主机编辑页术语统一为 `Computer`（`Computer removed`、`Remove computer?`、`Remove computer`、`Computer did not provide version info`、`Computer not found`）。其余与 Android 英文源/设计稿一致，未再发现需要修改的表述。

## 3. 后续

- 剩余：B1-14 已开启正常态（按用户指示真机补测）、真实桌面直连/Relay/通知流；B1-01 已完成设计稿资源级比对，66 条英文语义校对已完成。
- 系统字号放大：已在 `AppScope/app.json5` 增加 `configuration: "$profile:configuration"`，新增 `AppScope/resources/base/profile/configuration.json`（`fontSizeScale: followSystem`、`fontSizeMaxScale: 3.2`）；系统字体调到最大后 B1-07/10/11/15 字号显著放大，关键页已覆盖。系统字体随后恢复到 2 级、普通布局。
- 320 vp：已按方案 1 用 Debug 宽度容器覆盖 B1-10/B1-11 深浅；内容宽 320 vp，物理屏幕 365.7 vp，需注意近似性；`FORCE_WIDTH_320` 已恢复 false 并重建正常包。发布前若需严格证据，补 320 vp 真机。
- 无沉浸光感：已用临时 `FORCE_NO_MATERIAL=true` 构建完成 B1-06/B1-03 浅色抽样，随后恢复 `false` 并重建安装正常包；证据 `B1-06-home-frame-light-nomaterial.png`、`B1-03-pair-code-light-nomaterial.png`。
- 真实桌面直连/Relay/通知流仍待用户提供配对码或桌面窗口。

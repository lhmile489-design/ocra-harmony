# Orca 鸿蒙版批次 1 设计稿索引（DS-01）

> **版本与状态**：v0.1（2026-12-01，任务 `DS-01`；2026-12-07 同步 `D-009` 补充第 6 节说明）；已完成 `DESIGN.md` 第 10.2 节**批次 1 全部页面**设计稿，**用户 2026-12-02 审核通过**，是批次 1 页面开发的强制依据（`DESIGN.md` 第 10.3 节）。**批次 2、3 PNG 设计稿按要求未启动**（已同步修正 `PLAN-ROADMAP.md` §4 的旧表述冲突）；M7 阶段 P1/P2 新增与扩展页面依据 `D-009` 采用 Android 源码页面 + `DESIGN.md` 令牌/HDS 组件映射实施，并在第 6 节与 `PLAN-M7.md` §10 逐页记录偏差。
> **权威依据**：[DESIGN.md](../../DESIGN.md) v0.1、[docs/decisions.md](../decisions.md)（D-001 混合路线、D-002 首期范围）、[docs/PRD.md](../PRD.md) 第 4 节、[PRODUCT.md](../../PRODUCT.md) 第 5 节、`.claude/skills/harmonyos-immersive-light/SKILL.md`。
> **视觉事实来源（只读参照）**：`../../../../mobile/`（Expo + React Native 源码、`src/theme/mobile-theme.ts`、`src/i18n/locales/zh.json` & `en.json`、`src/home/tabs/home-tab-icons.tsx`、`assets/icon.png` & `splash-icon.png`、`scripts/mock-server-rpc-handlers.ts`）。

## 0. 审稿入口与产出统计

- **导出 PNG 目录**：`docs/design/`（共 **230 张** `@2x` 高清 PNG，基准画布 `360×780 vp`，窄屏校验画布 `320×780 vp`，规格标注卡 `820×780`）。
  - 命名规则：`B1-<两位序号>-<页面英文短名>-<light|dark>[-<状态或专项后缀>].png`。
  - 每页默认正常态：`B1-<NN>-<short>-light.png` / `B1-<NN>-<short>-dark.png`。
  - 每页组件/尺寸/源文件/令牌规格标注图：`B1-<NN>-<short>-light-spec.png` / `B1-<NN>-<short>-dark-spec.png`（共 44 张）。
- **交互审稿台（本地浏览器直开）**：[`_src/gallery.html`](_src/gallery.html)（支持逐页切换浅色/深色并排对比、全部交互状态、`360 vp / 320 vp` 宽度、沉浸光感开启/降级、简体中文/English 实时切换及右侧规格卡片查阅）。
- **生成源码与导出脚本**：[`_src/`](_src/)（纯前端设计稿生成资产，非业务工程代码，不影响鴻蒙 HAP 编译）。

---

## 1. 批次 1 页面总表（B1-01 至 B1-22）

`DESIGN.md` 第 10.2 节批次 1 共 16 行，其中“设置首页、外观、终端设置、终端按键、语言、排障、关于、连接日志”含多个独立子页，为便于逐页对照与工程落地，按独立界面拆分为 **01–22 共 22 组**。

| 序号 | 页面（关联需求） | Android 参照源文件 | 使用的 HDS / ArkUI 组件与关键尺寸 | 引用 DESIGN.md 令牌 | 已含状态（及不适用说明） | 文件名（`<theme>` 取 `light` / `dark`） |
| --- | --- | --- | --- | --- | --- | --- |
| B1-01 | 启动页（—） | `app.json` splash、`assets/splash-icon.png`、`assets/icon.png` | `UIAbility` 启动窗口（`module.json5` `startWindowBackground` / `startWindowIcon`）；画布 `360×780 vp`，标识宽 `112 vp` 居中 | `start_window_bg`、`on_accent` | 正常（系统级启动闪屏保持至主题与语言就绪，无加载/空/错误态；两主题均为 `#111111`） | `B1-01-splash-<theme>.png`<br>`B1-01-splash-<theme>-spec.png` |
| B1-02 | 首次引导（HM-F01、HM-F05） | `app/mobile-onboarding.tsx`、`src/onboarding/MobileOnboardingPage.tsx`、`NotificationOnboardingPreview.tsx` | `NavDestination` 全屏模态（禁返回）、`Swiper`（禁手势翻页）、`Button`、进度胶囊点；英雄块 `64×64`（`radius_tile` 10），通知示意卡 `radius_surface` 16，主/次按钮 `48 / 44 vp` | `bg_base`、`bg_panel`、`bg_raised`、`border_subtle`、`text_primary`、`text_secondary`、`text_muted`、`surface_bright`、`status_red`、`text_display`、`text_body`、`text_meta`、`radius_tile/surface/control/pill`、`space_sm/md/lg/xl` | 步骤 1 正常（`normal`）、步骤 2 通知引导（`notifications`）、提交中（`submitting`）、保存失败（`error`）；本地模态无加载/空态 | `B1-02-onboarding-<theme>.png`<br>`B1-02-onboarding-<theme>-notifications.png`<br>`B1-02-onboarding-<theme>-submitting.png`<br>`B1-02-onboarding-<theme>-error.png`<br>`B1-02-onboarding-<theme>-en.png`<br>`B1-02-onboarding-<theme>-spec.png` |
| B1-03 | 配对：输入配对码 / 连接方式（HM-F01） | `app/pair.tsx`、`src/home/MobileHomeEmptyState.tsx`、`src/components/sheets/TextInputModal.tsx`、`src/pairing/pre-profile-pairing-coordinator.ts` | `bindSheet` + 厚材质（粘贴配对码半模态）、`TextInput`（`input_border` 3:1 描边）、`Button`、`HdsNavigation` + `HdsTabs` 背景层；弹层顶圆角 `16 vp`、头高 `52 vp`、输入框高 `48 vp` | `sheet_surface`、`sheet_group`、`bg_base`、`bg_raised`、`border_subtle`、`floating_card_border`、`input_border`、`text_primary/secondary/muted`、`surface_bright`、`status_red`、`radius_surface/control/pill`、`space_sm/md/lg` | 正常已填入（`normal`）、空输入保存禁用（`empty`）、提交中（`submitting`）、深链解析加载（`loading`）、缺少配对码错误（`error`） | `B1-03-pair-code-<theme>.png`<br>`B1-03-pair-code-<theme>-empty.png`<br>`B1-03-pair-code-<theme>-submitting.png`<br>`B1-03-pair-code-<theme>-loading.png`<br>`B1-03-pair-code-<theme>-error.png`<br>`B1-03-pair-code-<theme>-nomaterial.png`<br>`B1-03-pair-code-<theme>-spec.png` |
| B1-04 | 扫码配对（HM-F01） | `app/pair-scan.tsx`、`src/pairing/pairing-visuals.tsx`、`src/pair-scan-styles.ts` | `HdsNavDestination`（相机态透明叠层，其余态 `IMMERSIVE`）、`XComponent` / `ScanKit` 相机预览、`Button`；取景框 `223×223 vp`（四角 `28×28` 线宽 `2.5` `radius_mark`），底部粘贴胶囊高 `44 vp` `radius_pill` | `start_window_bg`、`on_accent`、`bg_base`、`bg_raised`、`border_subtle`、`status_green`、`text_primary/secondary/muted`、`radius_pill/control/mark`、`space_sm/lg/xl` | 正常取景（`normal`）、相机初始化加载（`loading`）、相机未授权空态（`empty`）、连接提交中（`submitting`）、配对成功反馈（`paired`）、配对码过期/无效错误（`error`） | `B1-04-pair-scan-<theme>.png`<br>`B1-04-pair-scan-<theme>-loading.png`<br>`B1-04-pair-scan-<theme>-empty.png`<br>`B1-04-pair-scan-<theme>-submitting.png`<br>`B1-04-pair-scan-<theme>-paired.png`<br>`B1-04-pair-scan-<theme>-error.png`<br>`B1-04-pair-scan-<theme>-spec.png` |
| B1-05 | 配对确认（HM-F01） | `app/pair-confirm.tsx`、`src/pairing/pair-confirm-state.ts` | `HdsNavDestination`（`IMMERSIVE`，无标题，左返回）、居中状态区、`Button`；主按钮 `48 vp`、次按钮 `44 vp`、图标 `24 vp`、说明宽上限 `280 vp` | `bg_base`、`bg_raised`、`border_subtle`、`text_primary/secondary/muted`、`surface_bright`、`status_green`、`radius_control`、`space_sm/lg` | 正常待确认（`normal`）、校验加载（`loading`）、缺少配对码空态（`empty`）、连接提交中（`submitting`）、连接超时错误（`error`） | `B1-05-pair-confirm-<theme>.png`<br>`B1-05-pair-confirm-<theme>-loading.png`<br>`B1-05-pair-confirm-<theme>-empty.png`<br>`B1-05-pair-confirm-<theme>-submitting.png`<br>`B1-05-pair-confirm-<theme>-error.png`<br>`B1-05-pair-confirm-<theme>-spec.png` |
| B1-06 | 首页框架 + 悬浮 5 Tab（HM-F02、F03） | `src/home/MobileHomeScreen.tsx`、`src/home/tabs/MobileHomeTabBar.tsx`、`home-tab-icons.tsx`、`MobileHomeFab.tsx` | `HdsNavigation`（一级页 `ADAPTIVE` + `GRADIENT_BLUR` 滚动渐变模糊）、`HdsTabs`（`barOverlap` + `barFloatingStyle` `ADAPTIVE` + `adaptToHandedness` 智感握姿）、圆形新建按钮；标题栏 `56 vp`，悬浮底栏高 `64 vp`（边距 `12 vp`、底距 `20 vp`），FAB `56×56 vp`（右距 `18 vp`），角标高 `17 vp` | `bg_base`、`bg_panel`、`bg_raised`、`border_subtle`、`floating_card_border`、`translucent_fill`、`text_primary/secondary/muted`、`status_amber/green/red`、`create_action_fill`、`on_create_action_fill`、`text_display`、`radius_pill/surface`、`space_lg` | 正常穿透磨砂（`normal`）、多角标与 `99+` 上限（`badges`）、加载骨架（`loading`）、无主机空态（`empty`）、断线重连横幅（`error`） | `B1-06-home-frame-<theme>.png`<br>`B1-06-home-frame-<theme>-badges.png`<br>`B1-06-home-frame-<theme>-loading.png`<br>`B1-06-home-frame-<theme>-empty.png`<br>`B1-06-home-frame-<theme>-error.png`<br>`B1-06-home-frame-<theme>-nomaterial.png`<br>`B1-06-home-frame-<theme>-spec.png` |
| B1-07 | 首页“动态”Tab（HM-F02、F03） | `src/home/tabs/MobileHomeFeedTab.tsx`、`MobileHomeHostList.tsx`、`MobileHomeDesktopRow.tsx`、`MobileHomeActiveAgents.tsx`、`MobileHomeEmptyState.tsx` | `HdsNavigation` 大标题、`List` + `ListItemGroup`（卡片分组）、`HdsTabs` 悬浮底栏、悬浮新建按钮；主机行最小高 `56 vp`、连接状态点 `8 vp`，分组圆角 `16 vp` | `bg_base`、`bg_panel`、`bg_raised`、`border_subtle`、`floating_card_border`、`translucent_fill`、`text_*`、`accent_blue`、`status_green/amber/red`、`agent_question*`、`agent_working`、`create_action_fill`、`on_create_action_fill`、`radius_surface/pill`、`space_*` | 正常（`normal`：Bots/活跃/电脑/任务）、加载骨架（`loading`）、无主机空态（`empty`）、重连告警/配对无效/主机离线异常（`error`） | `B1-07-feed-<theme>.png`<br>`B1-07-feed-<theme>-loading.png`<br>`B1-07-feed-<theme>-empty.png`<br>`B1-07-feed-<theme>-error.png`<br>`B1-07-feed-<theme>-en.png`<br>`B1-07-feed-<theme>-spec.png` |
| B1-08 | 首页“智能体”Tab（HM-F03） | `src/home/tabs/MobileHomeAgentsTab.tsx`、`MobileHomeAgentsBottomBar.tsx`、`src/agents/MobileAgentListRows.tsx` | `HdsNavigation`、`List` + `ListItemGroup`（状态分组 + 空闲折叠）、底部悬浮搜索栏（通用薄材质）、`Menu`（`⋯`）、`bindSheet`（筛选）、`HdsTabs`；底部栏控件高 `44 vp`（圆钮 `44×44 vp`），行最小高 `52 vp` | `bg_base`、`bg_panel`、`bg_raised`、`border_subtle`、`floating_card_border`、`composer_surface/border`、`agent_question*`、`agent_working/done/failed`、`status_amber/red`、`create_action_fill`、`on_create_action_fill`、`text_*`、`radius_pill/surface` | 正常（`normal`）、首次拉取加载（`loading`）、无运行智能体空态（`empty`）、未连接电脑断线态（`error`）、搜索过滤无匹配态（`submitting`） | `B1-08-agents-<theme>.png`<br>`B1-08-agents-<theme>-loading.png`<br>`B1-08-agents-<theme>-empty.png`<br>`B1-08-agents-<theme>-error.png`<br>`B1-08-agents-<theme>-submitting.png`<br>`B1-08-agents-<theme>-spec.png` |
| B1-09 | 主机“⋯”菜单 / 编辑主机 / 移除确认（HM-F02） | `app/h/[hostId]/edit.tsx`、`src/home/MobileHomeScreen.tsx`、`src/host-list-action-sheet-actions.ts`、`ConfirmModal.tsx` | `Menu` + 厚材质（主机操作菜单）、`HdsNavDestination`（`IMMERSIVE`）、`List` + `ListItemGroup`、`TextInput`、`ImmersiveDialog`（移除确认对话框）；菜单项高 `44 vp` `radius_surface` 16，对话框 `radius_floating` 24，表单行高 `48 vp` | `grouped_page`、`sheet_group`、`sheet_surface`、`floating_card_border`、`border_subtle`、`translucent_fill`、`status_red`、`on_status_red`、`text_*`、`radius_surface/floating/control`、`space_md/lg` | 编辑正常（`normal`）、主机长按菜单（`menu`）、保存提交中（`submitting`）、端口校验错误（`error`）、加载中（`loading`）、主机已移除空态（`empty`）、移除确认对话框（`remove`） | `B1-09-host-edit-<theme>.png`<br>`B1-09-host-edit-<theme>-menu.png`<br>`B1-09-host-edit-<theme>-submitting.png`<br>`B1-09-host-edit-<theme>-error.png`<br>`B1-09-host-edit-<theme>-loading.png`<br>`B1-09-host-edit-<theme>-empty.png`<br>`B1-09-host-edit-<theme>-remove.png`<br>`B1-09-host-edit-<theme>-spec.png` |
| B1-10 | 主机工作区页（HM-F03） | `app/h/[hostId]/index.tsx`、`src/host-screen/host-screen-header.tsx`、`host-bottom-bar.tsx` | `HdsNavDestination`（`IMMERSIVE`，副标题连接点）、`List` + `ListItemGroup`、底部悬浮工具条（通用薄材质）、`bindSheet`（工作区选项）；底部工具条高 `60 vp`（内含 `44×44` 圆钮与胶囊搜索框），行最小高 `60 vp` | `bg_base`、`bg_panel`、`bg_raised`、`border_subtle`、`floating_card_border`、`translucent_fill`、`create_action_fill`、`on_create_action_fill`、`status_green/amber/red`、`accent_blue`、`agent_*`、`text_*`、`radius_pill/surface`、`space_*` | 正常（`normal`）、加载中（`loading`）、无工作区空态（`empty`）、断线横幅（`error`）、认证失败横幅（`authfail`）、搜索无匹配（`submitting`）、工作区选项弹层（`options`） | `B1-10-host-workspaces-<theme>.png`<br>`B1-10-host-workspaces-<theme>-loading.png`<br>`B1-10-host-workspaces-<theme>-empty.png`<br>`B1-10-host-workspaces-<theme>-error.png`<br>`B1-10-host-workspaces-<theme>-authfail.png`<br>`B1-10-host-workspaces-<theme>-submitting.png`<br>`B1-10-host-workspaces-<theme>-options.png`<br>`B1-10-host-workspaces-<theme>-w320.png`<br>`B1-10-host-workspaces-<theme>-spec.png` |
| B1-11 | 会话页（HM-F04） | `app/h/[hostId]/session/[worktreeId].tsx`、`src/session/MobileSessionHeader.tsx`、`MobileSessionCommandDock.tsx`、`src/terminal/*` | `HdsNavDestination`（`IMMERSIVE`）、原生会话标签条、`ArkWeb`（xterm.js 独立深色终端区）、原生横向滚动快捷键行、原生回复输入区 `composer`（薄材质外框）；标签条高 `44 vp`，键帽高 `34 vp` `radius_control`，`composer` 最小高 `48 vp` `radius_floating` | `terminal_bg`、`bg_base`、`bg_raised`、`translucent_fill`、`border_subtle`、`floating_card_border`、`composer_surface/border/control`、`surface_bright`、`status_green/amber`、`accent_blue`、`agent_*`、`text_*`、`radius_floating/control/pill`、`space_*` | 正常（`normal`）、连接与标签加载（`loading`）、无打开标签空态（`empty`）、断线横幅（`error`）、发送提交中（`submitting`）、Live 实时输入模式（`live`） | `B1-11-session-<theme>.png`<br>`B1-11-session-<theme>-loading.png`<br>`B1-11-session-<theme>-empty.png`<br>`B1-11-session-<theme>-error.png`<br>`B1-11-session-<theme>-submitting.png`<br>`B1-11-session-<theme>-live.png`<br>`B1-11-session-<theme>-w320.png`<br>`B1-11-session-<theme>-spec.png` |
| B1-12 | 会话标签长按菜单（HM-F04） | `src/session/tabs/MobileTerminalTabActionSheet.tsx`、`mobile-bulk-close-sheet-actions.ts`、`MobileSessionTabStopConfirm.tsx` | `Menu` + 厚材质（锚定会话标签）、`ImmersiveDialog`（批量关闭二次确认对话框）；菜单宽 `≥ 232 vp`、项高 `44 vp` `radius_surface` 16，对话框 `radius_floating` 24 | `sheet_surface`、`sheet_group`、`floating_card_border`、`translucent_fill`、`status_red`、`on_status_red`、`text_primary/secondary`、`radius_surface/floating/control` | 标签长按菜单正常（`normal`）、批量关闭确认对话框（`confirm`）；依托会话页存在，无独立加载/空/断线态 | `B1-12-tab-menu-<theme>.png`<br>`B1-12-tab-menu-<theme>-confirm.png`<br>`B1-12-tab-menu-<theme>-spec.png` |
| B1-13 | 终端文字大小弹层（HM-F04） | `src/session/MobileSessionTextSizeSheet.tsx`、`src/terminal/preferences/settings/TerminalFontSettings.tsx` | `bindSheet` + 厚材质（不遮暗背景终端，实时预览列数）、`Slider`、`List` + `ListItemGroup`；弹层头 `52 vp`，行最小高 `48 vp`，滑块 `24×24 vp` | `sheet_surface`、`sheet_group`、`floating_card_border`、`accent_blue`、`on_accent`、`translucent_fill`、`text_*`、`radius_surface` | 正常实时预览（`normal`）；纯本地字号调节弹层，无异步加载/空/错误态 | `B1-13-text-size-<theme>.png`<br>`B1-13-text-size-<theme>-spec.png` |
| B1-14 | 通知开启引导 / 通知设置（HM-F05） | `app/notification-opt-in.tsx`、`app/notifications.tsx`、`src/settings/notification-settings-screen.tsx`、`NotificationDeliverySection.tsx`、`notification-display-test.tsx` | `HdsNavDestination`（`IMMERSIVE`）、`List` + `ListItemGroup`、`Toggle`；引导态复用 `B1-02` 步骤 2；开关 `44×26 vp`，行最小高 `48 vp` | `grouped_page`、`sheet_group`、`border_subtle`、`accent_blue`、`on_accent`、`translucent_fill`、`status_red`、`text_*`、`radius_surface/pill`、`space_md/lg` | 已开启含投递规则正常（`normal`）、开启引导页（`optin`）、读取加载（`loading`）、未开启收起态（`empty`）、测试通知发送中（`submitting`）、系统禁用/保存失败（`error`） | `B1-14-notifications-<theme>.png`<br>`B1-14-notifications-<theme>-optin.png`<br>`B1-14-notifications-<theme>-loading.png`<br>`B1-14-notifications-<theme>-empty.png`<br>`B1-14-notifications-<theme>-submitting.png`<br>`B1-14-notifications-<theme>-error.png`<br>`B1-14-notifications-<theme>-spec.png` |
| B1-15 | 设置首页（HM-F15） | `app/settings.tsx`、`src/settings/settings-menu-screen.tsx`、`mobile-settings-menu-items.ts` | `HdsNavDestination`（`IMMERSIVE`）、`List` + `ListItemGroup`（三组卡片）；图标块 `28×28 vp` `radius_tile` 10，行最小高 `48 vp` | `grouped_page`、`sheet_group`、`bg_raised`、`border_subtle`、`text_*`、`radius_surface/tile`、`space_lg/xl` | 正常（`normal`）；本地静态导航页，无加载/空/错误态 | `B1-15-settings-<theme>.png`<br>`B1-15-settings-<theme>-en.png`<br>`B1-15-settings-<theme>-spec.png` |
| B1-16 | 外观与语言设置（HM-F15） | `app/appearance-settings.tsx`、`src/settings/appearance-settings-screen.tsx`、`ui-language-settings-section.tsx` | `HdsNavDestination`（`IMMERSIVE`）、`SegmentButton`、`List` + `ListItemGroup`（语言单选行）；分段高 `36 vp` `radius_control` 12，行高 `48 vp` | `grouped_page`、`sheet_group`、`bg_base`、`border_subtle`、`translucent_fill`、`accent_blue`、`text_*`、`radius_surface/control`、`space_md/lg` | 正常（`normal`）；本地即时切换页，无加载/空/错误态 | `B1-16-settings-appearance-<theme>.png`<br>`B1-16-settings-appearance-<theme>-spec.png` |
| B1-17 | 终端设置（含字体预览）（HM-F15） | `app/terminal-settings.tsx`、`app/terminal-font-settings.tsx`、`src/terminal/preferences/settings/*` | `HdsNavDestination`（`IMMERSIVE`）、终端预览块、`List` + `ListItemGroup`、`Slider`、`SegmentButton`；预览高 `90 vp` `radius_surface` 16 | `grouped_page`、`sheet_group`、`terminal_bg`、`bg_base`、`border_subtle`、`translucent_fill`、`accent_blue`、`on_accent`、`text_*`、`radius_surface/control` | 正常（`normal`）、未配对电脑空态（`empty`）；本地设置无异步加载/错误态 | `B1-17-settings-terminal-<theme>.png`<br>`B1-17-settings-terminal-<theme>-empty.png`<br>`B1-17-settings-terminal-<theme>-spec.png` |
| B1-18 | 终端按键设置（HM-F15） | `app/terminal-keys.tsx`、`src/terminal/shortcuts/settings/TerminalShortcutSettings.tsx` | `HdsNavDestination`（右上排序图标按钮）、`List` + `ListItemGroup`（支持左滑移除与拖拽排序）、`Toggle`；行高固定 `48 vp` | `grouped_page`、`sheet_group`、`border_subtle`、`translucent_fill`、`accent_blue`、`on_accent`、`text_*`、`radius_surface/pill`、`space_md/lg` | 正常（`normal`）、拖拽排序编辑态（`reorder`）；本地配置无异步加载/错误态 | `B1-18-settings-keys-<theme>.png`<br>`B1-18-settings-keys-<theme>-reorder.png`<br>`B1-18-settings-keys-<theme>-spec.png` |
| B1-19 | 故障排查与问题详情（HM-F15） | `app/troubleshoot.tsx`、`app/troubleshoot-issue.tsx`、`src/diagnostics/troubleshoot-view.tsx` | `HdsNavDestination`（`IMMERSIVE`）、`List` + `ListItemGroup`；状态图标 `18 vp`，行最小高 `48 vp` | `grouped_page`、`sheet_group`、`border_subtle`、`status_green/red`、`accent_blue`、`text_*`、`radius_surface`、`space_md/lg` | 正常全通过（`normal`）、运行检查加载/提交中（`loading`）、未配对主机空态（`empty`）、检查未通过错误（`error`）、常见问题详情子页（`issue`） | `B1-19-settings-troubleshoot-<theme>.png`<br>`B1-19-settings-troubleshoot-<theme>-loading.png`<br>`B1-19-settings-troubleshoot-<theme>-empty.png`<br>`B1-19-settings-troubleshoot-<theme>-error.png`<br>`B1-19-settings-troubleshoot-<theme>-issue.png`<br>`B1-19-settings-troubleshoot-<theme>-spec.png` |
| B1-20 | 关于（HM-F15） | `app/about.tsx`、`src/settings/about-screen.tsx`、`assets/icon.png` | `HdsNavDestination`（`IMMERSIVE`）、`Image`（App 图标 `72×72 vp` `radius_surface` 16）、`List` + `ListItemGroup` | `grouped_page`、`sheet_group`、`border_subtle`、`status_red`、`text_*`、`text_title`、`radius_surface`、`space_lg` | 正常（`normal`）、打开外部链接失败错误（`error`）；静态信息页无加载/空态 | `B1-20-settings-about-<theme>.png`<br>`B1-20-settings-about-<theme>-error.png`<br>`B1-20-settings-about-<theme>-spec.png` |
| B1-21 | 连接日志（HM-F02、F15） | `app/connection-log.tsx`、`src/diagnostics/connection-diagnostics-screen.tsx`、`connection-diagnostics-view.tsx` | `HdsNavDestination`（`IMMERSIVE`）、主机选择胶囊、`List`（`12 fp` 等宽事件流）、`Button`；胶囊高 `32 vp`，按钮高 `44 vp` | `grouped_page`、`sheet_group`、`bg_raised`、`border_subtle`、`status_green/amber/red`、`text_*`、`radius_pill/surface/control`、`space_*` | 正常事件流（`normal`）、读取持久化日志加载（`loading`）、无连接事件空态（`empty`）、发送诊断报告提交中（`submitting`）、发送失败错误（`error`） | `B1-21-settings-log-<theme>.png`<br>`B1-21-settings-log-<theme>-loading.png`<br>`B1-21-settings-log-<theme>-empty.png`<br>`B1-21-settings-log-<theme>-submitting.png`<br>`B1-21-settings-log-<theme>-error.png`<br>`B1-21-settings-log-<theme>-spec.png` |
| B1-22 | 协议不兼容拦截页（HM-F16） | `src/components/host-connection/ProtocolBlockScreen.tsx`、`HostProtocolGate.tsx`、`HostUpdateNotice.tsx` | `NavDestination` 全屏拦截页（无返回栏，防绕过）、卡片 + `Button`；卡片 `radius_surface` 16、内距 `16 vp`，按钮高 `44 vp` | `bg_base`、`bg_panel`、`bg_raised`、`border_subtle`、`surface_bright`、`text_*`、`text_title/body/meta`、`radius_surface/control`、`space_*` | 手机端过旧拦截（`normal`）、握手兼容性检查加载（`loading`）、工作区缓存过旧重连（`empty`）、桌面端过旧拦截（`error`） | `B1-22-protocol-block-<theme>.png`<br>`B1-22-protocol-block-<theme>-loading.png`<br>`B1-22-protocol-block-<theme>-empty.png`<br>`B1-22-protocol-block-<theme>-error.png`<br>`B1-22-protocol-block-<theme>-spec.png` |

### 专项校验设计稿速查

| 校验维度 | 覆盖页面与原因 | 文件清单 |
| --- | --- | --- |
| **320 vp 窄屏防溢出校验**（2 页 × 浅/深） | 选信息密度最高的两页：主机工作区页（`B1-10`）与终端会话页（`B1-11`） | `B1-10-host-workspaces-light-w320.png`、`B1-10-host-workspaces-dark-w320.png`<br>`B1-11-session-light-w320.png`、`B1-11-session-dark-w320.png` |
| **不支持沉浸光感降级版**（2 页 × 浅/深） | 按要求覆盖首页框架（`B1-06`）与底部半模态弹层（`B1-03` 粘贴配对码），验证实色 + `border_subtle` 细线回退 | `B1-06-home-frame-light-nomaterial.png`、`B1-06-home-frame-dark-nomaterial.png`<br>`B1-03-pair-code-light-nomaterial.png`、`B1-03-pair-code-dark-nomaterial.png` |
| **英文版文案长度校验**（3 页 × 浅/深） | 选英文易超长的 3 页：首次引导长句（`B1-02`）、首页动态 + 底部 5 Tab `Automations` 宽度（`B1-07`）、设置首页（`B1-15`） | `B1-02-onboarding-light-en.png`、`B1-02-onboarding-dark-en.png`<br>`B1-07-feed-light-en.png`、`B1-07-feed-dark-en.png`<br>`B1-15-settings-light-en.png`、`B1-15-settings-dark-en.png` |

---

## 2. 令牌缺口（已于 2026-12-02 按建议值补入 DESIGN.md 第 3 节；`terminal_fg` 取 `#c0caf5`）

绘制过程中严格只引用 `DESIGN.md` 第 3 节已有令牌，未自创业务色值。以下语义场景在现行令牌表中缺少独立定义，提议在用户审核后补入 `DESIGN.md` 第 3 节：

| 提议令牌名 | 触发页面与位置 | Android 现状值 | 缺失影响 | 建议浅色值 / 深色值 |
| --- | --- | --- | --- | --- |
| `overlay_scrim` | `B1-03 / 09 / 10 / 12`：半模态 `bindSheet`、居中对话框、弹出菜单背后的模态遮罩 | `rgba(0, 0, 0, 0.55)`（`bottom-drawer-styles.ts`） | 现行表无背景遮罩令牌，实施时易硬编码黑透色值 | 浅色 `rgba(0,0,0,0.40)` / 深色 `rgba(0,0,0,0.55)` |
| `on_status_amber` | `B1-06 / 07`：`HdsTabs` 角标与主机行待处理数胶囊的前景数字 | `#000000`（`MobileHomeTabBar.tsx` line 168） | `DESIGN.md` 第 5 节写明“`status_amber` 底、黑字”，但第 3.3/3.4 节无对应前景令牌（深色下若误取 `text_primary` 会变成白字导致对比度不足） | 浅色 `#0a0a0a` / 深色 `#0a0a0a` |
| `camera_scrim` / `camera_reticle_border` | `B1-04`：扫码配对相机预览层暗底、四角取景框与底部磨砂胶囊 | `#000000`、`rgba(255,255,255,0.70)`、`rgba(255,255,255,0.16)` | 相机实景叠层不随浅/深色翻转，现行表仅可借用 `start_window_bg` 与 `on_accent` | 固定色：`#000000`、`rgba(255,255,255,0.70)` |
| `status_amber_tint` / `status_red_tint` | `B1-06 / 10 / 11`：断线警告横幅与认证失败横幅底色 | 动态透明度混合 | 第 3.4 节仅定义了 `agent_question_tint`，未给 `status_amber` 与 `status_red` 横幅定义语义浅底色 | 浅色 `rgba(202,138,4,0.12)`、`rgba(228,0,20,0.10)` / 深色 `rgba(234,179,8,0.14)`、`rgba(255,101,104,0.14)` |
| `terminal_fg` | `B1-11 / 17`：终端独立深色表面（`terminal_bg: #1a1b26`）上的默认浅色前景字 | xterm 主题色（`#c0caf5` / `#fafafa`） | 浅色主题下 `text_primary` 为深色 `#0a0a0a`，不可用于固定的 `terminal_bg` 表面 | 两主题同值 `#e3e3e3` 或 `#c0caf5` |

---

## 3. 与 Android 版的有意差异及原因

| 序号 | 位置 | Android 版表现 | 鸿蒙版设计稿表现 | 依据与原因 |
| --- | --- | --- | --- | --- |
| 1 | 首页底部 5 Tab（`B1-06 / 07 / 08`） | 贴底通栏（高 52pt + 顶部 `borderSubtle` 细线） | `HdsTabs` 悬浮胶囊底栏（`barOverlap(true)` + `ADAPTIVE` 沉浸光感 + `adaptToHandedness` 智感握姿），列表延伸到底栏下方透出磨砂；不支持设备降级回贴底实色 + 细线 | 用户核心诉求、`decisions.md` D-001、`DESIGN.md` 第 4、5 节 |
| 2 | 一级与二级页标题栏（全局） | 自定义 `MobileHomeTabHeader` / `NavBar`（52pt 实色底 + 底细线） | 一级页用 `HdsNavigation`（`ADAPTIVE` + 滚动渐变模糊 `GRADIENT_BLUR`）；二级页用 `HdsNavDestination`（`IMMERSIVE` 材质，关闭滚动模糊） | `DESIGN.md` 第 4、5 节，对齐鸿蒙系统原生导航规范 |
| 3 | 危险操作二次确认（`B1-09` 移除主机、`B1-12` 批量关闭标签） | `ConfirmModal.tsx` 放在底部抽屉 `BottomDrawer` 内 | 居中模态 `ImmersiveDialog`（圆角 `radius_floating` 24 vp + 厚材质注入，危险按钮 `status_red`） | `DESIGN.md` 第 5、8 节明确映射“确认对话框 → 自定义对话框 + 材质，圆角 `radius_floating`” |
| 4 | 主机与标签长按菜单（`B1-09`、`B1-12`） | 底部 `ActionSheetModal` 抽屉 | 鸿蒙原生弹出 `Menu` + 厚材质注入（`radius_surface` 16 vp，保留主机名与连接路径信息抬头，危险项 `status_red`） | `DESIGN.md` 第 5 节明确映射“`⋯`菜单与长按菜单 → `Menu` + 材质” |
| 5 | 粘贴配对码输入框（`B1-03`） | 弹层内无描边分组行 | 显式加 `1 vp` `input_border`（`#737373`）描边 | `DESIGN.md` 第 3.2、5、9 节输入框边界对比度 `≥ 3:1` 硬性要求 |
| 6 | 会话页标签切换区（`B1-11`） | 手机竖屏仅在顶栏显示当前标签标题 + 右侧标签计数按钮（点开侧栏抽屉） | 在标题栏下方保留 `44 vp` 原生横向会话标签条，同时保留顶栏右侧标签计数入口 | `DESIGN.md` 第 5 节（“上方会话标签条……为原生 ArkUI”）与第 10.2 节页面构成要求 |
| 7 | 关于页与协议拦截页渠道（`B1-20`、`B1-22`） | 含 Google Play 安装来源检测、GitHub APK 自更新卡片及 Play/App Store 链接 | 移除 Play / APK 自更新专有项；协议拦截更新文案按鸿蒙分发渠道示意 | `PRD.md` 第 4 节明确排除 Android 专有安装来源与 APK 自更新 |
| 8 | 首页断线状态（`B1-06` error） | 含 Orca 版本更新横幅（Android 自更新） | 保留断线重连横幅；应用更新横幅不在 M1 实现，M6 按鸿蒙分发渠道处理 | `PRD.md` 第 4 节排除 Android 自更新；DESIGN.md 第 10.3 节偏差记录 |
| 9 | 粘贴配对码弹层（`B1-03`） | —（新增设计） | 弹层使用 `sheet_surface` 实色；未在系统 `bindSheet` 上额外叠加厚材质 | M1-03 实现记录；设计稿要求 `bindSheet` + 厚材质，待用户确认是否调整 |
| 10 | 扫码配对流程（`B1-04`） | Android 扫码后直接连接，含提交中/已连接反馈 | 扫码结果进入 `B1-05` 配对确认，由确认页连接；`B1-04` 的 submitting/paired 状态不使用，error 用于相机启动失败 | M1-04 计划“扫码、结果交给配对确认”；DESIGN.md 第 10.3 节偏差记录 |
| 11 | 主机菜单与编辑（`B1-09`） | 含网络诊断、主机操作菜单图标、Orca 版本/已是最新 | 菜单项“网络诊断”为 M2 占位；菜单图标使用系统符号近似；Mock 无 `appVersion` 时版本显示“—”与“主机未提供版本信息” | M1-05 实现记录；真实桌面可显示版本 |
| 12 | 协议拦截（`B1-22`） | 含加载、工作区缓存刷新、手机/桌面过旧四态 | 已实现手机过旧、桌面过旧；加载与工作区缓存刷新状态未实现；“前往更新”为 M6 渠道占位 | M1-05 实现记录；PRD 未要求 M1 实现缓存刷新 |
| 13 | 动态 Tab（`B1-07`） | 含 Bots 区 | 未实现 Bots 区（M1-06 无 bots 数据/范围）；活跃 agent 与电脑区已接真实 worktree.ps | M1-06 实现记录；bots 能力后续里程碑 |
| 14 | 智能体/主机工作区（`B1-08`、`B1-10`） | 含清除/标记已读、更多菜单、工作区选项弹层、筛选/新建 | 清除/标记已读/更多菜单/选项弹层/新建为占位；按电脑筛选已实现；底部筛选图标已实现；3s 轮询替代 clientEvents 订阅 | M1-06 实现记录；写操作与事件流后续里程碑 |

---

## 4. 文案待确认清单

以下文案因 Android 源码硬编码英文、`zh.json` 缺译、或鸿蒙生态适配新增，设计稿中已做意译/拟稿处理，需在实施落地前确认：

| 涉及页面 | 代码位置或 i18n Key | Android 英文原文 / 现状 | 设计稿暂用中文文案 | 原因说明 |
| --- | --- | --- | --- | --- |
| `B1-06 / 07` 首页主机行 | `src/worktree/catalog/home-worktree-info.ts` | 硬编码 `{{n}} worktrees · {{m}} active`、`Worktree list unavailable` | `3 个工作区 · 1 个活跃`、`工作区列表不可用` | Android 未走 `i18n`，中文环境下会直接混出英文 |
| `B1-09` 主机菜单连接路径 | `src/transport/connection/mobile-connection-path-label.ts` | 硬编码 `'Orca Relay'`（同文件的 `'Direct · LAN'` 已译 `'直连 · LAN'`） | 保持专有名 `Orca Relay`（与 `PRODUCT.md` 第 5 节术语一致） | 确认是否保留英文专有名 `Orca Relay` |
| `B1-22` 协议拦截（桌面过旧） | `components.protocolBlockScreen.desktopUpdateFeature` | `"This phone needs a newer Orca there. On the computer, open Orca and check for updates."` | `这部手机需要电脑上有更新版本的 Orca。请在电脑上打开 Orca 并检查更新` | `en.json` 有定义，**`zh.json` 缺失该词条** |
| `B1-22` 协议拦截（手机过旧） | `components.protocolBlockScreen.*` | 仅有 `App Store` / `Google Play` / `GitHub Releases` 三组词条 | `此主机需要更新版本的 Orca Mobile。请前往华为应用市场更新 Orca Mobile，然后重新连接此主机`；按钮 `前往更新` | 鸿蒙分发渠道新增词条，随发布方式定稿 |
| `B1-22` 协议检查加载态 | `HostProtocolGate.tsx`（仅 a11y `"Checking host compatibility"`） | `"Checking host compatibility"` | `正在检查协议兼容性…` | 补齐加载态可视提示 |
| `B1-12` 会话标签长按菜单 | `DESIGN.md` 第 10.2 节指定项 | Android 仅有 `关闭标签页`、`关闭其他标签页`，无左/右关闭 key | `关闭左侧标签页` / `关闭右侧标签页`（英：`Close tabs to the left` / `right`） | `DESIGN.md` 要求项超出 Android 现有词条 |
| `B1-03` 粘贴配对码弹层右上角 | `TextInputModal.tsx` 默认 `common.save` | `"Save"` / `"保存"` | 沿用 Android 现行词条 `保存` | 按钮动作实为校验并连接配对，是否改为 `配对` / `连接` 待确认 |
| `B1-11` 会话页空标签态 | 会话页 `0` 标签空态 | Android 回退显示工作区名 | `暂无打开的会话标签页` / `暂无运行中的终端` / `新建终端` | 补齐会话页完整空状态引导 |
| `B1-21` 连接日志页 | `connection-diagnostics-view.tsx` | 内部事件行（如 `Relay: pairing candidate started`）为英文原文；无独立发送失败文案 | 事件行保持英文原文；失败提示拟为 `诊断报告发送失败，请重试` | 保持排障日志与桌面源码可检索一致 |

---

## 5. 需要用户决定的问题

进入批次 2 或工程规划前，请确认以下 5 项设计裁决（均不阻断本次批次 1 审稿）：

1. **配对时是否需要手动选择“Relay / 局域网”连接方式（`B1-03`）？**
   - *核查事实*：Android 版配对时并无“Relay / 局域网”手动切换控件（`app/pair.tsx` 仅为深链中转页），而是从配对码中同时读取局域网地址与 Relay 信息并行竞速连接；配对后才在“编辑主机”（`B1-09`）修改直连地址。
   - *建议*：**沿用 Android 自动竞速机制**，不在配对页增加手动模式选择器，避免增加首次配对心智负担。
2. **“通知”页面的形态定位（`B1-14`，关联 HM-F05）？**
   - *核查事实*：`DESIGN.md` 第 10.2 节写“通知开启引导、通知列表（`app/notification-opt-in.tsx`、`app/notifications.tsx`）”，但核查 Android 源码确认 `app/notifications.tsx` 实为**通知开关 + 投递规则 + 发送测试通知**的设置页，历史通知由系统通知中心承载，应用内无历史通知收件箱。
   - *建议*：**与 Android 版一致**，按 `B1-14` 实现通知开启引导与通知设置/测试页，不另建应用内通知收件箱（且若 R-05 推送网关暂不支持鸿蒙，按 D-002 降为前台连接内状态提醒）。
3. **会话页顶部标签条与“关闭左侧 / 右侧标签页”（`B1-11`、`B1-12`）？**
   - *核查事实*：`DESIGN.md` 规定显示原生会话标签条及长按“关闭、关闭其他、左侧、右侧”，而 Android 现行代码在手机竖屏只保留顶栏右侧标签计数入口（点开侧栏）且仅支持“关闭 / 关闭其他”。
   - *建议*：**保留本稿的顶部横向标签条**（高频切换工作区多终端更直观）；长按菜单是否保留“关闭左侧 / 右侧”（桌面 RPC 是否支持或由端侧逐个关闭）请在协议核对阶段一并拍板。
4. **首期设置首页与首页底栏中 P1 / P2 入口的展示策略（`B1-06`、`B1-15`）？**
   - *核查事实*：首页底部 5 Tab 含批次 3 的 `Bots / 使用情况 / 自动化`；设置首页含批次 2/3 的 `聊天 / 语音 / 浏览器`。
   - *建议*：按 `decisions.md` D-002（“P2 只画入口与空态”），首页 5 Tab 保持完整 5 项不变以稳定肌肉记忆；设置首页中的“语音 / 浏览器”首期可先隐藏或点击提示“后续版本支持”，请确认偏好。
5. **鸿蒙版品牌包名、图标沿用与目标分发渠道（`B1-01 / 20 / 22`）？**
   - *影响*：决定启动页/桌面图标是否正式使用 Android 版 `assets/icon.png`，以及协议不兼容拦截页（`B1-22`）引导前往“华为应用市场（AppGallery）”还是内部下载页。（已于 2026-12-06 按 `D-008` 拍板并在 M6-01 落地。）

---

## 6. 批次 2 / 3 与 M7 页面实施依据及偏差台账（D-009）

- **状态核实（2026-12-07）**：本目录仅包含批次 1（`B1-01` 至 `B1-22`）230 张 PNG 设计稿；**批次 2、3 设计稿从未启动**（旧版 `docs/PLAN-ROADMAP.md` §4 曾误记“设计稿批次 2 已覆盖”，现已统一修正）。
- **M7 UI 实施依据（[decisions.md](../decisions.md) `D-009`）**：
  - M7 的 P1（`HM-F06`/`F08`/`F09`/`F10`/`F12`）与 P2（`HM-F07`/`F11`/`F13`/`F14`）页面不等待出图，直接以 `../../mobile/` 对应页面布局、信息层级与状态机为参照；
  - 视觉样式严格引用 [DESIGN.md](../../DESIGN.md) 第 3 节令牌资源与第 5 节 HDS 组件映射（`HdsNavigation` / `HdsNavDestination` / `HdsTabs` / `bindSheet` / `Menu` / `ImmersiveDialog` + `MaterialUtil` 无材质降级），禁止硬编码业务色值；
  - 每项含 UI 产出的 M7 任务完成后，必须将相对 Android 源码的有意鸿蒙适配与平台差异同步登记在下表及 [PLAN-M7.md](../plans/PLAN-M7.md) §10.2。

| M7 任务 | 页面 / 模块 | Android 参照源文件 | 鸿蒙适配表现与令牌依据 | 差异原因 | 批准状态 |
| --- | --- | --- | --- | --- | --- |
| 待 M7 实施后逐页追加 | — | — | — | — | — |

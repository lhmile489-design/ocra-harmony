# 全局 UI 设计契约：Orca 鸿蒙版

> 状态：v0.1 设计准则与令牌已定稿，可交设计 agent 绘制设计稿；设计稿未出，未经用户审核。
> 依据：用户 2026-12-01 要求“UI 与安卓版基本一致，组件可用鸿蒙组件（如沉浸光感 Tab）”；迁移路线见 [docs/decisions.md](docs/decisions.md) D-001、首期范围见 D-002。
> 整理日期：2026-12-01。令牌数值取自 Android 版 `../../mobile/src/theme/mobile-theme.ts`（其注释说明它对齐桌面 `main.css`）。

## 1. 设计来源与范围

| 项目 | 内容 |
| --- | --- |
| 需求依据 | [docs/PRD.md](docs/PRD.md) v0.1，首期 HM-F01–F05、F15、F16 |
| 视觉参照（事实来源） | Android 版界面 `../../mobile/app/`、`../../mobile/src/`；主题 `../../mobile/src/theme/`；orca 视觉规范 `../../docs/STYLEGUIDE.md`；静态示意 `../../mobile/mock-homepage.html`、`../../mobile/mock-tasks.html` |
| 鸿蒙组件依据 | 项目技能 `.claude/skills/harmonyos-immersive-light/`（HDS 沉浸光感，API 26）、`harmonyos-arkui-app-architecture/` |
| 设计稿位置 | [docs/design/](docs/design/README.md)（批次 1 v0.1，2026-12-01，任务 DS-01；**用户 2026-12-02 审核通过**，是页面开发的强制依据，见第 10.3 节） |
| 设备 | 首期仅手机（工程 `deviceTypes: phone`），竖屏为主；平板、折叠屏不在本期 |
| 主题 | 浅色、深色两套，默认跟随系统，可在设置中切换（与 Android 版一致） |

具体页面构成看设计稿；跨页面共用规则看本文件。业务规则看 PRD，协议字段看 [docs/API.md](docs/API.md)。图文冲突先报告，不自行裁决。

## 2. 设计方向与准则

一句话：**信息架构、文案、色彩、密度沿用 Android 版；系统级容器与材质换成鸿蒙 HDS 组件。**

1. **结构一致**：页面层级、入口位置、操作顺序、文案与 Android 版一致；用户从 Android 换到鸿蒙不需要重新学习。
2. **组件鸿蒙化**：导航栏、底部 Tab、弹层、菜单、对话框使用 HDS / ArkUI 原生组件，并接入沉浸光感（第 5 节映射表）。不在鸿蒙上手绘 Android / iOS 风格的同类控件。
3. **颜色以令牌为准**：只用第 3 节语义令牌，不新增色值；材质组件的着色也取令牌。不支持沉浸光感的设备降级为对应令牌的实色背景。
4. **状态优先**：这是遥控器，首要任务是让人一眼看到“哪个 agent 需要我”。需要处理的状态（Needs you）用橙色系，进行中用琥珀色，完成用绿色，失败用红色，颜色之外必须有图形或文字区分。
5. **克制**：沉浸光感只用于浮在内容之上的层（标题栏、悬浮 Tab、底部工具条、弹层、菜单）。列表行、卡片、终端区域不加材质、不加装饰性渐变。
6. **终端是独立表面**：终端区域在浅色、深色主题下都使用固定的深色终端背景，不跟随 App 主题。
7. **单手可达**：高频操作（Tab、新建、回复输入、终端快捷键）放在屏幕下半部；悬浮 Tab 开启“智感握姿”自适应（设备支持时）。

明确禁止：自定义品牌渐变背景、表情符号做图标、未定义的阴影层级、在列表内容区使用模糊。

## 3. 设计令牌

### 3.1 命名与落地

- 设计稿使用下表“令牌”列的名字；实现时同名写入 `entry/src/main/resources/base/element/color.json`（浅色）与 `entry/src/main/resources/dark/element/color.json`（深色），代码以 `$r('app.color.xxx')` 引用。
- 尺寸写入 `float.json`。单位：长度用 vp，字号用 fp（与 Android 版的 dp / sp 一一对应，数值不变）。
- 本次只定义令牌，不修改工程资源文件；资源落地属于实施任务，须经计划放行。
- 2026-12-02 按用户确认补入设计稿提出的令牌：`terminal_fg`、`overlay_scrim`、`camera_scrim`、`camera_reticle_border`、`on_status_amber`、`status_amber_tint`、`status_red_tint`（来源 [docs/design/README.md](docs/design/README.md) 第 2 节建议值；`terminal_fg` 的两个候选值中取 Android 版实际使用的 `#c0caf5`，依据 `mobile/src/terminal/terminal-webview-html/theme.ts`）。
- 设计稿渲染时，这几处用的是近似色：终端字 `#fafafa`、遮罩 `start_window_bg` 52% 透明。实现以本表令牌为准，不算偏离设计稿。

### 3.2 颜色：界面表面

| 令牌 | 用途 | 浅色 | 深色 |
| --- | --- | --- | --- |
| `bg_base` | 页面底色 | `#ffffff` | `#0a0a0a` |
| `bg_panel` | 次级面板 | `#fafafa` | `#171717` |
| `bg_raised` | 抬升块、未选中的填充控件 | `#f5f5f5` | `#262626` |
| `border_subtle` | 分隔线、卡片描边 | `#e5e5e5` | `rgba(255,255,255,0.07)` |
| `editor_surface` | 文件预览、编辑区 | `#ffffff` | `#1e1e1e` |
| `sheet_surface` | 底部弹层底 | `#f5f5f5` | `#171717` |
| `sheet_group` | 弹层内分组卡片 | `#ffffff` | `#262626` |
| `grouped_page` | 分组列表页（设置）底色 | `#f5f5f5` | `#0a0a0a` |
| `translucent_fill` | 关闭态开关、弹层内选中段、按压填充 | `rgba(120,120,128,0.16)` | `rgba(120,120,128,0.36)` |
| `floating_card_border` | 浮动卡片细描边 | `rgba(10,10,10,0.14)` | `rgba(250,250,250,0.16)` |
| `card_pill_fill` | 卡片上的小胶囊按钮 | `rgba(120,120,128,0.16)` | `#262626` |
| `input_border` | 输入框描边（对比度 3:1） | `#737373` | `#737373` |
| `choice_border` | 未选中选项描边 | `rgba(0,0,0,0.44)` | `rgba(255,255,255,0.34)` |
| `choice_selected_fill` | 选中选项底色 | `rgba(20,118,56,0.06)` | `rgba(134,239,172,0.08)` |
| `terminal_bg` | 终端背景（两主题相同） | `#1a1b26` | `#1a1b26` |
| `start_window_bg` | 启动页背景（Android 闪屏色） | `#111111` | `#111111` |
| `terminal_fg` | 终端默认前景字（两主题相同，取 Android 版 xterm 主题 `foreground`） | `#c0caf5` | `#c0caf5` |
| `overlay_scrim` | 弹层、对话框、弹出菜单背后的模态遮罩 | `rgba(0,0,0,0.40)` | `rgba(0,0,0,0.55)` |
| `camera_scrim` | 扫码相机预览层的暗底（两主题相同） | `#000000` | `#000000` |
| `camera_reticle_border` | 扫码取景框四角线（两主题相同） | `rgba(255,255,255,0.70)` | `rgba(255,255,255,0.70)` |

### 3.3 颜色：文字与操作

| 令牌 | 用途 | 浅色 | 深色 |
| --- | --- | --- | --- |
| `text_primary` | 主文字 | `#0a0a0a` | `#fafafa` |
| `text_secondary` | 次要文字 | `#696969` | `#acacac` |
| `text_muted` | 弱化文字、未选中 Tab | `#696969` | `#898989` |
| `surface_bright` | 主要操作按钮填充 | `#171717` | `#e5e5e5` |
| `accent_blue` | 强调色、链接、选中 | `#225be3` | `#3276f2` |
| `on_accent` | 强调色上的文字 | `#ffffff` | `#ffffff` |
| `create_action_fill` | 列表页悬浮新建按钮 | `#171717` | `#3276f2` |
| `on_create_action_fill` | 新建按钮图标 | `#ffffff` | `#ffffff` |
| `on_status_amber` | `status_amber` 底上的文字（Tab 角标、待处理数胶囊） | `#0a0a0a` | `#0a0a0a` |

### 3.4 颜色：状态

| 令牌 | 用途 | 浅色 | 深色 |
| --- | --- | --- | --- |
| `status_green` | 成功、已连接 | `#147638` | `#86efac` |
| `status_amber` | 警告、连接中、Tab 角标底 | `#ca8a04` | `#eab308` |
| `status_red` | 错误、危险操作、认证失败 | `#e40014` | `#ff6568` |
| `on_status_red` | 红色填充上的文字 | `#ffffff` | `#450a0a` |
| `status_amber_tint` | 警告横幅底色（断线、重连） | `rgba(202,138,4,0.12)` | `rgba(234,179,8,0.14)` |
| `status_red_tint` | 错误横幅底色（认证失败） | `rgba(228,0,20,0.10)` | `rgba(255,101,104,0.14)` |
| `agent_question` | 需要你处理（Needs you）图标 | `#ea580c` | `#f97316` |
| `agent_question_text` | Needs you 标签文字 | `#c2410c` | `#fdba74` |
| `agent_question_tint` | Needs you 标签底色 | `rgba(234,88,12,0.12)` | `rgba(249,115,22,0.12)` |
| `merge_green` / `on_merge_green` | 合并按钮 | `#16a34a` / `#ffffff` | `#16a34a` / `#ffffff` |
| `status_purple` | 已合并 PR | `#9333ea` | `#d8b4fe` |
| `agent_working` | agent 运行中（转圈环） | `#eab308` | `#eab308` |
| `agent_done` | agent 完成 | `#10b981` | `#10b981` |
| `agent_failed` | agent 失败 | `#ef4444` | `#ef4444` |
| `agent_idle` | agent 空闲 | `rgba(115,115,115,0.4)` | `rgba(115,115,115,0.4)` |

### 3.5 颜色：聊天、代码与差异（P1 页面用，首期设计稿需覆盖）

| 令牌 | 浅色 | 深色 |
| --- | --- | --- |
| `chat_canvas` | `#ffffff` | `#161616` |
| `chat_panel` | `#fafafa` | `#262626` |
| `chat_user_surface` / `chat_user_border` | `#f5f5f5` / `rgba(10,10,10,0.07)` | `#262626` / `rgba(250,250,250,0.06)` |
| `chat_foreground_strong` | `#1e1e1e` | `#e3e3e3` |
| `composer_surface` / `composer_border` / `composer_control` | `#ffffff` / `rgba(10,10,10,0.11)` / `#f5f5f5` | `#1f1f1f` / `rgba(250,250,250,0.09)` / `#262626` |
| `skill_token` / `skill_token_surface` | `#1d4ed8` / `rgba(59,130,246,0.12)` | `#8ab4f8` / `rgba(59,130,246,0.2)` |
| `git_added` / `git_deleted` / `git_modified` | `#587c0c` / `#ad0707` / `#895503` | `#81b88b` / `#c74e39` / `#e2c08d` |
| `diff_added_bg` / `diff_deleted_bg` | `#dafbe1` / `#ffebe9` | `rgba(46,160,67,0.15)` / `rgba(248,81,73,0.13)` |
| `diff_added_gutter` / `diff_deleted_gutter` | `#aceebb` / `#ffcecb` | `rgba(63,185,80,0.3)` / `rgba(248,81,73,0.3)` |
| `diff_added_sign` / `diff_deleted_sign` | `#1a7f37` / `#cf222e` | `#3fb950` / `#f85149` |
| `diff_line_number` | `#6e7781` | `#6e7681` |
| `diff_fold_bg` / `diff_fold_gutter` / `diff_fold_text` | `#ddf4ff` / `rgba(84,174,255,0.4)` / `#0969da` | `rgba(56,139,253,0.1)` / `rgba(56,139,253,0.22)` / `#4493f8` |

代码高亮沿用 GitHub Primer 配色，完整值见 `mobile-theme.ts` 的 `syntax*` 字段，实现时照搬，设计稿只需示意。

### 3.6 间距

| 令牌 | 值（vp） | 用途 |
| --- | --- | --- |
| `space_xxs` | 2 | 同一组安静文字行之间 |
| `space_xs` | 4 | 图标与文字、紧凑间隙 |
| `space_sm` | 8 | 控件内间距、行内元素间 |
| `space_md` | 12 | 卡片内边距、列表行垂直内距 |
| `space_lg` | 16 | 页面左右边距、分组间距 |
| `space_xl` | 24 | 区块间距 |

不使用以上之外的间距值。

### 3.7 圆角

| 令牌 | 值（vp） | 用于 |
| --- | --- | --- |
| `radius_control` | 12 | 一切可点控件：按钮、图标按钮、输入框、选择器、分段控件、终端键帽 |
| `radius_pill` | 999 | 徽标、标签、状态胶囊、圆点、头像、圆形按钮 |
| `radius_surface` | 16 | 承载内容的容器：卡片、分组、弹层、横幅、代码块、菜单 |
| `radius_floating` | 24 | 浮在内容上的层：回复输入框（composer）、对话框 |
| `radius_tile` | 10 | 方形图标块 |
| `radius_mark` | 4 | 行内代码、复选框、小图标 |

嵌套形状保持同心：内层圆角 = 外层圆角 − 间隙，最小 4。HDS 组件（悬浮 Tab、标题栏、系统菜单）的形状由系统决定，不覆盖。

### 3.8 字体与字号

- 字体：系统默认字体（HarmonyOS Sans）；等宽文字用系统等宽字体，终端内字体由终端引擎设置。具体等宽字体名在实施时核实。
- 字号单位 fp，跟随系统字体大小缩放；系统字号放大到 1.3 倍以上时，一行放不下“标签 + 两个按钮”的布局改为换行（Android 版同规则）。

| 令牌 | 字号 / 字重 | 用途 |
| --- | --- | --- |
| `text_display` | 22 / 700 | 首页各 Tab 的大标题 |
| `text_title` | 18 / 600 | 页面内主标题、弹层标题 |
| `text_headline` | 16 / 600 | 卡片标题、重要行标题 |
| `text_body_large` | 15 / 500 | 列表行主文字 |
| `text_body` | 14 / 400 | 正文、输入内容 |
| `text_body_small` | 13 / 400 | 次要说明、行副标题（Android 版最常用） |
| `text_meta` | 12 / 500 | 时间、计数、元信息 |
| `text_caption` | 11 / 600 | 标签、角标数字 |

导航栏标题、Tab 文字由 HDS 组件的系统样式决定，不套用上表。

### 3.9 尺寸、反馈与动效

| 令牌 | 值 | 说明 |
| --- | --- | --- |
| `touch_min` | 44 vp | 最小点击高度；重要按钮 48 vp |
| `fab_size` | 56 vp | 悬浮新建按钮直径，距右 18 vp |
| `agent_dot_size` | 10 vp | 状态点外框；实心点 6 vp |
| `icon_size_tab` / `icon_size_row` / `icon_size_inline` | 24 / 20 / 16 vp | 图标尺寸 |
| `pressed_opacity` | 0.7 | 非 HDS 控件的按压态 |
| `disabled_opacity` | 0.4 | 禁用态 |
| `ease_out` | cubic-bezier(0.23, 1, 0.32, 1) | 进入与触摸反馈的缓动 |
| `duration_press_in` / `duration_press_out` | 90 / 160 ms | 按压缩放（图标缩到 0.88） |
| `duration_badge` | 140–160 ms | 角标出现与数字变化的弹跳 |

系统开启“减少动效”时：取消缩放、弹跳与转圈环旋转，只保留透明度变化。HDS 组件自带的材质与按压光效按系统行为，不额外叠加动画。

## 4. 沉浸光感使用规则

- 统一入口：所有材质通过一个能力探测工具（技能中的 `MaterialUtil` 模式）接入，业务页面不自行判断设备能力。
- 判定条件：API ≥ 26 且系统材质能力非空，才启用材质；否则降级。
- 材质档位：跟随系统（ADAPTIVE），首期不提供用户自选档位。

| 位置 | 组件 | 材质 | 不支持时的降级 |
| --- | --- | --- | --- |
| 一级列表页标题栏 | HdsNavigation | ADAPTIVE + 滚动渐变模糊 | `bg_base` 实色 + 底部 `border_subtle` 细线 |
| 二级页标题栏 | HdsNavDestination | IMMERSIVE，关闭滚动模糊 | `bg_base` 实色 |
| 首页底部 Tab | HdsTabs 悬浮底栏 | ADAPTIVE，开启握姿自适应 | `bg_base` 实色 + 顶部 `border_subtle` 细线 |
| 工作区页底部工具条、会话页底部输入区外框 | 自定义组件 + 通用材质 | 薄材质 | `bg_base` / `composer_surface` 实色 |
| 底部弹层、菜单、对话框 | bindSheet / Menu / 自定义对话框 + 材质注入 | 厚材质 | `sheet_surface` 实色 |

内容区（列表、卡片、终端、聊天记录）延伸到悬浮 Tab 和工具条下方，底部留出“栏高 + 间距”的内边距，最后一行不能被遮住。

## 5. 组件映射：Android 版 → 鸿蒙

| Android 版元素（源文件） | 鸿蒙实现 | 视觉要求 |
| --- | --- | --- |
| 首页底部 5 Tab：动态 / Bots / 智能体 / 使用情况 / 自动化，高 52、顶部细线（`src/home/tabs/MobileHomeTabBar.tsx`） | HdsTabs 悬浮底栏 | Tab 顺序与文案不变；未选中图标描边、选中图标实心；角标为 `status_amber` 底、黑字，超过 99 显示 `99+`，智能体 Tab 显示“需要你”的数量，Bots Tab 显示其待处理数 |
| Tab 图标（自绘 SVG，描边 1.5，选中实心） | 优先 HM Symbol 的线性 / 面性成对图标；无合适 Symbol 的（Bot 脸）沿用 Android 版 SVG | 24 vp，颜色：选中 `text_primary`、未选中 `text_muted` |
| 页面标题栏（expo-router Stack 头） | 一级页 HdsNavigation；二级页 HdsNavDestination | 标题、返回、右侧菜单位置与 Android 版一致 |
| 首页 Tab 大标题（22 / 700，`MobileHomeTabHeader.tsx`） | 一级页 HdsNavigation 标题区 | 保留大标题；主机选择胶囊（`MobileHomeHostPill`）放标题区右侧 |
| 悬浮新建按钮 56（`MobileHomeFab.tsx`） | 自定义圆形按钮，位于悬浮 Tab 上方 | `create_action_fill` 填充，可叠加交互光效 |
| 工作区页底部工具条：工作区选项 / 搜索 / 新建工作区（`src/host-screen/host-bottom-bar.tsx`） | 底部悬浮工具条 + 通用材质 | 三项顺序不变；搜索为胶囊输入框 |
| 底部弹层（大量 Sheet） | `bindSheet` + 材质 | 顶部圆角 `radius_surface`；内部分组用 `sheet_group` |
| “⋯”菜单与长按菜单 | Menu + 材质 | 危险项用 `status_red` |
| 确认对话框（移除主机、批量关闭标签） | 自定义对话框 + 材质 | 圆角 `radius_floating`；危险按钮 `status_red` |
| 开关、分段控件、输入框 | Toggle、SegmentButton、TextInput | 颜色取令牌；输入框描边 `input_border` |
| 分组列表（设置页） | List + ListItemGroup | `grouped_page` 底，分组卡片 `sheet_group`、圆角 16 |
| Toast | 系统 Toast | 文案沿用 Android 版 |
| 终端（WebView + xterm.js） | ArkWeb 承载终端引擎 | 背景 `terminal_bg`；上方会话标签条、下方快捷键行与输入区为原生 ArkUI |
| 终端快捷键行（Tab、Shift+Tab、方向键等） | 原生横向滚动按键行 | 键帽圆角 `radius_control`，`bg_raised` 底 |
| 回复输入区（composer） | 原生组件 | `composer_*` 令牌，圆角 `radius_floating`，含附件、麦克风、发送 |
| 状态点（`AgentStateDot.tsx`、`StatusDot.tsx`） | 原生绘制 | 见第 6 节 |
| Mermaid / KaTeX 渲染块 | ArkWeb 嵌入块 | 背景 `chat_panel`，圆角 `radius_surface` |

## 6. 状态的视觉表达

### 6.1 Agent 状态（共享枚举 `src/shared/agent-status/presentation/agent-list-status.ts`）

| 状态 | 图形 | 颜色 |
| --- | --- | --- |
| working、monitoring | 旋转的环（顶部缺口），减少动效时为静止环 | `agent_working` |
| blocked、waiting、permission | 问号对话气泡图标 + “需要你”标签 | `agent_question`；标签 `agent_question_text` 字、`agent_question_tint` 底 |
| done | 实心点 | `agent_done` |
| failed | 实心点 | `agent_failed` |
| unconfirmed、unverifiable | 虚线环 | `status_amber` |
| interrupted | 实心点 | `text_muted` |
| idle | 实心点 | `agent_idle` |

状态必须同时有文字可读（列表行副标题或读屏标签），不能只靠颜色。

### 6.2 主机连接状态

| 状态 | 颜色 | 表现 |
| --- | --- | --- |
| 已连接 | `status_green` | 圆点 |
| 连接中、握手中、重连中 | `status_amber` | 圆点 + 文字 |
| 已断开 | `text_muted` | 圆点 + 文字，提供重试 |
| 认证失败 | `status_red` | 横幅：重试 / 重新配对 / 移除 |
| 协议不兼容 | 全页拦截 | 说明哪一方需要更新，提供前往更新与返回主机列表 |

## 7. 布局与适配

- 页面左右边距 `space_lg`（16 vp）；列表行最小高度 44 vp。
- 设计基准宽度 360 vp，另检查 320 vp（窄屏）与 412 vp（宽屏）不溢出。
- 安全区：内容延伸进状态栏与导航条区域，由 HDS 标题栏与悬浮 Tab 负责避让。
- 软键盘：会话页弹出键盘时，快捷键行与输入区贴在键盘上方，终端可视区域相应缩小。
- 长文本：工作区名、分支名单行省略（尾部省略）；路径中间省略；终端与代码不换行，横向滚动由终端引擎处理。
- 横屏：首期只要求会话页可用，其他页面跟随系统布局，不单独出横屏稿。

## 8. 反馈与交互

| 场景 | 表现 | 操作 | 恢复 |
| --- | --- | --- | --- |
| 首次加载 | 列表骨架或居中加载指示，不出现空白闪屏 | — | — |
| 断线 | 页面顶部横幅（`status_amber`），已显示的数据保留并标记可能过期 | 重试 | 自动重连成功后横幅消失 |
| 空：无主机 | 插画 + “配对电脑”主按钮（`surface_bright`） | 进入配对 | — |
| 空：主机无工作区 | 说明文字 + 新建工作区 | 新建 | — |
| 搜索无结果 | 一行说明 + 清除搜索 | 清除 | — |
| 发送中 | 发送按钮转为加载，输入框内容保留到确认送达 | — | 失败时保留原文并提示重试 |
| 危险操作 | 二次确认对话框，危险按钮红色 | 确认 / 取消 | — |

按压：HDS 组件用系统按压效果；自定义控件用 `pressed_opacity` 或图标缩放（第 3.9 节）。触感反馈在发送成功、切换 Tab 时使用轻触感（与 Android 版一致，具体强度实施时核实）。

## 9. 可访问性

- 所有图标按钮有读屏标签；带角标的 Tab 读作“名称，数量”。
- 正文对比度不低于 4.5:1，图形与输入框边界不低于 3:1（令牌已按此选值，修改令牌须复核）。
- 支持系统字体放大与减少动效（第 3.8、3.9 节）。
- 首期文案语言见 PRD 未决问题；布局按中英文最长文案检查。

## 10. 设计稿交付要求（给绘制设计稿的 agent）

### 10.1 通用要求

- 每个页面出浅色、深色两版；基准画布宽 360 vp。
- 只使用本文件的令牌；发现缺少令牌时列为待确认，不自行添加色值。
- 每页标注：使用的 HDS / ArkUI 组件、关键尺寸、对应 Android 源文件。
- 先对照 Android 版现有页面（源码或真机截图）确定内容与文案，再套用第 5 节的鸿蒙组件。
- 必画状态：正常、加载、空、错误或断线；有输入的页面加“提交中”。

### 10.2 页面清单

批次 1 为首期必需（D-002）；批次 2 为 P1，建议同时出稿；批次 3 只画入口与空态。

| 批次 | 页面 | Android 参照 | 关联需求 |
| --- | --- | --- | --- |
| 1 | 启动页 | `app.json` splash（`#111111` + 图标） | — |
| 1 | 首次引导 | `app/mobile-onboarding.tsx` | HM-F01 |
| 1 | 配对：输入配对码 / 选择连接方式（Relay、局域网） | `app/pair.tsx` | HM-F01 |
| 1 | 扫码配对 | `app/pair-scan.tsx` | HM-F01 |
| 1 | 配对确认 | `app/pair-confirm.tsx` | HM-F01 |
| 1 | 首页框架 + 悬浮 5 Tab | `src/home/MobileHomeScreen.tsx`、`src/home/tabs/` | HM-F02、F03 |
| 1 | 首页“动态”Tab：电脑（主机）列表、活跃 agent、无主机空态 | `src/home/tabs/MobileHomeFeedTab.tsx`、`src/home/MobileHomeHostList.tsx`、`src/home/MobileHomeDesktopRow.tsx` | HM-F02、F03 |
| 1 | 首页“智能体”Tab：agent 列表与底部栏 | `src/home/tabs/MobileHomeAgentsTab.tsx`、`src/home/tabs/MobileHomeAgentsBottomBar.tsx` | HM-F03 |
| 1 | 主机“⋯”菜单、编辑主机（名称、地址）、移除确认 | `app/h/[hostId]/edit.tsx`、`MobileHomeScreen.tsx` | HM-F02 |
| 1 | 主机工作区页：工作区列表 + 底部工具条 | `app/h/[hostId]/index.tsx`、`src/host-screen/` | HM-F03 |
| 1 | 会话页：标题区、会话标签条、终端区、快捷键行、回复输入区、Live 模式 | `app/h/[hostId]/session/[worktreeId].tsx`、`src/session/`、`src/terminal/` | HM-F04 |
| 1 | 会话标签长按菜单（关闭、关闭其他、左侧、右侧） | `src/session/tabs/` | HM-F04 |
| 1 | 终端文字大小弹层 | `src/session/MobileSessionTextSizeSheet.tsx` | HM-F04 |
| 1 | 通知开启引导、通知列表 | `app/notification-opt-in.tsx`、`app/notifications.tsx` | HM-F05 |
| 1 | 设置首页、外观、终端设置、终端按键、语言、排障、关于、连接日志 | `app/settings.tsx`、`appearance-settings.tsx`、`terminal-settings.tsx`、`terminal-keys.tsx`、`troubleshoot*.tsx`、`about.tsx`、`connection-log.tsx` | HM-F15 |
| 1 | 协议不兼容拦截页 | `src/components/host-connection/ProtocolBlockScreen.tsx` | HM-F16 |
| 2 | Chat UI 会话视图（消息、工具调用、权限询问、图片附件、斜杠命令、模型选择） | `src/session/native-chat/`、`app/native-chat-settings.tsx` | HM-F06 |
| 2 | 源码管理、PR、Review | `app/h/[hostId]/source-control/`、`pr/`、`review/` | HM-F08 |
| 2 | 文件浏览与预览 | `app/h/[hostId]/files/` | HM-F09 |
| 2 | 新建工作区（来源模式、高级选项、选择主机） | `app/new-workspace.tsx`、`app/h/[hostId]/new-workspace.tsx` | HM-F10 |
| 2 | Quick Commands 弹层 | `src/terminal/quick-commands/QuickCommandsSheet.tsx` | HM-F12 |
| 3 | 首页 Bots、使用情况、自动化 Tab；账号、任务、Agent 历史、MCP、浏览器、语音设置 | `src/home/tabs/`、`app/h/[hostId]/accounts.tsx` 等 | HM-F07、F11、F13、F14 |

### 10.3 已审核设计稿的约束力（页面开发必须遵守）

批次 1 设计稿（B1-01 至 B1-22）已于 2026-12-02 经用户审核通过。凡实现这些页面的任务，按以下规则执行：

1. **设计稿是页面实现的强制依据。** 布局与元素顺序、信息层级、文案、所用组件、尺寸、圆角、间距、各状态的表现，都以已审核稿为准；不得自行增删元素、改动排版或“优化”交互。
2. **依据的优先顺序。** 本文件的令牌与准则，加上已审核设计稿（正常态 PNG、状态 PNG、`-spec.png` 标注卡、[docs/design/README.md](docs/design/README.md) 页面总表），共同构成依据。两者冲突，或稿中某处无法判断时，停下报告并询问用户，不得自行裁决。
3. **审稿台与 HTML 源码只作视觉参考。** [docs/design/_src/gallery.html](docs/design/_src/gallery.html) 用来查看状态、宽度、材质、语言的切换；其中的 CSS 和 JS 不得照搬到 ArkTS。实现中的颜色、尺寸一律引用令牌资源。
4. **偏差须先批准。** 平台限制或协议事实导致无法按稿实现时，先说明原因、影响和替代方案，经用户批准后再实施，并记录在当期 PLAN 与 [docs/design/README.md](docs/design/README.md) 第 3 节。未批准的偏差视为缺陷。
5. **按稿验收。** 每个页面任务完成时，在模拟器截图，与对应设计稿并排比对。覆盖范围是该页已画出的全部状态，以及浅色、深色两版；画了 320 vp、降级（nomaterial）、英文版的页面，同样要比对这些版本。比对结论与截图路径写入当期 PLAN。截图比对不能替代真实连接与业务验证。
6. **未画的情况。** 稿中没有覆盖的状态或尺寸，按本文件第 6–9 节准则补齐，并在汇报中列出，交用户确认。
7. **设计稿中尚未定稿的内容。** 以 [docs/design/README.md](docs/design/README.md) 第 2 节（令牌缺口）、第 4 节（文案待确认）、第 5 节（设计问题）的现行处理状态为准：已定的照做，未定的在对应任务开工前确认，不得自定。

## 11. 实现约束与视觉验收

- 实现只引用令牌资源，不在组件里写色值或间距数字。
- 视觉验收：每个批次 1 页面先按第 10.3 节与已审核设计稿逐状态比对，再在浅色、深色、系统字号放大、支持与不支持沉浸光感四种条件下检查对齐、溢出、可读性与状态一致性。
- 截图不能替代真实连接与业务验证；门禁阈值引用 [docs/技术设计.md](docs/技术设计.md) 第 10 节。

## 12. 未决问题与完成条件

| 问题 | 建议或选项 | 影响 | 是否阻断出稿 | 需要谁确认 |
| --- | --- | --- | --- | --- |
| 首期语言范围 | 建议简体中文 + 英文 | 文案长度检查 | 否 | 用户 |
| 品牌图标与 App 名称是否沿用 Orca | 建议沿用 Android 版图标资源 | 启动页、桌面图标 | 否 | 用户 |
| 设计稿存放位置与格式 | 已定：`docs/design/`，PNG 快照 + HTML 源（`_src/`），不另建 Figma | — | 否 | 用户 2026-12-02 |
| 设计稿提出的令牌缺口 | 已按建议值补入第 3.2、3.3、3.4 节 | — | 否 | 用户 2026-12-02 |

完成条件：批次 1 设计稿按第 10 节交付并经用户审核（**已完成，2026-12-02**）；审核中新增的共用规则回写本文件（第 10.3 节）；令牌缺口已于 2026-12-02 补入第 3 节。

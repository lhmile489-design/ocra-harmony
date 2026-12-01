/* 批次 1 页面 13–22：文字大小弹层、通知、设置全套子页、协议不兼容拦截页（无表情符号，严格令牌） */
const slider = (pct) => `<div class="row" style="height:28px;position:relative"><div style="height:4px;border-radius:99px;background:var(--translucent_fill);width:100%"></div><div style="position:absolute;left:0;height:4px;border-radius:99px;background:var(--accent_blue);width:${pct}%"></div><div style="position:absolute;left:calc(${pct}% - 12px);width:24px;height:24px;border-radius:99px;background:var(--on_accent);box-shadow:inset 0 0 0 1px var(--floating_card_border)"></div></div>`;

/* 13 终端文字大小弹层 */
PAGES.push({
  n: '13', short: 'text-size', name: '终端文字大小弹层', android: 'src/session/MobileSessionTextSizeSheet.tsx、src/terminal/preferences/settings/TerminalFontSettings.tsx',
  comps: 'bindSheet + 厚材质（dimsBackground: false 实时透视背景终端）、Slider、List + ListItemGroup', sizes: '弹层头 52；分组卡片 radius_surface 16；行最小高 48；滑块 24×24',
  tokens: 'sheet_surface, sheet_group, floating_card_border, accent_blue, on_accent, translucent_fill, text_primary, text_secondary, text_muted, radius_surface',
  states: {
    normal: () => wrap(sess({ over: sheet(L('终端文字', 'Terminal text'), grp([`<div class="lrow col" style="align-items:stretch;gap:6px"><div class="row"><span class="ttl fill">${L('大小', 'Size')}</span><span class="t-bs sec">${L('12 磅 · 42 列', '12 pt · 42 columns')}</span></div>${slider(38)}</div>`, lrow({ t: L('字体', 'Font'), value: L('系统等宽字体', 'System mono'), nav: true }), lrow({ t: L('更多终端设置', 'More terminal settings'), nav: true })]), { trail: L('完成', 'Done'), noscrim: true }) }))
  },
  labels: { normal: '正常（背景终端实时预览字号与列数）' },
  stateNote: '本地偏好调节半模态，不遮暗后方终端以便观察字号变化；无异步加载/空/错误态。'
});

/* 14 通知开启引导 / 通知设置（精确对齐 app/notifications.tsx + NotificationDeliverySection + NotificationDisplayTest） */
const notifNav = () => navSecondary(L('通知', 'Notifications'));
const notifBody = (o = {}) => {
  const topRow = `<div class="lrow"><span class="ttl fill">${L('启用通知', 'Enable notifications')}</span>${o.busy ? spinner(20) : `<div class="sw ${o.on ? 'on' : ''}" style="${o.blocked ? 'opacity:.4' : ''}"></div>`}</div>`;
  const delivery = o.on && !o.busy ? `${sectionHead(L('投递规则', 'Delivery'))}${grp([
    lrow({ t: L('仅在我离开时', 'Only when I’m away'), sub: L('闲置 3 分钟或已锁屏', 'Idle for 3 minutes or locked'), sw: true }),
    lrow({ t: L('仅在智能体需要我时', 'Only when an agent needs me'), sub: L('仅限权限请求和提问', 'Permissions and questions only'), sw: false }),
    lrow({ t: L('通知声音', 'Notification sound'), sw: true }),
    lrow({ t: L('不提醒我正在查看的工作区', 'Not for the workspace I’m viewing'), sw: true })
  ])}${sectionNote(L('7 天未打开此应用后会暂停提醒', 'Alerts pause after 7 days without opening this app.'))}` : '';
  const testSec = `${sectionHead(L('接收提醒遇到问题？', 'Having trouble receiving alerts?'))}${grp([
    lrow({ t: L('发送测试通知', 'Send test notification'), value: o.testing ? L('正在发送…', 'Sending…') : '' }),
    lrow({ t: L('故障排查', 'Troubleshooting'), nav: true })
  ])}${sectionNote(L('测试推送送达；推送不可用时，测试本地通知', 'Test push delivery, or a local notification when push is unavailable.'))}`;
  return `<div class="scroll"><div class="pad" style="padding-top:100px;padding-bottom:36px">${o.err ? `<div style="margin-bottom:8px">${sectionNote(o.err, 'var(--status_red)')}</div>` : ''}${grp([topRow].concat(o.blocked ? [lrow({ t: L('打开设置', 'Open Settings'), nav: true })] : []))}${sectionNote(o.blocked ? L('系统设置中已禁用通知', 'Notifications are disabled in system settings.') : L('即使应用已关闭，也能收到智能体提醒。提醒通过 Orca 的推送服务送达', 'Get agent alerts even when the app is closed. Delivered through Orca’s push service.'))}${delivery}${testSec}</div></div>`;
};
PAGES.push({
  n: '14', short: 'notifications', name: '通知开启引导 / 通知设置', android: 'app/notification-opt-in.tsx、app/notifications.tsx、src/settings/notification-settings-screen.tsx、NotificationDeliverySection.tsx、notification-display-test.tsx',
  comps: 'HdsNavDestination（IMMERSIVE）、List + ListItemGroup、Toggle；开启引导复用 B1-02 步骤 2', sizes: '开关 44×26；分组圆角 radius_surface 16；行最小高 48',
  tokens: 'grouped_page, sheet_group, border_subtle, accent_blue, on_accent, translucent_fill, status_red, text_primary, text_secondary, text_muted, radius_surface, radius_pill, space_md, space_lg',
  states: {
    normal: () => wrap(notifBody({ on: true }) + notifNav(), 'grouped'),
    optin: onbStep2,
    loading: () => wrap(notifNav() + `<div class="abs pad" style="top:104px;left:0;right:0"><div class="grp" style="padding:16px;height:56px;display:flex;align-items:center;gap:12px">${sk('42%', 14)}</div></div>`, 'grouped'),
    empty: () => wrap(notifBody({ on: false }) + notifNav(), 'grouped'),
    submitting: () => wrap(notifBody({ on: true, testing: true }) + notifNav(), 'grouped'),
    error: () => wrap(notifBody({ on: false, blocked: true, err: L('无法保存通知设置。请重试', 'Could not save notification settings. Try again.') }) + notifNav(), 'grouped')
  },
  labels: { normal: '正常（已开启 + 投递规则 + 测试通知）', optin: '通知开启引导（notification-opt-in）', loading: '加载：读取通知权限与偏好', empty: '未开启态（收起投递规则）', submitting: '提交中：正在发送测试通知', error: '错误：系统禁用通知 / 保存失败' },
  stateNote: 'Android 无应用内历史通知收件箱列表（通知列表由系统通知中心承载，app/notifications.tsx 为通知设置与投递测试页）；已列入索引待用户确认事项。'
});

/* 15 设置首页 */
const setNav = (t, trail = '') => navSecondary(t, trail);
const setPage = (inner, nav) => wrap(`<div class="scroll"><div class="pad" style="padding-top:98px;padding-bottom:40px">${inner}</div></div>${nav}`, 'grouped');
PAGES.push({
  n: '15', short: 'settings', name: '设置首页', android: 'app/settings.tsx、src/settings/settings-menu-screen.tsx、mobile-settings-menu-items.ts',
  comps: 'HdsNavDestination（IMMERSIVE）、List + ListItemGroup（三组卡片）', sizes: '分组圆角 radius_surface 16；行最小高 48；左侧图标块 28×28 radius_tile 10',
  tokens: 'grouped_page, sheet_group, bg_raised, border_subtle, text_primary, text_secondary, text_muted, radius_surface, radius_tile, space_lg, space_xl',
  states: {
    normal: () => setPage(`${grp([lrow({ icon: 'sunmoon', t: L('外观', 'Appearance'), value: L('系统', 'System'), nav: true }), lrow({ icon: 'bell', t: L('通知', 'Notifications'), nav: true }), lrow({ icon: 'mic', t: L('语音', 'Voice'), nav: true })])}
      <div style="margin-top:20px">${grp([lrow({ icon: 'terminal', t: L('终端', 'Terminal'), nav: true }), lrow({ icon: 'message', t: L('聊天', 'Chat'), nav: true }), lrow({ icon: 'globe', t: L('浏览器', 'Browser'), nav: true })])}</div>
      <div style="margin-top:20px">${grp([lrow({ icon: 'wrench', t: L('故障排查', 'Troubleshooting'), nav: true }), lrow({ icon: 'info', t: L('关于', 'About'), value: '0.0.72', nav: true }), lrow({ icon: 'shield', t: L('隐私政策', 'Privacy policy'), ext: true }), lrow({ icon: 'buoy', t: L('支持', 'Support'), ext: true })])}</div>`, setNav(L('设置', 'Settings')))
  },
  labels: { normal: '正常（三组菜单入口）' },
  stateNote: '纯本地静态导航页，无加载/空/错误态。语音、聊天、浏览器子页属 P1/P2，首期按 D-002 保留入口或按确认隐藏。'
});

/* 16 外观与语言 */
const langs = () => [[L('系统（简体中文）', 'System (English)'), 1], ['English', 0], ['简体中文', 0], ['繁體中文', 0], ['日本語', 0], ['한국어', 0], ['Español', 0], ['Français', 0]];
PAGES.push({
  n: '16', short: 'settings-appearance', name: '外观与语言设置', android: 'app/appearance-settings.tsx、src/settings/appearance-settings-screen.tsx、ui-language-settings-section.tsx',
  comps: 'HdsNavDestination（IMMERSIVE）、SegmentButton、List + ListItemGroup（单选列表）', sizes: '分段控件高 36 radius_control 12；单选行最小高 48',
  tokens: 'grouped_page, sheet_group, bg_base, border_subtle, translucent_fill, accent_blue, text_primary, text_secondary, text_muted, radius_surface, radius_control, space_md, space_lg',
  states: {
    normal: () => setPage(`${sectionHead(L('主题', 'Theme'))}${grp([`<div style="padding:12px 16px"><div class="seg"><div class="on">${L('系统', 'System')}</div><div>${L('浅色', 'Light')}</div><div>${L('深色', 'Dark')}</div></div></div>`])}${sectionNote(L('选择“系统”时，将跟随此设备的浅色或深色设置', 'System follows this device’s light or dark setting.'))}
      ${sectionHead(L('语言', 'Language'))}${grp(langs().map(([n, c]) => lrow({ t: n, check: !!c })))}${sectionNote(L('权限提示使用设备的语言', 'Permission prompts use the device language.'))}
      ${sectionHead(L('用量百分比', 'Usage percentages'))}${grp([`<div style="padding:12px 16px"><div class="seg"><div class="on">${L('已用', 'Used')}</div><div>${L('剩余', 'Remaining')}</div></div></div>`])}`, setNav(L('外观', 'Appearance')))
  },
  labels: { normal: '正常（主题 + 语言 + 用量百分比）' },
  stateNote: 'Android 将语言单选列表内聚于“外观”页中，无独立二级路由；本地即时生效，无加载/空/错误态。'
});

/* 17 终端设置 */
const fontPrev = () => `<div class="term mono" style="border-radius:16px;font-size:12px;height:90px;padding:12px">$ claude --resume\n<span style="color:#7ee787">[ok]</span> 42 ${L('列', 'columns')} · ${L('终端预览', 'Terminal preview')}\n<span style="color:#8b949e">~/orca/worktrees/manta-1</span></div>`;
PAGES.push({
  n: '17', short: 'settings-terminal', name: '终端设置（含字体预览）', android: 'app/terminal-settings.tsx、app/terminal-font-settings.tsx、src/terminal/preferences/settings/*',
  comps: 'HdsNavDestination（IMMERSIVE）、ArkWeb/原生预览块、List + ListItemGroup、Slider、SegmentButton', sizes: '终端预览高 90 radius_surface 16；分段高 36；行最小高 48',
  tokens: 'grouped_page, sheet_group, terminal_bg, bg_base, border_subtle, translucent_fill, accent_blue, on_accent, text_primary, text_secondary, text_muted, radius_surface, radius_control, space_md, space_lg',
  states: {
    normal: () => setPage(`${sectionHead(L('字体和字号', 'Font and size'))}${fontPrev()}<div style="margin-top:12px">${grp([lrow({ t: L('字体', 'Font'), value: L('系统等宽字体', 'System mono'), nav: true }), `<div class="lrow col" style="align-items:stretch;gap:6px"><div class="row"><span class="ttl fill">${L('大小', 'Size')}</span><span class="t-bs sec">12 ${L('磅', 'pt')}</span></div>${slider(38)}</div>`, `<div class="lrow col" style="align-items:stretch;gap:8px"><span class="ttl">${L('行距', 'Line spacing')}</span><div class="seg"><div>${L('紧凑', 'Tight')}</div><div class="on">${L('标准', 'Normal')}</div><div>${L('宽松', 'Roomy')}</div></div></div>`])}</div>${sectionNote(L('在终端中双指缩放即可调整大小', 'Pinch in a terminal to change the size.'))}
      ${sectionHead(L('离开应用时', 'When you leave the app'))}${grp([lrow({ t: HOSTS().mac, value: L('手机尺寸', 'Phone size'), nav: true }), lrow({ t: HOSTS().srv, value: L('离线', 'Offline'), nav: true })])}${sectionNote(L('使用手机尺寸可避免 CLI 工具重绘', 'Phone size keeps CLI tools from redrawing.'))}
      <div style="margin-top:16px">${grp([lrow({ t: L('按键行', 'Key row'), nav: true })])}</div>`, setNav(L('终端', 'Terminal'))),
    empty: () => setPage(`${sectionHead(L('字体和字号', 'Font and size'))}${fontPrev()}<div style="margin-top:12px">${grp([lrow({ t: L('字体', 'Font'), value: L('系统等宽字体', 'System mono'), nav: true }), lrow({ t: L('重置字体设置', 'Reset font settings') })])}</div>
      ${sectionHead(L('离开应用时', 'When you leave the app'))}${grp([`<div class="lrow"><span class="sec t-body">${L('尚未配对电脑', 'No computers paired yet.')}</span></div>`])}
      <div style="margin-top:16px">${grp([lrow({ t: L('按键行', 'Key row'), nav: true })])}</div>`, setNav(L('终端', 'Terminal')))
  },
  labels: { normal: '正常（已配对主机）', empty: '空：尚未配对电脑' },
  stateNote: '终端预览块在浅/深主题下均保持 terminal_bg（#1a1b26）。'
});

/* 18 终端按键（精确对齐 app/terminal-keys.tsx + TerminalShortcutSettings.tsx） */
const keyDefs = () => [[L('中断终端', 'Interrupt terminal'), 'Ctrl+C'], [L('发送 EOF', 'Send EOF'), 'Ctrl+D'], [L('清屏', 'Clear screen'), 'Ctrl+L'], [L('反向搜索', 'Reverse search'), 'Ctrl+R'], [L('行首', 'Start of line'), 'Ctrl+A'], [L('向后删除单词', 'Delete word backward'), 'Ctrl+W']];
PAGES.push({
  n: '18', short: 'settings-keys', name: '终端按键设置', android: 'app/terminal-keys.tsx、src/terminal/shortcuts/settings/TerminalShortcutSettings.tsx',
  comps: 'HdsNavDestination（右上排序切换按钮）、List + ListItemGroup（支持左滑移除与拖拽排序）、Toggle、bindSheet（添加/自定义按键）', sizes: '行高固定 48 vp（拖拽排序要求等高）；开关 44×26；顶栏图标钮 40×40',
  tokens: 'grouped_page, sheet_group, border_subtle, translucent_fill, accent_blue, on_accent, text_primary, text_secondary, text_muted, radius_surface, radius_pill, space_md, space_lg',
  states: {
    normal: () => setPage(`${sectionHead(L('更多按键', 'More keys'))}${grp(keyDefs().map(([n, g]) => lrow({ t: n, value: g })).concat([lrow({ t: L('添加按键', 'Add a key'), accent: true })]))}${sectionNote(L('将按键向左滑动即可移除', 'Swipe a key left to remove it.'))}
      <div style="margin-top:16px">${grp([lrow({ t: L('智能按键栏', 'Smart rail'), sub: L('根据智能体当前的操作显示相应按键', 'Shows keys for what your agent is doing'), sw: true })])}</div>
      <div style="margin-top:16px">${grp([lrow({ t: L('重置按键', 'Reset keys') })])}</div>`, setNav(L('按键行', 'Key row'), iconBtn('sortUD', L('调整按键顺序', 'Reorder keys'), { bg: true }))),
    reorder: () => setPage(`${sectionHead(L('更多按键', 'More keys'))}${grp(keyDefs().map(([n, g]) => `<div class="lrow"><span class="mut">${ic('grip', 18)}</span><span class="ttl fill">${n}</span><span class="sec t-bs">${g}</span></div>`))}`, setNav(L('按键行', 'Key row'), iconBtn('sortUD', L('完成排序', 'Done reordering'), { act: true })))
  },
  labels: { normal: '正常（更多按键 + 智能按键栏 + 重置）', reorder: '排序模式（顶栏按钮高亮 + 拖拽手柄）' },
  stateNote: '严格对齐 TerminalShortcutSettings.tsx：顶栏右侧为排序切换图标钮，编辑态隐藏添加/智能按键栏/重置分组。'
});

/* 19 故障排查（精确对齐 app/troubleshoot.tsx + troubleshoot-view.tsx + troubleshoot-issue.tsx） */
const checkRow = (pass, t, sub) => lrow({
  leadHtml: `<span style="color:var(${pass ? '--status_green' : '--status_red'});display:flex">${ic(pass ? 'checkCircle' : 'xCircle', 18, 2)}</span>`,
  t, sub, subColor: pass ? '' : 'var(--status_red)'
});
const tsScreen = (o = {}) => {
  const checks = o.empty ? [checkRow(false, L('已配对的主机', 'Paired hosts'), L('尚未配对，扫描二维码即可配对', 'None — scan a QR to pair')), checkRow(true, L('互联网', 'Internet'), L('已连接', 'Connected'))]
    : [checkRow(true, L('已配对的主机', 'Paired hosts'), L('已配对 2 台', '2 paired')), checkRow(true, L('互联网', 'Internet'), L('已连接', 'Connected')), o.err ? checkRow(false, HOSTS().mac, L('无法测试', 'Could not test')) : checkRow(true, HOSTS().mac, L('可通过 192.168.0.10:6768 访问', 'Reachable at 192.168.0.10:6768'))];
  const runRow = `<div class="lrow" style="color:var(--accent_blue)"><span style="display:flex">${ic('refresh', 18, 2.2)}</span><span class="ttl fill">${o.busy ? L('运行检查', 'Run check') : L('再次检查', 'Check again')}</span>${o.busy ? spinner(18) : ''}</div>`;
  const head = o.busy ? '' : sectionHead(o.err || o.empty ? L('1 个问题', '1 problem') : L('一切正常', 'All good'));
  return `${head}${grp(checks.concat([runRow]))}
    <div style="margin-top:16px">${grp([lrow({ t: L('连接日志', 'Connection log'), nav: true })])}</div>
    ${sectionHead(L('常见问题', 'Common issues'))}${grp([lrow({ t: L('收不到通知', 'Notifications don’t arrive'), nav: true }), lrow({ t: L('不在同一 Wi-Fi 下', 'Not on the same Wi-Fi'), nav: true }), lrow({ t: L('电脑上未运行 Orca', 'Orca isn’t running on the computer'), nav: true }), lrow({ t: L('连接超时', 'The connection times out'), nav: true })])}`;
};
PAGES.push({
  n: '19', short: 'settings-troubleshoot', name: '故障排查与问题详情', android: 'app/troubleshoot.tsx、app/troubleshoot-issue.tsx、src/diagnostics/troubleshoot-view.tsx',
  comps: 'HdsNavDestination（IMMERSIVE）、List + ListItemGroup', sizes: '状态图标 18；分组圆角 radius_surface 16；行最小高 48',
  tokens: 'grouped_page, sheet_group, border_subtle, status_green, status_red, accent_blue, text_primary, text_secondary, text_muted, radius_surface, space_md, space_lg',
  states: {
    normal: () => setPage(tsScreen({}), setNav(L('故障排查', 'Troubleshooting'))),
    loading: () => setPage(tsScreen({ busy: true }), setNav(L('故障排查', 'Troubleshooting'))),
    empty: () => setPage(tsScreen({ empty: true }), setNav(L('故障排查', 'Troubleshooting'))),
    error: () => setPage(tsScreen({ err: true }), setNav(L('故障排查', 'Troubleshooting'))),
    issue: () => setPage(`${grp([L('两台设备必须处于同一 LAN（通过 Tailscale 连接时除外）', 'Both devices must be on the same LAN (unless connected through Tailscale).'), L('以太网和 WiFi 必须位于同一子网', 'Ethernet and WiFi must share the same subnet.'), L('尝试在两台设备上重新连接 WiFi', 'Try reconnecting WiFi on both devices.'), L('公司或学校网络可能阻止 P2P 连接，请尝试使用个人热点', 'Corporate/school networks may block P2P — try a personal hotspot.')].map((s, idx) => `<div class="lrow" style="align-items:flex-start"><span class="t-bs mut" style="width:18px;flex:none">${idx + 1}.</span><span class="t-body fill">${s}</span></div>`))}`, setNav(L('不在同一 Wi-Fi 下', 'Not on the same Wi-Fi')))
  },
  labels: { normal: '正常（一切正常）', loading: '加载/提交中：运行检查', empty: '空：尚未配对主机', error: '错误：1 个问题（主机不可达）', issue: '常见问题详情页（troubleshoot-issue）' },
  stateNote: '严格对齐 TroubleshootView.tsx：检查项与蓝色“再次检查”行同属首组卡片，组标题显示“一切正常”或“N 个问题”。'
});

/* 20 关于（直接使用 mobile/assets/icon.png） */
PAGES.push({
  n: '20', short: 'settings-about', name: '关于', android: 'app/about.tsx、src/settings/about-screen.tsx、assets/icon.png',
  comps: 'HdsNavDestination（IMMERSIVE）、Image（App 图标）、List + ListItemGroup', sizes: 'App 图标 72×72 radius_surface 16；行最小高 48',
  tokens: 'grouped_page, sheet_group, border_subtle, status_red, text_primary, text_secondary, text_muted, text_title, radius_surface, space_lg',
  states: {
    normal: () => setPage(`<div class="col" style="align-items:center;gap:6px;padding:12px 0 20px"><img src="${ASSET_ICON}" alt="Orca" style="width:72px;height:72px;border-radius:16px;object-fit:cover"/><div class="t-title">Orca</div><div class="t-bs sec">0.0.72</div><div class="t-bs sec" style="text-align:center;max-width:260px">${L('助力开发者百倍提效的开源智能体 IDE', 'Open-source agent IDE for 100x builders')}</div></div>${grp([lrow({ t: L('Orca 网站', 'Orca website'), ext: true }), lrow({ t: L('Orca 源代码', 'Orca source code'), ext: true }), lrow({ t: L('Orca 的 X 主页', 'Orca on X'), ext: true })])}`, setNav(L('关于', 'About'))),
    error: () => setPage(`<div class="col" style="align-items:center;gap:6px;padding:12px 0 20px"><img src="${ASSET_ICON}" alt="Orca" style="width:72px;height:72px;border-radius:16px;object-fit:cover"/><div class="t-title">Orca</div><div class="t-bs sec">0.0.72</div></div>${grp([lrow({ t: L('Orca 网站', 'Orca website'), ext: true }), lrow({ t: L('Orca 源代码', 'Orca source code'), ext: true }), lrow({ t: L('Orca 的 X 主页', 'Orca on X'), ext: true })])}${sectionNote(L('无法打开链接。请重试', 'Could not open the link. Try again.'), 'var(--status_red)')}`, setNav(L('关于', 'About')))
  },
  labels: { normal: '正常', error: '错误：外部链接打开失败' },
  stateNote: '静态信息页无加载/空态；Google Play / GitHub APK 自更新行属 Android 专有能力（见 PRD 第 4 节），不在鸿蒙版出现。'
});

/* 21 连接日志 */
const logLine = (t, s, c) => `<div class="row mono" style="gap:8px;padding:8px 16px;font-size:12px;align-items:flex-start"><span class="mut" style="flex:none">${t}</span><span style="color:${c || 'var(--text_primary)'}">${s}</span></div>`;
const logBody = (o = {}) => `${o.noHosts ? grp([`<div class="lrow"><span class="t-body sec">${L('没有已配对的主机', 'No paired hosts.')}</span></div>`]) : `<div class="row" style="justify-content:space-between;margin-bottom:12px"><div class="hostpill">${HOSTS().mac}<span class="sec">${ic('chevD', 14)}</span></div><span class="t-meta" style="color:var(--status_green)">${L('已连接', 'Connected')}</span></div>${o.loading ? `<div class="grp" style="padding:24px;display:flex;justify-content:center">${spinner(22)}</div>` : o.empty ? grp([`<div class="lrow"><span class="t-body sec" style="line-height:1.4">${L('暂无连接事件。应用尝试连接此主机时，会显示相关事件', 'No connection events yet. Events appear as the app dials this host.')}</span></div>`]) : `<div class="grp" style="padding:6px 0">${logLine('09:40:12', 'Relay: pairing candidate started')}${logLine('09:40:12', 'Direct: dialing ws://192.168.0.10:6768', 'var(--text_secondary)')}${logLine('09:40:12', 'Pairing path selected · direct', 'var(--text_secondary)')}${logLine('09:40:13', 'Securing the connection…', 'var(--status_amber)')}${logLine('09:40:13', 'Connected · protocol v3', 'var(--status_green)')}</div>`}
  <div class="col" style="gap:8px;margin-top:16px"><div class="btn sm" style="width:100%;height:44px">${ic('copy', 16, 2)}${L('复制报告', 'Copy report')}</div><div class="btn sm" style="width:100%;height:44px">${o.busy ? spinner(18, 'var(--text_primary)') + L('正在发送…', 'Sending…') : o.err ? L('重试发送', 'Retry sending') : L('向 Orca 发送报告', 'Send report to Orca')}</div></div>${sectionNote(o.err ? L('诊断报告发送失败，请重试', 'Could not send diagnostics report. Try again.') : L('已脱敏：绝不包含终端内容或凭据', 'Redacted: never terminal contents or credentials.'), o.err ? 'var(--status_red)' : '')}`}`;
PAGES.push({
  n: '21', short: 'settings-log', name: '连接日志', android: 'app/connection-log.tsx、src/diagnostics/connection-diagnostics-screen.tsx、connection-diagnostics-view.tsx',
  comps: 'HdsNavDestination（IMMERSIVE）、主机选择胶囊、List（等宽事件流）、Button', sizes: '主机胶囊高 32 radius_pill；日志字号 12 fp 等宽；操作按钮高 44 radius_control',
  tokens: 'grouped_page, sheet_group, bg_raised, border_subtle, status_green, status_amber, status_red, text_primary, text_secondary, text_muted, radius_pill, radius_surface, radius_control, space_sm, space_md, space_lg',
  states: {
    normal: () => setPage(logBody({}), setNav(L('连接日志', 'Connection log'))),
    loading: () => setPage(logBody({ loading: true }), setNav(L('连接日志', 'Connection log'))),
    empty: () => setPage(logBody({ empty: true }), setNav(L('连接日志', 'Connection log'))),
    submitting: () => setPage(logBody({ busy: true }), setNav(L('连接日志', 'Connection log'))),
    error: () => setPage(logBody({ err: true }), setNav(L('连接日志', 'Connection log')))
  },
  labels: { normal: '正常（连接事件流）', loading: '加载（读取持久化日志）', empty: '空：暂无连接事件', submitting: '提交中：正在发送报告', error: '错误：发送失败可重试' },
  stateNote: '内部事件文本（如 Direct: dialing...）在 Android 保持英文诊断原文以便排障核对。'
});

/* 22 协议不兼容拦截页 */
const wall = (title, body, btns, note) => wrap(`${statusbar()}<div class="abs col" style="inset:0;justify-content:center;padding:0 16px"><div class="card" style="padding:16px"><div class="t-title" style="font-weight:700;margin-bottom:8px">${title}</div><div class="t-body sec" style="line-height:1.45;margin-bottom:16px">${body}</div><div class="col" style="gap:8px">${btns}</div><div class="t-meta mut" style="font-weight:400;line-height:1.45;margin-top:12px">${note}</div></div></div>`);
PAGES.push({
  n: '22', short: 'protocol-block', name: '协议不兼容拦截页', android: 'src/components/host-connection/ProtocolBlockScreen.tsx、HostProtocolGate.tsx、src/host-update-notice/HostUpdateNotice.tsx',
  comps: 'NavDestination 全屏拦截页（无返回栏，防绕过）、卡片容器 + Button', sizes: '卡片圆角 radius_surface 16、内边距 space_lg 16；主/次按钮高 44 radius_control 12',
  tokens: 'bg_base, bg_panel, bg_raised, border_subtle, surface_bright, text_primary, text_secondary, text_muted, text_title, text_body, text_meta, radius_surface, radius_control, space_sm, space_md, space_lg',
  states: {
    normal: () => wall(L('更新 Orca Mobile', 'Update Orca Mobile'), L('此主机需要更新版本的 Orca Mobile。请前往华为应用市场更新 Orca Mobile，然后重新连接此主机', 'This host needs a newer Orca Mobile app. Update Orca Mobile from AppGallery, then try this host again.'), `<div class="btn p" style="height:44px;font-size:14px">${L('前往更新', 'Update app')}</div><div class="btn" style="height:44px;font-size:14px;background:var(--bg_raised);color:var(--text_primary)">${L('返回主机列表', 'Back to hosts')}</div>`, L('已经更新？请返回“主机”并刷新连接。如果仍显示此消息，请移除此主机并重新配对', 'Already updated? Go back to Hosts and refresh the connection. If this message stays, remove this host and pair it again.')),
    loading: () => wrap(`${statusbar()}<div class="abs col" style="inset:0;align-items:center;justify-content:center;gap:12px">${spinner(26)}<span class="t-bs sec">${L('正在检查协议兼容性…', 'Checking host compatibility…')}</span></div>`),
    empty: () => wall(L('刷新移动端工作区', 'Refresh the mobile workspace'), L('此主机的工作区缓存版本低于主机要求。请重新连接此主机，下载当前版本', 'The workspace cached for this host is older than the host expects. Reconnect to this host to download the current one.'), `<div class="btn" style="height:44px;font-size:14px;background:var(--bg_raised);color:var(--text_primary)">${L('返回主机列表', 'Back to hosts')}</div>`, L('如果仍显示此消息，请移除此主机并重新配对', 'If this message stays, remove this host and pair it again.')),
    error: () => wrap(`${statusbar()}<div class="abs col" style="inset:0;align-items:center;justify-content:center;padding:0 32px;text-align:center;gap:6px"><span class="mut">${ic('laptop', 28, 1.6)}</span><div class="t-headline" style="margin-top:6px">${L('请先更新 MacBook Pro', 'Update MacBook Pro first')}</div><div class="t-body sec" style="max-width:290px;line-height:1.45">${L('这部手机需要电脑上有更新版本的 Orca。请在电脑上打开 Orca 并检查更新', 'This phone needs a newer Orca there. On the computer, open Orca and check for updates.')}</div><div class="btn sm" style="margin-top:14px">${L('返回主机列表', 'Back to hosts')}</div></div>`)
  },
  labels: { normal: '手机端过旧拦截（update-mobile）', loading: '加载：协议握手检查（HostProtocolGate）', empty: '缓存过旧需重连刷新（refresh-bundle）', error: '桌面端过旧拦截（update-desktop）' },
  stateNote: '严格对应 ProtocolBlockScreen.tsx 两种布局：手机端需更新为左对齐卡片式，桌面端需更新为居中图标提示式。鸿蒙更新渠道文案待用户确认分发渠道后定稿。'
});

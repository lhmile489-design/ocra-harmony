/* 批次 1 页面 07–12：动态、智能体、主机编辑、工作区、会话、标签菜单（无表情符号，只用 DESIGN 令牌与 Primer syntax 色） */
const botRows = () => `${secHead('Bots', '2', '')}<div class="card">${[['Release bot', L('正在整理发布说明', 'Drafting release notes'), L('5 分钟', '5m'), 'working'], ['Triage bot', L('等待你批准 1 个访问请求', 'Waiting on 1 access request'), L('12 分钟', '12m'), 'question']].map(([n, p, a, s]) => `<div class="lrow" style="min-height:60px;gap:12px"><span style="width:32px;height:32px;border-radius:99px;background:var(--bg_raised);display:flex;align-items:center;justify-content:center;flex:none;position:relative">${TABICON.bots(false).replace('width="24" height="24"', 'width="18" height="18"')}</span><div class="fill col"><span class="t-headline ell" style="font-weight:500">${n}</span><span class="t-body sec ell">${p}</span></div><span class="t-meta mut">${a}</span>${s === 'question' ? '<span class="cnt">1</span>' : ''}</div>`).join('')}</div>`;

/* 07 动态 Tab */
PAGES.push({
  n: '07', short: 'feed', name: '首页“动态”Tab：电脑列表 / 活跃智能体 / 无主机空态', android: 'src/home/tabs/MobileHomeFeedTab.tsx、MobileHomeHostList.tsx、MobileHomeDesktopRow.tsx、MobileHomeActiveAgents.tsx、MobileHomeEmptyState.tsx',
  comps: 'HdsNavigation 大标题、List + ListItemGroup（卡片分组）、HdsTabs 悬浮底栏、悬浮新建按钮', sizes: '主机行最小高 56、连接圆点 8；卡片圆角 radius_surface 16；页边距 space_lg 16；FAB 56×56',
  tokens: 'bg_base, bg_panel, bg_raised, border_subtle, floating_card_border, translucent_fill, text_primary, text_secondary, text_muted, accent_blue, status_green, status_amber, status_red, agent_question, agent_question_text, agent_question_tint, agent_working, create_action_fill, on_create_action_fill, radius_surface, radius_pill, space_sm, space_md, space_lg',
  states: {
    normal: () => homeFrame(feedBody({ pre: botRows() }) + feedTitle()),
    loading: () => homeFrame(feedTitle() + feedSkeleton(), { fab: false }),
    empty: () => wrap(backdropUnpaired()),
    error: () => homeFrame(feedBody({ noAgents: true, hosts: [
      hostRow({ title: HOSTS().mac, dot: 'var(--status_amber)', sc: 'var(--status_amber)', status: L('无法连接 — 检查 Tailscale', 'Can’t connect — check Tailscale'), machine: 'macOS', details: [L('请检查网络连接', 'Check your connection')] }),
      hostRow({ title: HOSTS().srv, dot: 'var(--status_red)', sc: 'var(--status_red)', status: L('配对无效', 'Pairing invalid'), machine: 'Linux', details: [L('轻点重新配对', 'Tap to pair again')] }),
      hostRow({ title: 'build-box', dot: 'var(--status_red)', sc: 'var(--status_red)', status: L('build-box 已离线', 'build-box is offline'), machine: 'Windows', details: [L('请确认电脑已唤醒、Orca 正在运行且已登录', 'Check it’s awake, Orca is running, and you’re signed in')] })
    ] }) + feedTitle(), { fab: false })
  },
  labels: { normal: '正常（Bots / 活跃 / 电脑 / 任务）', loading: '加载（列表骨架）', empty: '空：无已配对电脑', error: '断线与认证失败行内表达' },
  stateNote: '各台主机在列表行内独立展示已连接、重连告警、配对无效、离线等状态；已连接主机的“3 个工作区 · 1 个活跃”在 Android 源码为硬编码英文，中文为意译（列入文案待确认）。'
});

/* 08 智能体 Tab */
function agentsContent(o = {}) {
  const r = AG();
  const sec = (t, n, rows, link) => `${secHead(t, n, link)}<div class="card">${rows.map(agentRow).join('')}</div>`;
  const body = o.body || `${sec(L('需要你', 'Needs you'), '2', [r[0], r[4]])}${sec(L('工作中', 'Working'), '2', [r[1], r[2]])}${sec(L('已完成', 'Done'), '1', [r[3]], L('清除', 'Clear'))}
    <div class="card" style="margin-top:12px"><div class="lrow" style="min-height:44px"><span class="mut">${ic('chevR', 15)}</span><span class="t-body sec">${L('3 个空闲', '3 idle')}</span></div></div>`;
  return `<div class="scroll"><div class="pad" style="padding-top:88px;padding-bottom:168px">${body}</div></div>`;
}
const agentsBar = (q) => `<div class="abs row" style="left:12px;right:12px;bottom:94px;gap:8px;z-index:38">
  <div class="m-float ${OPT.mat ? '' : 'm-composer'}" style="width:44px;height:44px;border-radius:99px;display:flex;align-items:center;justify-content:center;flex:none">${ic('sliders', 20)}</div>
  <div class="m-float ${OPT.mat ? '' : 'm-composer'} fill row" style="height:44px;border-radius:99px;padding:0 14px;gap:8px"><span class="mut">${ic('search', 16)}</span><span class="${q ? '' : 'mut'} t-body fill">${q || L('搜索智能体', 'Search agents')}</span>${q ? `<span class="mut">${ic('x', 16)}</span>` : ''}</div>
  <div style="width:44px;height:44px;border-radius:99px;display:flex;align-items:center;justify-content:center;flex:none;background:var(--create_action_fill);color:var(--on_create_action_fill)">${ic('plus', 20, 2.2)}</div></div>`;
const agentsTitle = () => navPrimary(L('智能体', 'Agents'), iconBtn('more', L('更多', 'More'), { big: true }));
PAGES.push({
  n: '08', short: 'agents', name: '首页“智能体”Tab：agent 列表与底部栏', android: 'src/home/tabs/MobileHomeAgentsTab.tsx、MobileHomeAgentsBottomBar.tsx、src/agents/MobileAgentListRows.tsx',
  comps: 'HdsNavigation、List + ListItemGroup（按状态分组）、底部悬浮搜索栏（薄材质）、Menu（⋯）、bindSheet（筛选）、HdsTabs', sizes: '底部搜索栏控件高 44（筛选/新建圆钮 44×44）；行最小高 52；状态图形严格按 DESIGN 6.1',
  tokens: 'bg_base, bg_panel, bg_raised, border_subtle, floating_card_border, composer_surface, composer_border, agent_question, agent_question_text, agent_question_tint, agent_working, agent_done, agent_failed, status_amber, status_red, create_action_fill, on_create_action_fill, text_primary, text_secondary, text_muted, radius_pill, radius_surface',
  states: {
    normal: () => wrap(agentsContent() + agentsTitle() + agentsBar() + tabs('agents', { agents: 2 })),
    loading: () => wrap(agentsContent({ body: `<div class="abs" style="left:0;right:0;top:300px;display:flex;justify-content:center">${spinner(24)}</div>` }) + agentsTitle() + agentsBar() + tabs('agents', { agents: 2 })),
    empty: () => wrap(`${agentsTitle()}${stateView('terminal', L('没有正在运行的智能体', 'No agents running'), L('在任意工作区中启动智能体，它就会显示在这里', 'Start an agent in any workspace and it shows up here.'), '', { style: 'position:absolute;inset:88px 0 180px 0' })}${agentsBar()}${tabs('agents')}`),
    error: () => wrap(`${agentsTitle()}${stateView('terminal', L('未连接电脑', 'No computer connected'), L('连接电脑后，智能体会显示在这里', 'Agents show up here once a computer connects.'), '', { style: 'position:absolute;inset:88px 0 180px 0' })}${agentsBar()}${tabs('agents')}`),
    submitting: () => wrap(`${agentsTitle()}${stateView('terminal', L('没有与“lag-99”匹配的智能体', 'No agents match “lag-99”'), '', '', { style: 'position:absolute;inset:88px 0 180px 0' })}${agentsBar('lag-99')}${tabs('agents')}`)
  },
  labels: { normal: '正常（需要你 / 工作中 / 已完成 / 空闲折叠）', loading: '加载（首次拉取智能体）', empty: '空：无运行中智能体', error: '断线：未连接电脑', submitting: '搜索过滤与无匹配态' },
  stateNote: '本页新建入口位于底部搜索栏右侧圆形按钮，不重复叠加悬浮 FAB（与 Android 一致）。'
});

/* 09 主机菜单 / 编辑 / 移除 */
const editForm = (o = {}) => {
  const name = `<div class="lrow" style="min-height:48px"><span class="t-bl" style="width:72px;font-weight:400">${L('名称', 'Name')}</span><span class="fill ell" style="font-size:15px">${o.name ?? HOSTS().mac}</span></div>`;
  const addr = `<div class="lrow" style="min-height:48px"><span class="t-bl" style="width:72px;font-weight:400">${L('地址', 'Address')}</span><span class="fill ell" style="font-size:15px;${o.err ? 'color:var(--status_red)' : ''}">${o.addr ?? HOSTS().addr}</span></div>`;
  const note = o.err ? sectionNote(o.err, 'var(--status_red)') : o.note ? sectionNote(o.note) : '';
  return `<div class="scroll"><div class="pad" style="padding-top:104px">${grp([name, addr])}${note}
    <div style="margin-top:16px">${grp([lrow({ t: L('Orca 版本', 'Orca version'), value: '1.4.230' })])}${sectionNote(L('已是最新', 'Up to date'))}</div>
    <div style="margin-top:16px;${o.busy ? 'opacity:.4' : ''}">${grp([lrow({ t: L('移除主机', 'Remove computer'), dg: true })])}</div></div></div>`;
};
const editNav = (o = {}) => navSecondary(L('编辑主机', 'Edit computer'), `<div class="ib bg" style="${o.dis === false ? '' : 'opacity:.4'}">${o.busy ? spinner(20, 'var(--text_primary)') : ic('check', 20, 2.2)}</div>`);
const hostMenuHeader = () => `<div style="padding:8px 12px 10px;border-bottom:1px solid var(--border_subtle);margin-bottom:4px"><div class="t-bs" style="font-weight:600">${HOSTS().mac}</div><div class="t-meta mut" style="margin-top:2px;font-weight:400">${L('直连 · LAN · 192.168.0.10:6768', 'Direct · LAN · 192.168.0.10:6768')}</div></div>`;
PAGES.push({
  n: '09', short: 'host-edit', name: '主机“⋯”菜单 / 编辑主机 / 移除确认', android: 'app/h/[hostId]/edit.tsx、src/home/MobileHomeScreen.tsx、src/host-list-action-sheet-actions.ts、src/components/sheets/ConfirmModal.tsx',
  comps: 'Menu + 厚材质（主机操作菜单）、HdsNavDestination（IMMERSIVE）、List + ListItemGroup、TextInput、ImmersiveDialog（移除确认对话框）', sizes: '菜单宽 ≥ 228、项高 44、radius_surface 16；对话框圆角 radius_floating 24；表单行最小高 48',
  tokens: 'grouped_page, sheet_group, sheet_surface, floating_card_border, border_subtle, translucent_fill, status_red, on_status_red, text_primary, text_secondary, text_muted, radius_surface, radius_floating, radius_control, space_md, space_lg',
  states: {
    normal: () => wrap(editForm({ note: L('连接到 ws://192.168.0.10:6768', 'Connects to ws://192.168.0.10:6768') }) + editNav({ dis: false }), 'grouped'),
    menu: () => homeFrame(feedBody({}) + feedTitle(), { fab: false }).replace(/<div class="ind"/, `<div class="scrim"></div>${menu([{ icon: 'refresh', t: L('重新连接', 'Reconnect') }, { icon: 'unplug', t: L('断开连接', 'Disconnect') }, { icon: 'wifi', t: L('网络诊断', 'Network diagnostics') }, { icon: 'pencil', t: L('编辑主机', 'Edit computer') }, { icon: 'trash', t: L('移除', 'Remove'), dg: true }], 'left:28px;right:28px;top:370px;', hostMenuHeader())}<div class="ind"`),
    submitting: () => wrap(editForm({ busy: true, addr: '192.168.0.20:6768' }) + editNav({ busy: true, dis: false }), 'grouped'),
    error: () => wrap(editForm({ addr: '192.168.0.10:99999', err: L('端口号必须为 1–65535', 'Port must be 1–65535.') }) + editNav(), 'grouped'),
    loading: () => wrap(editNav() + `<div class="abs" style="inset:0;display:flex;align-items:center;justify-content:center">${spinner(24)}</div>`, 'grouped'),
    empty: () => wrap(editNav() + `<div class="abs col" style="top:104px;left:16px;right:16px;gap:16px"><div class="t-body" style="color:var(--status_red)">${L('此主机已从这部手机上移除', 'This computer was removed.')}</div><div class="btn sm" style="align-self:flex-start;background:var(--sheet_group)">${L('返回', 'Go back')}</div></div>`, 'grouped'),
    remove: () => wrap(editForm({}) + editNav() + dialog(L('移除主机', 'Remove computer'), L('要移除“MacBook Pro”吗？之后可重新配对', 'Remove “MacBook Pro”? You can pair it again later.'), `<div class="row" style="gap:8px"><div class="btn s" style="background:var(--sheet_group);color:var(--text_primary);height:44px;font-weight:600">${L('取消', 'Cancel')}</div><div class="btn danger" style="height:44px">${L('移除', 'Remove')}</div></div>`), 'grouped')
  },
  labels: { normal: '正常（编辑主机）', menu: '主机操作菜单（含连接路径抬头）', submitting: '提交中：保存主机配置', error: '错误：端口/地址校验失败', loading: '加载：读取主机记录', empty: '空：主机不存在或已移除', remove: '危险操作：移除主机确认对话框' },
  stateNote: '按 DESIGN.md 第 5 节，主机操作改用鸿蒙 Menu + 厚材质（保留主机名与“直连 · LAN · 192.168.0.10:6768”信息抬头），移除确认改用居中 ImmersiveDialog（radius_floating 24，危险按钮 status_red + on_status_red）。'
});

/* 10 主机工作区页 */
const wsRow = (o) => `<div class="lrow" style="align-items:flex-start;gap:8px;padding:10px 14px 10px 16px;min-height:60px"><span style="width:24px;display:flex;justify-content:center;margin-top:3px;flex:none">${agentDot(o.state)}</span><div class="fill col" style="gap:2px"><div class="row" style="gap:8px"><span class="t-headline fill ell" style="font-weight:500">${o.name}</span>${o.needs ? `<span class="tag">${L('需要你', 'Needs you')}</span>` : ''}<span class="t-meta mut">${o.age}</span></div><div class="row t-meta sec" style="gap:6px;font-weight:400">${ic('branch', 13, 2)}<span class="ell">${o.branch}</span>${o.pr ? `<span style="color:var(--text_muted);flex:none">· ${o.pr}</span>` : ''}</div><span class="mono t-meta mut ell" style="font-weight:400">${o.prev}</span></div></div>`;
const WS = () => [
  { name: 'manta-1', state: 'question', needs: true, age: L('刚刚', 'now'), branch: 'main', prev: '$ pnpm test --filter mobile-1' },
  { name: 'otter-3', state: 'working', age: L('2 分钟', '2m'), branch: 'feature/mobile-lag-3', pr: 'PR #1003', prev: '$ pnpm build' },
  { name: 'squid-4', state: 'done', age: L('1 小时', '1h'), branch: 'feature/mobile-lag-4', prev: '$ git status' },
  { name: 'turtle-6', state: 'idle', age: L('昨天', '1d'), branch: 'feature/mobile-lag-6', prev: '$ ls -la' },
  { name: 'beluga-7', state: 'unconfirmed', age: L('2 天', '2d'), branch: 'fix/auth-token-refresh', prev: '$ pnpm lint' }
];
function wsList(o = {}) {
  const w = WS();
  const g = (t, rows, n) => `${secHead(t, n || '')}<div class="card">${rows.map(wsRow).join('')}</div>`;
  return `<div class="scroll"><div class="pad" style="padding-top:${o.bannerTop || 92}px;padding-bottom:112px">${o.banner || ''}${g(L('已固定', 'Pinned'), [w[0]])}${g(L('进行中', 'In progress'), [w[1], w[2]], '2')}${g(L('评审中', 'In review'), [w[3], w[4]], '2')}</div></div>`;
}
const wsNav = (conn = 'ok') => {
  const map = { ok: ['var(--status_green)', L('已连接', 'Connected')], off: ['var(--text_muted)', L('未连接', 'Not connected')], auth: ['var(--status_red)', L('需要重新配对', 'Needs pairing again')] }[conn];
  return `<div class="nav m-immersive">${statusbar()}<div class="in">${iconBtn('chevL', L('返回', 'Back'), { bg: true })}<div class="fill col"><span class="ttl ell" style="font-size:18px">${HOSTS().mac}</span><span class="t-meta row" style="gap:6px;font-weight:400;color:${map[0]}"><i style="width:7px;height:7px;border-radius:99px;background:${map[0]}"></i>${map[1]}</span></div>${iconBtn('more', L('更多操作', 'More actions'), { bg: true })}</div></div>`;
};
const wsBar = (q) => `<div class="abs row m-thin" style="left:12px;right:12px;bottom:24px;height:60px;border-radius:999px;padding:8px;gap:8px;z-index:38;box-shadow:inset 0 0 0 1px var(--floating_card_border)">
  <div class="cbtn" style="width:44px;height:44px;background:var(--translucent_fill)">${ic('sliders', 20)}</div>
  <div class="fill row" style="height:44px;border-radius:99px;padding:0 12px;gap:6px;background:var(--translucent_fill)"><span class="mut">${ic('search', 16)}</span><span class="t-body ${q ? '' : 'mut'} fill ell">${q || L('搜索', 'Search')}</span>${q ? `<span class="mut">${ic('x', 16)}</span>` : ''}</div>
  <div style="width:44px;height:44px;border-radius:99px;flex:none;display:flex;align-items:center;justify-content:center;background:var(--create_action_fill);color:var(--on_create_action_fill)">${ic('plus', 20, 2.2)}</div></div>`;
PAGES.push({
  n: '10', short: 'host-workspaces', name: '主机工作区页：工作区列表 + 底部工具条', android: 'app/h/[hostId]/index.tsx、src/host-screen/host-screen-header.tsx、src/host-screen/host-bottom-bar.tsx',
  comps: 'HdsNavDestination（IMMERSIVE，含副标题连接点）、List + ListItemGroup、底部悬浮工具条（薄材质）、bindSheet（工作区选项）', sizes: '底部工具条高 60（控件 44×44）、左右距 12、底距 24；工作区行最小高 60；兼容 320 vp 窄屏不溢出',
  tokens: 'bg_base, bg_panel, bg_raised, border_subtle, floating_card_border, translucent_fill, create_action_fill, on_create_action_fill, status_green, status_amber, status_red, accent_blue, agent_question, agent_question_text, agent_question_tint, agent_working, agent_done, agent_idle, text_primary, text_secondary, text_muted, radius_pill, radius_surface, space_sm, space_md, space_lg',
  states: {
    normal: () => wrap(wsList() + wsNav('ok') + wsBar()),
    loading: () => wrap(wsNav('ok') + `<div class="abs col" style="inset:0;align-items:center;justify-content:center;gap:12px">${spinner(24)}<span class="t-bs sec">${L('正在加载工作区…', 'Loading workspaces…')}</span></div>` + wsBar()),
    empty: () => wrap(wsNav('ok') + stateView('branch', L('暂无工作区', 'No workspaces'), '', btnSm(L('新建工作区', 'New workspace')), { style: 'position:absolute;inset:88px 0 100px 0' }) + wsBar()),
    error: () => wrap(wsList({ banner: `<div class="banner amber" style="margin-top:8px"><span style="color:var(--status_amber);margin-top:1px">${ic('wifi', 18, 2)}</span><div class="fill"><div style="font-weight:600">${L('自 10 分钟前起离线', 'Offline since 10 min ago')}</div><div class="sec" style="margin-top:2px">${L('请确认电脑已唤醒且 Orca 正在运行', 'Check that your computer is awake and Orca is running')}</div></div><span style="color:var(--accent_blue);font-weight:600;flex:none">${L('重新连接', 'Reconnect')}</span></div>` }) + wsNav('off') + wsBar()),
    authfail: () => wrap(wsList({ banner: `<div class="banner red" style="margin-top:8px"><span style="color:var(--status_red);margin-top:1px">${ic('alert', 18, 2)}</span><div class="fill"><div style="font-weight:600;color:var(--status_red)">${L('配对被拒绝', 'Pairing was refused')}</div><div class="sec" style="margin-top:2px">${L('请在电脑上的 Orca 中重新配对', 'Pair again from Orca on your computer.')}</div><div class="row" style="gap:12px;margin-top:8px;font-weight:600"><span style="color:var(--accent_blue)">${L('重试', 'Retry')}</span><span style="color:var(--accent_blue)">${L('重新配对', 'Pair again')}</span><span style="color:var(--status_red)">${L('移除', 'Remove')}</span></div></div></div>` }) + wsNav('auth') + wsBar()),
    submitting: () => wrap(wsNav('ok') + stateView('search', L('无匹配结果', 'No matches'), '', btnSm(L('清除搜索', 'Clear search')), { style: 'position:absolute;inset:88px 0 100px 0' }) + wsBar('feature/nonexistent')),
    options: () => wrap(wsList() + wsNav('ok') + wsBar() + sheet(L('工作区选项', 'Workspace options'), `<div class="col" style="gap:12px;padding-top:4px"><div class="grp" style="padding:12px 16px"><div class="t-meta mut" style="margin-bottom:8px">${L('分组依据', 'Group by')}</div><div class="seg"><div>${L('无', 'None')}</div><div class="on">${L('状态', 'Status')}</div><div>PR</div><div>${L('项目', 'Project')}</div></div></div>
      <div class="grp" style="padding:12px 16px"><div class="t-meta mut" style="margin-bottom:8px">${L('排序方式', 'Sort by')}</div><div class="seg"><div>${L('智能体活动', 'Agent Activity')}</div><div class="on">${L('最近', 'Recent')}</div><div>${L('手动', 'Manual')}</div></div></div>
      ${grp([lrow({ t: L('隐藏休眠项', 'Hide sleeping'), sw: false }), lrow({ t: L('隐藏默认分支', 'Hide default branch'), sw: true })])}</div>`, { lead: L('重置', 'Reset'), trail: L('完成', 'Done') }))
  },
  labels: { normal: '正常（按状态分组 + 穿透底栏）', loading: '加载：正在加载工作区', empty: '空：暂无工作区', error: '断线：顶部横幅 + 保留缓存列表', authfail: '认证失败横幅（重试 / 重新配对 / 移除）', submitting: '搜索过滤无匹配态', options: '工作区选项半模态' },
  stateNote: '完整覆盖 DESIGN.md 第 6.2 节与第 8 节：断线横幅（status_amber）、认证失败横幅（status_red + 重试/重新配对/移除）、无工作区空态、搜索无结果及 320 vp 窄屏校验。'
});

/* 11 会话页（终端语法高亮取自 mobile-theme.ts GitHub Primer dark syntax*：#79c0ff/#7ee787/#ffa657/#8b949e，无任何表情符号） */
const SCROLLBACK = [
  '<span style="color:#79c0ff">$</span> claude "refactor the auth module to use JWT tokens"',
  '',
  '<span style="color:#ffa657">[*] Working on it...</span>',
  '',
  "I'll refactor the auth module. Here's my plan:",
  '1. Replace session-based auth with JWT',
  '2. Add token refresh endpoint',
  '3. Update middleware',
  '',
  'Let me start by reading the current auth module...',
  '',
  '<span style="color:#7ee787">Reading src/auth/middleware.ts...</span>',
  '<span style="color:#7ee787">Reading src/auth/session.ts...</span>',
  '',
  'I see the current implementation uses express-session.',
  "I'll replace it with jsonwebtoken.",
  '',
  '<span style="color:#ffa657">? Should I also update the tests?</span> <span style="color:#8b949e">(y/n)</span>'
];
const sessNav = (o = {}) => `<div class="nav m-immersive">${statusbar()}<div class="in" style="gap:6px">${iconBtn('chevL', L('返回工作树', 'Back to worktrees'), { bg: true })}<div class="fill col" style="min-width:0;margin-left:2px"><span class="row" style="gap:6px"><span class="sec">${ic('terminal', 15, 2)}</span><span class="t-headline ell" style="font-weight:600">${o.ttl || 'Claude — auth refactor'}</span></span><span class="t-meta row ell" style="gap:6px;font-weight:400;color:${o.sub ? o.subc : 'var(--text_secondary)'}">${o.sub ? `<i style="width:7px;height:7px;border-radius:99px;background:${o.subc};flex:none"></i>` : ''}<span class="ell">${o.sub || 'manta-1 · orca'}</span></span></div>${iconBtn('more', L('更多会话操作', 'More session actions'), { bg: true })}<div class="ib bg" style="font-size:13px;font-weight:700;width:auto;min-width:38px;padding:0 10px">${o.tabCount ?? 3}</div></div></div>`;
const tabStrip = (o = {}) => `<div class="abs row" style="top:88px;left:0;right:0;height:44px;padding:0 12px;gap:8px;background:var(--bg_base);border-bottom:1px solid var(--border_subtle);z-index:30;overflow:hidden">${o.skel ? [0, 1].map(() => sk('96px', 28, 'border-radius:99px')).join('') : o.empty ? `<span class="t-meta mut">${L('暂无打开的会话标签页', 'No open session tabs')}</span>` : [['Claude — auth refactor', 1, 'question'], ['zsh', 0, 'idle'], ['pnpm dev', 0, 'working']].map(([t, on, s]) => `<div class="row t-meta" style="gap:6px;height:30px;padding:0 10px;border-radius:99px;flex:none;font-weight:${on ? 600 : 500};background:${on ? 'var(--translucent_fill)' : 'transparent'};color:${on ? 'var(--text_primary)' : 'var(--text_secondary)'}">${agentDot(s)}<span>${t}</span></div>`).join('')}</div>`;
const keyRow = () => `<div class="row" style="gap:6px;padding:0 12px;height:38px;overflow:hidden">${['Esc', 'Tab', 'Shift+Tab', 'Ctrl+C', 'Up', 'Down', 'Left', 'Right'].map((k, idx) => {
  const disp = idx === 2 ? 'Shift+Tab' : idx === 4 ? ic('up', 14, 2) : idx === 5 ? ic('chevD', 14, 2).replace('M6 9l6 6 6-6', 'M12 5v14M19 12l-7 7-7-7') : idx === 6 ? ic('arrowL', 14, 2) : idx === 7 ? ic('arrowR', 14, 2) : k;
  return `<div class="keycap" style="height:34px;min-width:${k.length > 5 ? 74 : k.length > 3 ? 52 : 40}px;padding:0 10px">${disp}</div>`;
}).join('')}</div>`;
const composer = (o = {}) => `<div class="comp ${OPT.mat ? 'm-float' : 'm-composer'}" style="margin:0 12px;${o.live ? 'box-shadow:inset 0 0 0 1.5px var(--status_green)' : ''}"><div class="cbtn">${ic('clipattach', 18)}</div><div class="fill col" style="min-width:0">${o.live ? `<span class="t-meta ell" style="color:var(--status_green);font-weight:600">${L('终端实时输入', 'Live terminal input')}</span><span class="t-meta sec ell" style="font-weight:400">${L('输入的文本会直接发送到当前终端', 'Typed text is sent directly to the active terminal')}</span>` : `<span class="t-body ${o.text ? '' : 'mut'} ell">${o.text || L('在终端中输入', 'Type into terminal')}</span>`}</div><div class="cbtn">${ic('mic', 18)}</div><div class="cbtn send ${o.text || o.live ? '' : 'dis'}" style="${o.text || o.live ? '' : 'opacity:.4'}">${o.busy ? spinner(18, 'var(--bg_base)') : ic('up', 18, 2.4)}</div></div>`;
function sess(o = {}) {
  return `<div class="abs" style="top:132px;left:0;right:0;bottom:0;background:var(--terminal_bg)">${o.empty ? `<div class="state" style="position:absolute;inset:0 0 116px 0;color:var(--on_accent)"><span style="opacity:.55">${ic('terminal', 26, 1.7)}</span><div class="st" style="color:#fafafa">${L('暂无运行中的终端', 'No active terminal')}</div><div class="sm_" style="color:#acacac">${L('新建终端标签页以在此工作区输入命令', 'Open a new terminal tab to run commands in this workspace.')}</div><div class="row" style="margin-top:12px"><div class="btn sm" style="background:rgba(120,120,128,0.36);color:#fafafa;border-color:rgba(255,255,255,0.14)">${ic('plus', 15, 2.2)}${L('新建终端', 'New terminal')}</div></div></div>` : terminal(o.lines || SCROLLBACK, 'height:100%;padding-top:12px')}</div>${o.over || ''}
  ${tabStrip(o)}${sessNav(o)}${o.empty ? '' : `<div class="abs col m-thin" style="left:0;right:0;bottom:0;padding:6px 0 28px;z-index:38;gap:6px">${keyRow()}${composer(o)}</div>`}`;
}
PAGES.push({
  n: '11', short: 'session', name: '会话页：标题区 / 标签条 / 终端 / 快捷键行 / 回复输入区 / Live', android: 'app/h/[hostId]/session/[worktreeId].tsx、src/session/MobileSessionHeader.tsx、MobileSessionCommandDock.tsx、src/terminal/*',
  comps: 'HdsNavDestination（IMMERSIVE，标题块+⋯+标签计数）、原生会话标签条、ArkWeb（xterm.js 独立深色终端区）、原生横向滚动快捷键行、原生 composer（薄材质外框）', sizes: '标题栏 56；标签条高 44；终端区浅/深主题恒为 terminal_bg；键帽高 34 radius_control；composer 最小高 48 radius_floating；支持 320 vp 窄屏',
  tokens: 'terminal_bg, bg_base, bg_raised, translucent_fill, border_subtle, floating_card_border, composer_surface, composer_border, composer_control, surface_bright, status_green, status_amber, accent_blue, agent_question, agent_working, agent_idle, text_primary, text_secondary, text_muted, radius_floating, radius_control, radius_pill, space_xs, space_sm, space_md',
  states: {
    normal: () => wrap(sess({})),
    loading: () => wrap(sess({ skel: true, lines: ['', '', '  ' + L('正在连接到 MacBook Pro…', 'Connecting to MacBook Pro…')], sub: L('正在连接…', 'Connecting…'), subc: 'var(--status_amber)' })),
    empty: () => wrap(sess({ empty: true, ttl: 'manta-1', tabCount: 0 })),
    error: () => wrap(sess({ sub: L('已断开连接', 'Disconnected'), subc: 'var(--text_muted)', over: `<div class="abs banner amber m-float" style="top:144px;left:12px;right:12px;z-index:36;align-items:center"><span style="color:var(--status_amber)">${ic('wifi', 18, 2)}</span><span class="fill ell" style="font-weight:600">${L('已断开连接 · 终端内容可能已过期', 'Disconnected · terminal may be out of date')}</span><span style="color:var(--accent_blue);font-weight:600;flex:none">${L('重试', 'Retry')}</span></div>` })),
    submitting: () => wrap(sess({ text: 'y', busy: true })),
    live: () => wrap(sess({ live: true }))
  },
  labels: { normal: '正常（终端回放 + 待输入）', loading: '加载（连接主机与订阅终端）', empty: '空：无打开终端标签页', error: '断线（顶部横幅 + 保留回放）', submitting: '提交中（发送按钮加载 + 保留原文）', live: 'Live 实时输入模式' },
  stateNote: '终端区域在浅色、深色两套主题下均固定使用 terminal_bg（#1a1b26），上方会话标签条与下方快捷键行/回复输入区均为原生 ArkUI 组件。'
});

/* 12 会话标签长按菜单 */
PAGES.push({
  n: '12', short: 'tab-menu', name: '会话标签长按菜单', android: 'src/session/tabs/MobileTerminalTabActionSheet.tsx、mobile-bulk-close-sheet-actions.ts、MobileSessionTabStopConfirm.tsx',
  comps: 'Menu + 厚材质（锚定会话标签）、ImmersiveDialog（批量关闭确认对话框）', sizes: '菜单宽 ≥ 232、项高 44、radius_surface 16；对话框圆角 radius_floating 24',
  tokens: 'sheet_surface, sheet_group, floating_card_border, translucent_fill, status_red, on_status_red, text_primary, text_secondary, radius_surface, radius_floating, radius_control',
  states: {
    normal: () => wrap(sess({ over: `<div class="scrim"></div>${menu([{ icon: 'message', t: L('切换到聊天', 'Switch to chat') }, { icon: 'desktop', t: L('切换到桌面模式', 'Switch to desktop') }, { icon: 'pencil', t: L('重命名', 'Rename') }, { icon: 'trash', t: L('清空终端', 'Clear terminal') }, { icon: 'x', t: L('关闭标签页', 'Close tab'), dg: true }, { icon: 'x', t: L('关闭其他标签页', 'Close other tabs'), dg: true }, { icon: 'arrowL', t: L('关闭左侧标签页', 'Close tabs to the left'), dg: true }, { icon: 'arrowR', t: L('关闭右侧标签页', 'Close tabs to the right'), dg: true }], 'left:12px;top:134px;min-width:236px')}` })),
    confirm: () => wrap(sess({ over: dialog(L('要关闭其他 2 个标签页吗？', 'Close 2 other tabs?'), L('“Claude — auth refactor”仍在工作，关闭其他标签页不会影响它', '“Claude — auth refactor” keeps working; closing other tabs does not affect it.'), `<div class="row" style="gap:8px"><div class="btn s" style="background:var(--sheet_group);color:var(--text_primary);height:44px;font-weight:600">${L('取消', 'Cancel')}</div><div class="btn danger" style="height:44px">${L('关闭 2 个标签页', 'Close 2 tabs')}</div></div>`) }))
  },
  labels: { normal: '正常（长按标签菜单：关闭 / 其他 / 左侧 / 右侧）', confirm: '危险操作：批量关闭确认对话框' },
  stateNote: '上下文菜单与确认弹窗依托会话页存在，无独立加载/空/断线态。“关闭左侧 / 右侧标签页”按 DESIGN.md 第 10.2 节补齐（Android 当前源码仅有“关闭标签页 / 关闭其他标签页”，已记入索引差异与待确认清单）。'
});

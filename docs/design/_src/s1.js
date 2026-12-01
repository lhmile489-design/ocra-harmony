/* 批次 1 页面 01–06：启动、引导、配对、首页框架 */
const PAGES = [];
const HOSTS = () => ({ mac: L('MacBook Pro', 'MacBook Pro'), srv: 'dev-server', addr: '192.168.0.10:6768' });

function secHead(title, count, link) {
  return `<div class="row" style="padding:16px 4px 8px;gap:8px"><span class="t-bl fill" style="font-weight:600">${title}${count ? `<span class="mut" style="font-weight:500;margin-left:8px">${count}</span>` : ''}</span>${link ? `<span class="t-bs" style="color:var(--accent_blue)">${link}</span>` : ''}</div>`;
}
function hostRow(o) {
  return `<div class="lrow" style="min-height:56px;padding:9px 14px 9px 16px;align-items:flex-start;gap:8px">
    <span style="width:24px;height:20px;margin-top:9px;display:flex;align-items:center;justify-content:center;flex:none"><i style="width:8px;height:8px;border-radius:999px;background:${o.dot}"></i></span>
    <div class="fill col" style="gap:1px"><span class="t-headline ell" style="font-weight:500">${o.title}</span>
      <span class="t-body sec" style="line-height:1.3"><span style="color:${o.sc || 'var(--text_muted)'}">${o.status}</span>${o.machine ? ' · ' + o.machine : ''}</span>
      ${(o.details || []).map(d => `<span class="t-body mut" style="line-height:1.3;margin-top:2px">${d}</span>`).join('')}</div>
    <div class="row" style="gap:6px;align-self:center">${o.need ? `<span class="cnt">${o.need}</span>` : ''}<span class="mut">${ic('chevR', 16)}</span></div></div>`;
}
function agentRow(o) {
  const S = STATE_LABEL();
  const pre = o.needs ? `<span style="color:${o.state === 'failed' ? 'var(--status_red)' : 'var(--agent_question_text)'};font-weight:600">${S[o.state]}</span> · ` : '';
  return `<div class="lrow" style="align-items:flex-start;padding:9px 14px 10px 16px;gap:8px;${o.stale ? 'opacity:.45' : ''}">
    <span style="width:24px;height:20px;margin-top:0;display:flex;align-items:center;justify-content:center;flex:none">${agentDot(o.state)}</span>
    <div class="fill col" style="gap:3px"><div class="row" style="gap:8px"><span class="t-headline fill ell" style="font-weight:${o.unread ? 600 : 500}">${o.title}</span>${o.needs && o.state === 'question' ? `<span class="tag">${L('需要你', 'Needs you')}</span>` : ''}<span class="t-meta mut">${o.age}</span></div>
      ${o.preview ? `<span class="t-body sec" style="line-height:1.35;display:-webkit-box;-webkit-line-clamp:2;-webkit-box-orient:vertical;overflow:hidden">${pre}${o.preview}</span>` : ''}
      <div class="row t-meta mut" style="gap:6px;font-weight:400"><span style="width:13px;height:13px;border-radius:4px;background:var(--bg_raised);display:inline-flex;align-items:center;justify-content:center;font-size:9px;font-weight:700;color:var(--text_secondary)">${o.agent}</span><span class="ell">${o.place}</span>${o.unread ? `<span style="margin-left:auto;color:var(--status_amber)">${ic('bell', 12, 2, 'var(--status_amber)')}</span>` : ''}</div></div></div>`;
}
const AG = () => [
  { state: 'question', needs: true, title: L('Investigate mobile lag scenario 1', 'Investigate mobile lag scenario 1'), preview: L('应该先运行哪个测试套件？', 'Which test suite should I run first?'), place: 'manta-1 · orca', age: L('刚刚', 'just now'), agent: 'C', unread: true },
  { state: 'working', title: 'Mobile lag 5', preview: L('正在运行聚焦检查', 'Running focused checks'), place: 'otter-3 · mobile', age: L('2 分钟', '2m'), agent: 'X' },
  { state: 'working', title: L('重构 auth 模块', 'Refactor the auth module'), preview: L('读取 src/auth/middleware.ts', 'Reading src/auth/middleware.ts'), place: 'squid-4 · runtime', age: L('9 分钟', '9m'), agent: 'C' },
  { state: 'done', title: L('更新文档站点', 'Update the docs site'), preview: L('测试已通过', 'Tests are passing.'), place: 'turtle-6 · docs', age: L('1 小时', '1h'), agent: 'X' },
  { state: 'failed', needs: true, title: L('修复 CI 构建', 'Fix the CI build'), preview: L('构建在第 3 步失败', 'The build failed at step 3'), place: 'beluga-7 · api', age: L('3 小时', '3h'), agent: 'C' }
];
const feedTitle = () => navPrimary(L('动态', 'Feed'), iconBtn('gear', L('设置', 'Settings'), { big: true, s: 22 }));

/* 内容延伸到悬浮 HdsTabs 下方，使穿透模糊在视觉上真实可见 */
function feedBody(o = {}) {
  const H = HOSTS();
  const hosts = o.hosts || [
    hostRow({ title: H.mac, dot: 'var(--status_green)', status: L('3 个工作区 · 1 个活跃', '3 worktrees · 1 active'), machine: 'macOS', need: 2 }),
    hostRow({ title: H.srv, dot: 'var(--status_red)', sc: 'var(--status_red)', status: L('离线 · 仅限同一 Wi-Fi', 'Offline · same Wi-Fi only'), machine: 'Linux' })
  ];
  const rows = AG();
  return `<div class="scroll"><div class="pad" style="padding-top:88px;padding-bottom:120px">
    ${o.banner || ''}${o.pre || ''}
    ${o.noAgents ? '' : `${secHead(L('活跃', 'Active'), '3', L('查看所有智能体', 'See all agents'))}
    <div class="card">${[rows[0], rows[1], rows[2]].map(agentRow).join('')}</div>`}
    ${secHead(L('电脑', 'Computers'))}
    <div class="card">${hosts.join('')}<div class="lrow" style="min-height:44px"><span style="width:24px;display:flex;justify-content:center;color:var(--accent_blue)">${ic('plus', 18, 2)}</span><span class="t-headline" style="font-weight:400;color:var(--accent_blue)">${L('配对电脑', 'Pair a computer')}</span></div></div>
    <div class="card" style="margin-top:16px"><div class="lrow" style="min-height:48px"><span class="sec">${ic('list', 17)}</span><span class="t-headline fill" style="font-weight:400">${L('任务', 'Tasks')}</span><span class="mut">${ic('chevR', 16)}</span></div></div>
    <div class="card" style="margin-top:16px"><div class="lrow" style="min-height:52px"><span style="color:var(--accent_blue)">${ic('up', 18, 2)}</span><span class="t-bl fill">${L('Orca 0.0.73 已可用', 'Orca 0.0.73 is available')}</span><span class="btn sm" style="height:28px;color:var(--accent_blue)">${L('更新', 'Update')}</span></div></div>
  </div></div>`;
}
const feedSkeleton = () => `<div class="scroll"><div class="pad" style="padding-top:104px">
  ${sk('72px', 14, 'margin:16px 4px 12px')}<div class="card">${[0, 1, 2].map(() => `<div class="lrow" style="gap:12px;min-height:72px"><div class="sk" style="width:12px;height:12px;border-radius:99px"></div><div class="fill col" style="gap:8px">${sk('70%', 14)}${sk('46%', 11)}</div></div>`).join('')}</div>
  ${sk('48px', 14, 'margin:24px 4px 12px')}<div class="card">${[0, 1].map(() => `<div class="lrow" style="gap:12px;min-height:60px"><div class="sk" style="width:8px;height:8px;border-radius:99px"></div><div class="fill col" style="gap:8px">${sk('42%', 14)}${sk('62%', 11)}</div></div>`).join('')}</div></div></div>`;
const homeFrame = (inner, o = {}) => wrap(`${inner}${o.fab === false ? '' : fab()}${o.tabs || tabs('feed', { agents: 2 })}`);

/* 01 启动页（直接使用 mobile/assets/splash-icon.png） */
PAGES.push({
  n: '01', short: 'splash', name: '启动页', android: 'app.json splash（#111111 + assets/splash-icon.png）、assets/icon.png',
  comps: 'UIAbility 启动窗口（module.json5 startWindowBackground / startWindowIcon）', sizes: '画布 360×780 vp；品牌标识宽 112 vp 居中；无标题栏与底栏',
  tokens: 'start_window_bg, text_primary',
  states: {
    normal: () => wrap(`${statusbar('var(--on_accent)')}<div class="abs" style="inset:0;background:var(--start_window_bg);display:flex;align-items:center;justify-content:center"><img src="${ASSET_SPLASH}" alt="Orca" style="width:112px;height:auto;object-fit:contain"/></div>`, '', 'var(--on_accent)')
  },
  labels: { normal: '正常（启动闪屏）' },
  stateNote: '系统级启动窗口无加载/空/错误态（与 Android 一致：保持闪屏直到主题与语言读取就绪后直接进入首页）。浅色与深色模式均固定使用 start_window_bg（#111111）。'
});

/* 02 首次引导 */
const onbTop = (step) => `<div class="abs row" style="top:44px;left:20px;right:20px;gap:8px"><span style="color:var(--text_primary)">${LOGO(20)}</span><span class="t-bl" style="font-size:17px;font-weight:700">Orca</span><div class="abs row" style="left:50%;margin-left:-18px;gap:7px"><i style="width:${step === 1 ? 22 : 7}px;height:7px;border-radius:99px;background:${step === 1 ? 'var(--text_primary)' : 'var(--border_subtle)'}"></i><i style="width:${step === 2 ? 22 : 7}px;height:7px;border-radius:99px;background:${step === 2 ? 'var(--text_primary)' : 'var(--border_subtle)'}"></i></div></div>`;
function onbStep1(busy, err) {
  return wrap(`${statusbar()}${onbTop(1)}
  <div class="abs col" style="top:120px;bottom:190px;left:24px;right:24px;align-items:center;justify-content:center;text-align:center">
    <div style="width:64px;height:64px;border-radius:10px;background:var(--bg_raised);display:flex;align-items:center;justify-content:center;margin-bottom:24px">${ic('message', 30, 1.8)}</div>
    <div style="font-size:22px;font-weight:700;letter-spacing:-.3px;line-height:1.25">${L('以何种方式打开会话？', 'How should sessions open?')}</div>
    <div class="t-body sec" style="margin-top:12px;line-height:1.5;max-width:320px">${L('你可以随时在“设置” → “聊天界面”中更改', 'You can change this any time in Settings → Chat UI.')}</div></div>
  <div class="abs col" style="left:16px;right:16px;bottom:34px;gap:8px">${err ? `<div class="t-meta" style="color:var(--status_red);text-align:center;line-height:1.5;font-weight:400">${L('无法保存选择。请重试', 'Your choice could not be saved. Try again.')}</div>` : ''}
    ${btnP(L('使用聊天界面', 'Use Chat UI'), { busy })}${btnS(L('继续使用终端', 'Keep terminal'), { dis: busy })}</div>`);
}
function onbStep2() {
  const ban = (t, b) => `<div class="row" style="gap:12px;background:var(--bg_panel);border:1px solid var(--border_subtle);border-radius:16px;padding:12px;align-items:flex-start"><div style="width:32px;height:32px;border-radius:10px;background:var(--bg_raised);display:flex;align-items:center;justify-content:center">${LOGO(12)}</div><div class="fill col"><div class="row t-meta mut" style="justify-content:space-between;margin-bottom:2px"><span style="font-weight:600">Orca</span><span style="font-weight:400">${L('现在', 'now')}</span></div><span class="t-body" style="font-weight:600">${t}</span><span class="t-meta sec" style="font-weight:400;margin-top:1px">${b}</span></div></div>`;
  return wrap(`${statusbar()}${onbTop(2)}
  <div class="abs col" style="top:124px;left:24px;right:24px;align-items:center;text-align:center">
    <div class="col" style="width:100%;max-width:320px;gap:8px;margin-bottom:36px;text-align:left">${ban(L('Codex 已完成', 'Codex finished'), L('测试已通过', 'Tests are passing.'))}${ban(L('Claude 需要输入', 'Claude needs input'), L('等待你的回应', 'Waiting on you.'))}</div>
    <div style="font-size:22px;font-weight:700;letter-spacing:-.3px;line-height:1.25">${L('智能体需要你时，及时收到提醒', 'Don’t miss when an agent needs you')}</div>
    <div class="t-body sec" style="margin-top:12px;line-height:1.5;max-width:330px">${L('电脑空闲时，如果智能体已完成或需要你处理，Orca 的推送服务会通知这部手机', 'Orca’s push service tells this phone when an agent finishes or needs you while your computer is idle.')}</div></div>
  <div class="abs col" style="left:16px;right:16px;bottom:34px;gap:8px">${btnP(L('启用通知', 'Enable notifications'))}${btnS(L('暂不', 'Not now'))}</div>`);
}
PAGES.push({
  n: '02', short: 'onboarding', name: '首次引导', android: 'app/mobile-onboarding.tsx、src/onboarding/MobileOnboardingPage.tsx、NotificationOnboardingPreview.tsx',
  comps: 'NavDestination 全屏模态（隐藏返回键）、Swiper（禁手势翻页）、Button、自绘进度胶囊点', sizes: '英雄块 64×64 radius_tile；通知示意卡 radius_surface 内距 12；主按钮 48、次按钮 44；页边距 16/24',
  tokens: 'bg_base, bg_panel, bg_raised, border_subtle, text_primary, text_secondary, text_muted, surface_bright, status_red, text_display, text_body, text_meta, radius_tile, radius_surface, radius_control, radius_pill, space_sm, space_md, space_lg, space_xl',
  states: { normal: () => onbStep1(false, false), notifications: onbStep2, submitting: () => onbStep1(true, false), error: () => onbStep1(false, true) },
  labels: { normal: '步骤 1：会话打开方式', notifications: '步骤 2：通知开启引导（HM-F05）', submitting: '提交中（按钮内加载）', error: '错误：保存失败' },
  stateNote: '首次配对成功后作为不可返回模态弹出，本地同步展示，无加载/空态。步骤 2 同时覆盖 app/notification-opt-in.tsx（Android 中该路由重定向至此）。'
});

/* 03 配对：配对码输入 */
function backdropUnpaired() {
  return `${feedTitle()}<div class="abs col" style="top:88px;bottom:0;left:0;right:0;align-items:center;justify-content:center;gap:8px;text-align:center;padding:0 40px 156px"><span class="mut">${ic('laptop', 30, 1.6)}</span><div class="t-headline">${L('连接你的电脑', 'Connect your computer')}</div><div class="t-body sec" style="max-width:280px;line-height:1.45">${L('在电脑上打开 Orca，然后前往“设置” → “移动端”', 'Open Orca on your computer, then Settings → Mobile.')}</div></div>
  <div class="abs col" style="left:16px;right:16px;bottom:104px;gap:8px">${btnP(L('扫描二维码', 'Scan code'), { icon: 'scan' })}${btnS(L('粘贴配对码', 'Paste code'), { icon: 'clip' })}</div>${tabs('feed')}`;
}
function pasteSheet(o = {}) {
  const val = o.val ? `<span class="fill ell" style="font-size:15px">${o.val}</span>` : `<span class="fill ell mut" style="font-size:15px">${L('orca://pair?code=... 或粘贴配对码', 'orca://pair?code=... or paste the code')}</span>`;
  return sheet(L('粘贴配对码', 'Paste pairing code'), `<div class="inp bd" style="margin-top:4px;${o.err ? 'border-color:var(--status_red)' : ''}">${val}</div>${sectionNote(o.err || L('复制电脑上二维码下方显示的配对码', 'Copy the code shown under the QR on your computer.'), o.err ? 'var(--status_red)' : '')}`,
    { lead: L('取消', 'Cancel'), trail: o.busy ? spinner(18, 'var(--text_primary)') : L('保存', 'Save'), trailDim: !o.val, style: 'padding-bottom:288px' }) + `<div class="abs" style="left:0;right:0;bottom:0;height:268px;background:var(--bg_raised);border-top:1px solid var(--border_subtle);z-index:57;display:flex;align-items:center;justify-content:center;color:var(--text_muted);font-size:13px"><span>${L('系统软键盘区域（268 vp）', 'System keyboard area (268 vp)')}</span></div>`;
}
PAGES.push({
  n: '03', short: 'pair-code', name: '配对：输入配对码 / 连接方式', android: 'app/pair.tsx、src/home/MobileHomeEmptyState.tsx、src/components/sheets/TextInputModal.tsx、src/pairing/pre-profile-pairing-coordinator.ts',
  comps: 'bindSheet + 厚材质（粘贴配对码半模态）、TextInput（input_border 3:1 描边）、Button、HdsNavigation + HdsTabs 背景层', sizes: '半模态顶部圆角 radius_surface 16；拖拽条 36×5；弹层头高 52；输入框高 48；主/次按钮 48/44',
  tokens: 'sheet_surface, sheet_group, bg_base, bg_raised, border_subtle, floating_card_border, input_border, text_primary, text_secondary, text_muted, surface_bright, status_red, radius_surface, radius_control, radius_pill, space_sm, space_md, space_lg',
  states: {
    normal: () => wrap(backdropUnpaired() + pasteSheet({ val: 'orca://pair?code=Zm9vYmFyLTAxMjM0NTY3ODk' })),
    empty: () => wrap(backdropUnpaired() + pasteSheet()),
    submitting: () => wrap(backdropUnpaired() + pasteSheet({ val: 'orca://pair?code=Zm9vYmFyLTAxMjM0NTY3ODk', busy: true })),
    loading: () => wrap(`${statusbar()}<div class="abs" style="inset:0;display:flex;align-items:center;justify-content:center">${spinner(32)}</div>`),
    error: () => wrap(`${statusbar()}<div class="abs col" style="inset:0;align-items:center;justify-content:center;padding:0 24px;gap:24px"><div class="t-body" style="color:var(--status_red);text-align:center">${L('缺少配对码', 'Missing pairing code')}</div><div class="btn p" style="width:auto;height:44px;padding:0 24px;font-size:14px">${L('返回首页', 'Back to home')}</div></div>`)
  },
  labels: { normal: '正常（已粘贴配对码）', empty: '空输入（保存按钮禁用 0.4）', submitting: '提交中', loading: '加载：深链解析跳转（pair.tsx）', error: '错误：缺少配对码（pair.tsx）' },
  stateNote: '重要事实：Android 源码配对阶段无手动“Relay / 局域网”选择器——配对码内含直连地址与可选 Relay，客户端自动并行竞速选路；连接路径展示与直连地址修改位于主机长按菜单及编辑主机页（B1-09）。'
});

/* 04 扫码配对 */
const scanNav = (title) => `<div class="nav" style="background:transparent">${statusbar('var(--on_accent)')}<div class="in">${iconBtn('chevL', L('返回', 'Back'), { bg: true })}<div class="ttl fill" style="color:var(--on_accent);font-size:18px;font-weight:600;text-align:center;margin-right:40px">${title || ''}</div></div></div>`;
function scanCam() {
  const c = (s) => `position:absolute;width:28px;height:28px;border:2.5px solid var(--on_accent);opacity:.72;${s}`;
  return `<div class="abs" style="inset:0;background:var(--start_window_bg)">
    <div class="abs" style="left:50%;top:50%;width:223px;height:223px;margin:-130px 0 0 -111px"><i style="${c('left:0;top:0;border-right:0;border-bottom:0;border-radius:4px 0 0 0')}"></i><i style="${c('right:0;top:0;border-left:0;border-bottom:0;border-radius:0 4px 0 0')}"></i><i style="${c('left:0;bottom:0;border-right:0;border-top:0;border-radius:0 0 0 4px')}"></i><i style="${c('right:0;bottom:0;border-left:0;border-top:0;border-radius:0 0 4px 0')}"></i></div></div>
  <div class="abs col" style="left:0;right:0;bottom:0;align-items:center;gap:16px;padding:48px 24px 36px;background:linear-gradient(to bottom,transparent,var(--start_window_bg))"><div style="color:var(--on_accent);font-size:15px;font-weight:500;text-align:center">${L('将相机对准电脑上 Orca 中的二维码', 'Point at the code in Orca on your computer')}</div><div class="row m-float" style="gap:8px;height:44px;padding:0 20px;border-radius:999px;color:var(--on_accent);font-size:15px;font-weight:600">${ic('clip', 17, 2)}${L('粘贴配对码', 'Paste code')}</div></div>`;
}
const connecting = (paired) => `<div class="abs col" style="inset:0;align-items:center;justify-content:center">${paired ? `<div style="width:36px;height:36px;border-radius:99px;background:var(--status_green);color:var(--bg_base);display:flex;align-items:center;justify-content:center">${ic('check', 22, 3)}</div>` : spinner(32)}<div class="t-body sec" style="margin-top:16px">${paired ? L('已连接', 'Connected') : L('正在连接…', 'Connecting…')}</div></div>`;
const pairErr = (msg, a, b) => stateView('alert', L('无法配对', 'Couldn’t pair'), msg, a + (b || ''), { details: true });
PAGES.push({
  n: '04', short: 'pair-scan', name: '扫码配对', android: 'app/pair-scan.tsx、src/pairing/pairing-visuals.tsx、src/pair-scan-styles.ts',
  comps: 'HdsNavDestination（相机态透明叠层，其余态 IMMERSIVE）、XComponent / ScanKit 相机预览、Button', sizes: '取景框 223×223 vp（0.62×屏宽）、四角 28×28 线宽 2.5 radius_mark；底部粘贴胶囊高 44 radius_pill',
  tokens: 'start_window_bg, on_accent, bg_base, bg_raised, border_subtle, status_green, text_primary, text_secondary, text_muted, radius_pill, radius_control, radius_mark, space_sm, space_lg, space_xl',
  states: {
    normal: () => wrap(scanCam() + scanNav(L('扫描二维码', 'Scan code')), '', 'var(--on_accent)'),
    loading: () => wrap(`<div class="abs" style="inset:0;background:var(--start_window_bg);display:flex;align-items:center;justify-content:center">${spinner(28, 'var(--on_accent)')}</div>` + scanNav(L('扫描二维码', 'Scan code')), '', 'var(--on_accent)'),
    empty: () => wrap(`${navSecondary(L('扫描二维码', 'Scan code'))}${stateView('camoff', L('相机已关闭', 'Camera is off'), L('允许使用相机扫描，或粘贴配对码', 'Allow the camera to scan, or paste the code.'), btnSm(L('粘贴配对码', 'Paste code')) + btnSm(L('允许使用相机', 'Allow camera')))}`),
    submitting: () => wrap(`${navSecondary('')}${connecting(false)}`),
    paired: () => wrap(`${navSecondary('')}${connecting(true)}`),
    error: () => wrap(`${navSecondary('')}${pairErr(L('此配对码已过期或已被使用，请在电脑上显示新的配对码', 'This code expired or was already used. Show a new one on your computer.'), btnSm(L('粘贴配对码', 'Paste code')), btnSm(L('重试', 'Try again')))}`)
  },
  labels: { normal: '正常（相机取景）', loading: '加载（相机初始化）', empty: '空：相机未授权', submitting: '提交中：正在连接（25s 超时）', paired: '配对成功反馈（450ms）', error: '错误：配对码已过期/无效' },
  stateNote: '相机蒙层与取景框在亮/暗主题下均叠在实景画面之上（列入力牌缺口提议）。'
});

/* 05 配对确认 */
PAGES.push({
  n: '05', short: 'pair-confirm', name: '配对确认', android: 'app/pair-confirm.tsx、src/pairing/pair-confirm-state.ts',
  comps: 'HdsNavDestination（IMMERSIVE，无标题，左返回）、居中状态区、Button', sizes: '主按钮 48、次按钮 44；图标 24；说明最大宽 280 vp',
  tokens: 'bg_base, bg_raised, border_subtle, text_primary, text_secondary, text_muted, surface_bright, status_green, radius_control, space_sm, space_lg',
  states: {
    normal: () => wrap(`${navSecondary('')}${stateView('laptop', L('要与这台电脑配对吗？', 'Pair with this computer?'), L('只与你信任的电脑配对', 'Only pair with a computer you trust.'), '', { style: 'position:absolute;inset:88px 0 140px 0' })}<div class="abs col" style="left:16px;right:16px;bottom:34px;gap:8px">${btnP(L('配对', 'Pair'))}${btnS(L('取消', 'Cancel'))}</div>`),
    loading: () => wrap(`${navSecondary('')}<div class="abs" style="inset:0;display:flex;align-items:center;justify-content:center">${spinner(28)}</div>`),
    empty: () => wrap(`${navSecondary('')}${stateView('alert', L('无法配对', 'Couldn’t pair'), L('缺少配对码', 'Missing pairing code'), btnSm(L('返回首页', 'Back to home')))}`),
    submitting: () => wrap(`${navSecondary('')}${connecting(false)}`),
    error: () => wrap(`${navSecondary('')}${stateView('alert', L('无法配对', 'Couldn’t pair'), L('你的电脑在 25 秒内没有响应', 'Your computer didn’t answer in 25 seconds.'), btnSm(L('返回首页', 'Back to home')), { details: true })}`)
  },
  labels: { normal: '正常（待确认配对）', loading: '加载（校验配对邀约）', empty: '空：缺少配对码', submitting: '提交中：正在连接', error: '错误：连接超时' },
  stateNote: '外部深链或服务配对进入本页，防止未知链接静默绑定未信任主机。'
});

/* 06 首页框架 */
PAGES.push({
  n: '06', short: 'home-frame', name: '首页框架 + 悬浮 5 Tab', android: 'src/home/MobileHomeScreen.tsx、src/home/tabs/MobileHomeTabBar.tsx、home-tab-icons.tsx、MobileHomeFab.tsx',
  comps: 'HdsNavigation（一级页 ADAPTIVE + GRADIENT_BLUR 滚动渐变模糊）、HdsTabs（barOverlap + barFloatingStyle ADAPTIVE + adaptToHandedness 智感握姿）、悬浮新建按钮', sizes: '标题栏 56（+状态栏 32）；悬浮 Tab 高 64、左右距 12、底距 20；FAB 56×56 右距 18；角标高 17',
  tokens: 'bg_base, bg_panel, bg_raised, border_subtle, floating_card_border, translucent_fill, text_primary, text_secondary, text_muted, status_amber, status_green, status_red, create_action_fill, on_create_action_fill, text_display, radius_pill, radius_surface, space_lg',
  states: {
    normal: () => homeFrame(feedBody({}) + feedTitle()),
    badges: () => homeFrame(feedBody({}) + feedTitle(), { tabs: tabs('agents', { bots: 3, agents: 128 }) }),
    loading: () => homeFrame(feedTitle() + feedSkeleton(), { fab: false }),
    empty: () => wrap(backdropUnpaired()),
    error: () => homeFrame(feedBody({ banner: `<div class="banner amber" style="margin-bottom:4px"><span style="color:var(--status_amber);margin-top:1px">${ic('wifi', 18, 2)}</span><div class="fill"><div style="font-weight:600">${L('正在重新连接…', 'Reconnecting…')}</div><div class="sec" style="margin-top:2px">${L('已显示的数据可能已过期', 'Data shown may be out of date')}</div></div><span style="color:var(--accent_blue);font-weight:600">${L('重试', 'Retry')}</span></div>` }) + feedTitle())
  },
  labels: { normal: '正常（动态选中 + 沉浸光感穿透）', badges: '角标上限 99+ 与多角标态', loading: '加载（列表骨架）', empty: '空：无主机引导配对', error: '断线重连横幅（DESIGN 第 8 节）' },
  stateNote: '按 DESIGN.md 第 4、5 节将 Android 贴底 Tab 升级为 HdsTabs 悬浮胶囊底栏，内容延伸至底栏下方产生穿透磨砂；另出 B1-06-*-nomaterial.png 展示不支持材质时的实色细线降级。'
});

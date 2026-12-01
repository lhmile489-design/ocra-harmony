/* DS-01 设计稿渲染库：严格只引用 DESIGN.md 第 3 节令牌，无自定义色值，无表情符号。 */
const TOKENS = {
  light: {
    bg_base:'#ffffff', bg_panel:'#fafafa', bg_raised:'#f5f5f5', border_subtle:'#e5e5e5', editor_surface:'#ffffff',
    sheet_surface:'#f5f5f5', sheet_group:'#ffffff', grouped_page:'#f5f5f5', translucent_fill:'rgba(120,120,128,0.16)',
    floating_card_border:'rgba(10,10,10,0.14)', card_pill_fill:'rgba(120,120,128,0.16)', input_border:'#737373',
    choice_border:'rgba(0,0,0,0.44)', choice_selected_fill:'rgba(20,118,56,0.06)', terminal_bg:'#1a1b26', start_window_bg:'#111111',
    text_primary:'#0a0a0a', text_secondary:'#696969', text_muted:'#696969', surface_bright:'#171717', accent_blue:'#225be3',
    on_accent:'#ffffff', create_action_fill:'#171717', on_create_action_fill:'#ffffff',
    status_green:'#147638', status_amber:'#ca8a04', status_red:'#e40014', on_status_red:'#ffffff',
    agent_question:'#ea580c', agent_question_text:'#c2410c', agent_question_tint:'rgba(234,88,12,0.12)',
    merge_green:'#16a34a', on_merge_green:'#ffffff', status_purple:'#9333ea',
    agent_working:'#eab308', agent_done:'#10b981', agent_failed:'#ef4444', agent_idle:'rgba(115,115,115,0.4)',
    composer_surface:'#ffffff', composer_border:'rgba(10,10,10,0.11)', composer_control:'#f5f5f5',
    skill_token:'#1d4ed8', skill_token_surface:'rgba(59,130,246,0.12)'
  },
  dark: {
    bg_base:'#0a0a0a', bg_panel:'#171717', bg_raised:'#262626', border_subtle:'rgba(255,255,255,0.07)', editor_surface:'#1e1e1e',
    sheet_surface:'#171717', sheet_group:'#262626', grouped_page:'#0a0a0a', translucent_fill:'rgba(120,120,128,0.36)',
    floating_card_border:'rgba(250,250,250,0.16)', card_pill_fill:'#262626', input_border:'#737373',
    choice_border:'rgba(255,255,255,0.34)', choice_selected_fill:'rgba(134,239,172,0.08)', terminal_bg:'#1a1b26', start_window_bg:'#111111',
    text_primary:'#fafafa', text_secondary:'#acacac', text_muted:'#898989', surface_bright:'#e5e5e5', accent_blue:'#3276f2',
    on_accent:'#ffffff', create_action_fill:'#3276f2', on_create_action_fill:'#ffffff',
    status_green:'#86efac', status_amber:'#eab308', status_red:'#ff6568', on_status_red:'#450a0a',
    agent_question:'#f97316', agent_question_text:'#fdba74', agent_question_tint:'rgba(249,115,22,0.12)',
    merge_green:'#16a34a', on_merge_green:'#ffffff', status_purple:'#d8b4fe',
    agent_working:'#eab308', agent_done:'#10b981', agent_failed:'#ef4444', agent_idle:'rgba(115,115,115,0.4)',
    composer_surface:'#1f1f1f', composer_border:'rgba(250,250,250,0.09)', composer_control:'#262626',
    skill_token:'#8ab4f8', skill_token_surface:'rgba(59,130,246,0.2)'
  }
};
const Q = new URLSearchParams(location.search);
const OPT = {
  id: Q.get('id') || '',
  state: Q.get('state') || 'normal',
  theme: Q.get('theme') || 'light',
  w: +(Q.get('w') || 360),
  h: +(Q.get('h') || 780),
  lang: Q.get('lang') || 'zh',
  mat: Q.get('mat') !== '0',
  spec: Q.get('spec') === '1'
};
const L = (zh, en) => (OPT.lang === 'en' && en !== undefined ? en : zh);

/* Android assets 相对路径（../../../../mobile/assets/） */
const ASSET_ICON = '../../../../../mobile/assets/icon.png';
const ASSET_SPLASH = '../../../../../mobile/assets/splash-icon.png';

/* HarmonyOS Symbol 风格线性图标（全部纯 ASCII SVG，禁止中文注释） */
const IC = {
  chevL:'<path d="M15 18l-6-6 6-6"/>',
  chevR:'<path d="M9 18l6-6-6-6"/>',
  chevD:'<path d="M6 9l6 6 6-6"/>',
  more:'<circle cx="5" cy="12" r="1.4" fill="currentColor"/><circle cx="12" cy="12" r="1.4" fill="currentColor"/><circle cx="19" cy="12" r="1.4" fill="currentColor"/>',
  gear:'<path d="M12.22 2h-.44a2 2 0 0 0-2 2v.18a2 2 0 0 1-1 1.73l-.43.25a2 2 0 0 1-2 0l-.15-.08a2 2 0 0 0-2.73.73l-.22.38a2 2 0 0 0 .73 2.73l.15.1a2 2 0 0 1 1 1.72v.51a2 2 0 0 1-1 1.74l-.15.09a2 2 0 0 0-.73 2.73l.22.38a2 2 0 0 0 2.73.73l.15-.08a2 2 0 0 1 2 0l.43.25a2 2 0 0 1 1 1.73V20a2 2 0 0 0 2 2h.44a2 2 0 0 0 2-2v-.18a2 2 0 0 1 1-1.73l.43-.25a2 2 0 0 1 2 0l.15.08a2 2 0 0 0 2.73-.73l.22-.39a2 2 0 0 0-.73-2.73l-.15-.08a2 2 0 0 1-1-1.74v-.5a2 2 0 0 1 1-1.74l.15-.09a2 2 0 0 0 .73-2.73l-.22-.38a2 2 0 0 0-2.73-.73l-.15.08a2 2 0 0 1-2 0l-.43-.25a2 2 0 0 1-1-1.73V4a2 2 0 0 0-2-2z"/><circle cx="12" cy="12" r="3"/>',
  laptop:'<path d="M20 16V7a2 2 0 0 0-2-2H6a2 2 0 0 0-2 2v9m16 0H4m16 0 1.28 2.55a1 1 0 0 1-.9 1.45H3.62a1 1 0 0 1-.9-1.45L4 16"/>',
  desktop:'<rect x="2" y="3" width="20" height="14" rx="2"/><path d="M8 21h8M12 17v4"/>',
  scan:'<path d="M3 7V5a2 2 0 0 1 2-2h2M17 3h2a2 2 0 0 1 2 2v2M21 17v2a2 2 0 0 1-2 2h-2M7 21H5a2 2 0 0 1-2-2v-2"/><rect x="7" y="7" width="3.5" height="3.5"/><rect x="13.5" y="7" width="3.5" height="3.5"/><rect x="7" y="13.5" width="3.5" height="3.5"/><path d="M14 14h3v3"/>',
  clip:'<rect x="8" y="2" width="8" height="4" rx="1"/><path d="M16 4h2a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2h2"/>',
  camoff:'<path d="M9 4h6l2 3h3a1 1 0 0 1 1 1v9M3 8a1 1 0 0 1 1-1h1M3 8v11a1 1 0 0 0 1 1h14"/><path d="M10 11a3 3 0 0 0 4 4"/><path d="M3 3l18 18"/>',
  alert:'<circle cx="12" cy="12" r="10"/><path d="M12 8v4M12 16h.01"/>',
  checkCircle:'<circle cx="12" cy="12" r="10"/><path d="m9 12 2 2 4-4"/>',
  xCircle:'<circle cx="12" cy="12" r="10"/><path d="m15 9-6 6M9 9l6 6"/>',
  check:'<path d="M20 6L9 17l-5-5"/>',
  plus:'<path d="M12 5v14M5 12h14"/>',
  search:'<circle cx="11" cy="11" r="7"/><path d="M21 21l-4.3-4.3"/>',
  sliders:'<path d="M4 6h8M16 6h4M4 12h2M10 12h10M4 18h10M18 18h2"/><circle cx="14" cy="6" r="2"/><circle cx="8" cy="12" r="2"/><circle cx="16" cy="18" r="2"/>',
  bell:'<path d="M6 8a6 6 0 0 1 12 0c0 7 3 9 3 9H3s3-2 3-9M10.3 21a1.94 1.94 0 0 0 3.4 0"/>',
  wrench:'<path d="M14.7 6.3a1 1 0 0 0 0 1.4l1.6 1.6a1 1 0 0 0 1.4 0l3.77-3.77a6 6 0 0 1-7.94 7.94l-6.91 6.91a2.12 2.12 0 0 1-3-3l6.91-6.91a6 6 0 0 1 7.94-7.94l-3.76 3.76z"/>',
  info:'<circle cx="12" cy="12" r="10"/><path d="M12 16v-4M12 8h.01"/>',
  shield:'<path d="M20 13c0 5-3.5 7.5-7.66 8.95a1 1 0 0 1-.67-.01C7.5 20.5 4 18 4 13V6a1 1 0 0 1 1-1c2 0 4.5-1.2 6.24-2.72a1.17 1.17 0 0 1 1.52 0C14.51 3.81 17 5 19 5a1 1 0 0 1 1 1z"/>',
  buoy:'<circle cx="12" cy="12" r="10"/><circle cx="12" cy="12" r="4"/><path d="M4.93 4.93l4.24 4.24M14.83 9.17l4.24-4.24M14.83 14.83l4.24 4.24M9.17 14.83l-4.24 4.24"/>',
  sunmoon:'<circle cx="12" cy="12" r="4"/><path d="M12 2v2M12 20v2M4.9 4.9l1.4 1.4M17.7 17.7l1.4 1.4M2 12h2M20 12h2M4.9 19.1l1.4-1.4M17.7 6.3l1.4-1.4"/>',
  terminal:'<path d="M4 17l6-6-6-6M12 19h8"/>',
  message:'<path d="M21 15a2 2 0 0 1-2 2H7l-4 4V5a2 2 0 0 1 2-2h14a2 2 0 0 1 2 2z"/>',
  globe:'<circle cx="12" cy="12" r="10"/><path d="M2 12h20M12 2a15.3 15.3 0 0 1 4 10 15.3 15.3 0 0 1-4 10 15.3 15.3 0 0 1-4-10 15.3 15.3 0 0 1 4-10z"/>',
  mic:'<path d="M12 2a3 3 0 0 0-3 3v7a3 3 0 0 0 6 0V5a3 3 0 0 0-3-3zM19 10v2a7 7 0 0 1-14 0v-2M12 19v3"/>',
  up:'<path d="M12 19V5M5 12l7-7 7 7"/>',
  clipattach:'<path d="M21.44 11.05l-9.19 9.19a6 6 0 0 1-8.49-8.49l8.57-8.57A4 4 0 1 1 18 8.84l-8.59 8.57a2 2 0 0 1-2.83-2.83l8.49-8.48"/>',
  x:'<path d="M18 6L6 18M6 6l12 12"/>',
  ext:'<path d="M15 3h6v6M10 14L21 3M18 13v6a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2h6"/>',
  pencil:'<path d="M12 20h9M16.5 3.5a2.1 2.1 0 0 1 3 3L7 19l-4 1 1-4z"/>',
  trash:'<path d="M3 6h18M19 6l-1 14H6L5 6M8 6V4h8v2"/>',
  refresh:'<path d="M3 12a9 9 0 0 1 15-6.7L21 8M21 3v5h-5M21 12a9 9 0 0 1-15 6.7L3 16M3 21v-5h5"/>',
  sortUD:'<path d="m21 16-4 4-4-4M17 20V4M3 8l4-4 4 4M7 4v16"/>',
  branch:'<path d="M6 3v12"/><circle cx="18" cy="6" r="3"/><circle cx="6" cy="18" r="3"/><path d="M18 9a9 9 0 0 1-9 9"/>',
  unplug:'<path d="M19 5l3-3M2 22l3-3M6.3 20.3a2.4 2.4 0 0 0 3.4 0L12 18l-6-6-2.3 2.3a2.4 2.4 0 0 0 0 3.4zM7.5 13.5L10 11M10.5 16.5L13 14M12 6l6 6 2.3-2.3a2.4 2.4 0 0 0 0-3.4l-2.6-2.6a2.4 2.4 0 0 0-3.4 0z"/>',
  wifi:'<path d="M5 12.5a10 10 0 0 1 14 0M8.5 16a5 5 0 0 1 7 0M2 9a14 14 0 0 1 20 0"/><circle cx="12" cy="19.5" r="1" fill="currentColor"/>',
  list:'<path d="M8 6h13M8 12h13M8 18h13M3 6h.01M3 12h.01M3 18h.01"/>',
  copy:'<rect x="9" y="9" width="13" height="13" rx="2"/><path d="M5 15H4a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2h9a2 2 0 0 1 2 2v1"/>',
  grip:'<path d="M9 5h.01M9 12h.01M9 19h.01M15 5h.01M15 12h.01M15 19h.01"/>',
  arrowL:'<path d="M19 12H5M12 19l-7-7 7-7"/>',
  arrowR:'<path d="M5 12h14M12 5l7 7-7 7"/>'
};
const ic = (n, s = 20, sw = 1.8, color) => `<svg width="${s}" height="${s}" viewBox="0 0 24 24" fill="none" stroke="${color || 'currentColor'}" stroke-width="${sw}" stroke-linecap="round" stroke-linejoin="round" style="flex:none">${IC[n]}</svg>`;

/* Tab 图标：Bot 脸沿用 home-tab-icons.tsx SVG；其余线性未选中 / 面性选中对偶样式 */
const TABICON = {
  feed:(a)=>a?`<svg width="24" height="24" viewBox="0 0 24 24"><path fill="currentColor" d="M5.625 3.75a2.625 2.625 0 1 0 0 5.25h12.75a2.625 2.625 0 0 0 0-5.25H5.625ZM3.75 11.25a.75.75 0 0 0 0 1.5h16.5a.75.75 0 0 0 0-1.5H3.75ZM3 15.75a.75.75 0 0 1 .75-.75h16.5a.75.75 0 0 1 0 1.5H3.75a.75.75 0 0 1-.75-.75ZM3.75 18.75a.75.75 0 0 0 0 1.5h16.5a.75.75 0 0 0 0-1.5H3.75Z"/></svg>`:`<svg width="24" height="24" viewBox="0 0 24 24"><path fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" d="M3.75 12h16.5m-16.5 3.75h16.5M3.75 19.5h16.5M5.625 4.5h12.75a1.875 1.875 0 0 1 0 3.75H5.625a1.875 1.875 0 0 1 0-3.75Z"/></svg>`,
  bots:(a)=>a?`<svg width="24" height="24" viewBox="0 0 256 256"><path fill="currentColor" fill-rule="evenodd" d="M40 128a88 88 0 1 0 176 0a88 88 0 1 0-176 0ZM83 122a11 15 0 1 0 22 0a11 15 0 1 0-22 0ZM151 122a11 15 0 1 0 22 0a11 15 0 1 0-22 0Z"/></svg>`:`<svg width="24" height="24" viewBox="0 0 256 256"><path d="M40 128a88 88 0 1 0 176 0a88 88 0 1 0-176 0Z" fill="none" stroke="currentColor" stroke-width="16"/><ellipse cx="94" cy="122" rx="11" ry="15" fill="currentColor"/><ellipse cx="162" cy="122" rx="11" ry="15" fill="currentColor"/></svg>`,
  agents:(a)=>a?`<svg width="24" height="24" viewBox="0 0 24 24"><path fill="currentColor" fill-rule="evenodd" clip-rule="evenodd" d="M2.25 6a3 3 0 0 1 3-3h13.5a3 3 0 0 1 3 3v12a3 3 0 0 1-3 3H5.25a3 3 0 0 1-3-3V6Zm3.97.97a.75.75 0 0 1 1.06 0l2.25 2.25a.75.75 0 0 1 0 1.06l-2.25 2.25a.75.75 0 0 1-1.06-1.06l1.72-1.72-1.72-1.72a.75.75 0 0 1 0-1.06Zm4.28 4.28a.75.75 0 0 0 0 1.5h3a.75.75 0 0 0 0-1.5h-3Z"/></svg>`:`<svg width="24" height="24" viewBox="0 0 24 24"><path fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" d="m6.75 7.5 3 2.25-3 2.25m4.5 0h3m-9 8.25h13.5A2.25 2.25 0 0 0 21 18V6a2.25 2.25 0 0 0-2.25-2.25H5.25A2.25 2.25 0 0 0 3 6v12a2.25 2.25 0 0 0 2.25 2.25Z"/></svg>`,
  usage:(a)=>`<svg width="24" height="24" viewBox="0 0 256 256"><path fill="currentColor" d="${a?'M240,152v24a16,16,0,0,1-16,16H115.93a4,4,0,0,1-3.24-6.35L174.27,101a8.21,8.21,0,0,0-1.37-11.3,8,8,0,0,0-11.37,1.61l-72,99.06A4,4,0,0,1,86.25,192H32a16,16,0,0,1-16-16V153.13c0-1.79,0-3.57.13-5.33a4,4,0,0,1,4-3.8H48a8,8,0,0,0,8-8.53A8.17,8.17,0,0,0,47.73,128H23.92a4,4,0,0,1-3.87-5c12-43.84,49.66-77.13,95.52-82.28a4,4,0,0,1,4.43,4V72a8,8,0,0,0,8.53,8A8.17,8.17,0,0,0,136,71.73V44.67a4,4,0,0,1,4.43-4A112.18,112.18,0,0,1,236.23,123a4,4,0,0,1-3.88,5H208.27a8.17,8.17,0,0,0-8.25,7.47,8,8,0,0,0,8,8.53h27.92a4,4,0,0,1,4,3.86C240,149.23,240,150.61,240,152Z':'M207.06,72.67A111.24,111.24,0,0,0,128,40h-.4C66.07,40.21,16,91,16,153.13V176a16,16,0,0,0,16,16H224a16,16,0,0,0,16-16V152A111.25,111.25,0,0,0,207.06,72.67ZM224,176H119.71l54.76-75.3a8,8,0,0,0-12.94-9.42L99.92,176H32V153.13c0-3.08.15-6.12.43-9.13H56a8,8,0,0,0,0-16H35.27c10.32-38.86,44-68.24,84.73-71.66V80a8,8,0,0,0,16,0V56.33A96.14,96.14,0,0,1,221,128H200a8,8,0,0,0,0,16h23.67c.21,2.65.33,5.31.33,8Z'}"/></svg>`,
  automations:(a)=>a?`<svg width="24" height="24" viewBox="0 0 24 24"><path fill="currentColor" fill-rule="evenodd" clip-rule="evenodd" d="M14.615 1.595a.75.75 0 0 1 .359.852L12.982 9.75h7.268a.75.75 0 0 1 .548 1.262l-10.5 11.25a.75.75 0 0 1-1.272-.71l1.992-7.302H3.75a.75.75 0 0 1-.548-1.262l10.5-11.25a.75.75 0 0 1 .913-.143Z"/></svg>`:`<svg width="24" height="24" viewBox="0 0 24 24"><path fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" d="m3.75 13.5 10.5-11.25L12 10.5h8.25L9.75 21.75 12 13.5H3.75Z"/></svg>`
};

/* Orca 官方矢量标志（精确取自 mobile/src/components/icons/OrcaLogo.tsx） */
const LOGO = (s, color) => `<svg width="${(s * 1.572).toFixed(1)}" height="${s}" viewBox="0 0 318.60232 202.66667" style="flex:none"><g transform="translate(-6.6666669,-70.666669)"><path fill="${color || 'currentColor'}" d="m 177.81311,248.33334 c 23.82304,-41.29793 40.54045,-66.84626 49.51207,-75.66667 6.81685,-6.70196 10.07373,-8.7374 20.07265,-12.54475 34.57822,-13.16655 61.04674,-26.78733 72.37222,-37.24295 9.62924,-8.88966 9.34286,-9.01142 -23.43671,-9.964 -35.71756,-1.03796 -43.72989,0.42119 -62.17546,11.323 -16.72118,9.88265 -34.20103,30.11225 -42.74704,49.47157 -2.57353,5.82985 -14.81294,44.3056 -27.96399,87.90747 -2.86036,9.48343 -3.02466,11.71633 -0.86213,11.71633 0.44382,0 7.29659,-11.25 15.22839,-25 z m -65.14644,-8.32267 C 120,239.3326 130.5,237.50979 136,235.95998 c 5.5,-1.5498 12.25,-3.13783 15,-3.52895 2.75,-0.39111 5,-0.95485 5,-1.25275 0,-0.29789 2.15135,-7.58487 4.78078,-16.19328 8.49209,-27.80201 12.21334,-40.41629 21.13747,-71.65166 4.81891,-16.86667 11.23502,-39.185 14.25802,-49.596301 5.12803,-17.66103 5.74763,-23.07037 2.64253,-23.07037 -1.84887,0 -4.07048,6.908293 -16.72243,52.000001 -21.78975,77.65896 -20.80806,74.74393 -26.84794,79.72251 -7.5925,6.25838 -25.03916,14.82524 -36.10856,17.73044 -17.0947,4.48656 -33.410599,3.86724 -53.116765,-2.01622 -18.569242,-5.54403 -23.142662,-5.80284 -33.639754,-1.9037 -5.875424,2.18242 -9.864152,5.04363 -16.716684,11.99127 -4.95,5.0187 -9.0000001,10.02884 -9.0000001,11.13364 0,1.75174 5.9276921,2.00299 46.3333351,1.96383 25.483334,-0.0247 52.333338,-0.59969 59.666668,-1.27777 z M 252.69513,104.63708 c 12.18267,-3.48651 15.77304,-7.895503 9.63821,-11.835773 -10.19296,-6.546726 -36.19849,-1.77301 -41.19436,7.561863 -1.2556,2.3461 -0.98698,3.2037 1.68353,5.375 2.69471,2.19098 4.59991,2.47691 12.53928,1.88189 5.14899,-0.3859 12.94899,-1.72824 17.33334,-2.98298 z"/></g></svg>`;

function css() {
  const tk = TOKENS[OPT.theme];
  const vars = Object.entries(tk).map(([k, v]) => `--${k}:${v}`).join(';');
  return `
:root{${vars};--scrim:color-mix(in srgb,var(--start_window_bg) 52%,transparent)}
*{box-sizing:border-box;margin:0;padding:0;-webkit-font-smoothing:antialiased}
html,body{width:${OPT.w}px;height:${OPT.h}px;overflow:hidden;background:var(--bg_base)}
body{font-family:"HarmonyOS Sans SC","HarmonyOS Sans","Microsoft YaHei UI","Segoe UI",system-ui,sans-serif;color:var(--text_primary);font-size:14px;line-height:1.4}
.screen{position:relative;width:${OPT.w}px;height:${OPT.h}px;overflow:hidden;background:var(--bg_base)}
.screen.grouped{background:var(--grouped_page)}
.abs{position:absolute}.row{display:flex;align-items:center}.col{display:flex;flex-direction:column}
.fill{flex:1;min-width:0}.ell{white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.mono{font-family:"Cascadia Mono","JetBrains Mono",Consolas,monospace}
.t-display{font-size:22px;font-weight:700}.t-title{font-size:18px;font-weight:600}.t-headline{font-size:16px;font-weight:600}
.t-bl{font-size:15px;font-weight:500}.t-body{font-size:14px}.t-bs{font-size:13px}.t-meta{font-size:12px;font-weight:500}.t-cap{font-size:11px;font-weight:600}
.sec{color:var(--text_secondary)}.mut{color:var(--text_muted)}
.sb{position:absolute;top:0;left:0;right:0;height:32px;display:flex;align-items:center;justify-content:space-between;padding:0 22px;font-size:13px;font-weight:600;z-index:60;pointer-events:none}
.sb .ico{display:flex;gap:6px;align-items:center}
.ind{position:absolute;bottom:8px;left:50%;margin-left:-56px;width:112px;height:4px;border-radius:999px;background:var(--text_primary);opacity:.9;z-index:70}
/* 沉浸光感（DESIGN.md 第 4 节） vs 不支持材质降级 */
.m-bar{background:color-mix(in srgb,var(--bg_base) 62%,transparent);backdrop-filter:blur(28px) saturate(1.7);-webkit-backdrop-filter:blur(28px) saturate(1.7);box-shadow:inset 0 -0.5px 0 var(--floating_card_border)}
.m-immersive{background:color-mix(in srgb,var(--bg_panel) 74%,transparent);backdrop-filter:blur(32px) saturate(1.65);-webkit-backdrop-filter:blur(32px) saturate(1.65);box-shadow:inset 0 -0.5px 0 var(--floating_card_border)}
.m-thin{background:color-mix(in srgb,var(--bg_base) 56%,transparent);backdrop-filter:blur(24px) saturate(1.6);-webkit-backdrop-filter:blur(24px) saturate(1.6)}
.m-float{background:color-mix(in srgb,var(--bg_panel) 58%,transparent);backdrop-filter:blur(30px) saturate(1.75);-webkit-backdrop-filter:blur(30px) saturate(1.75);box-shadow:inset 0 0 0 1px var(--floating_card_border)}
.m-thick{background:color-mix(in srgb,var(--sheet_surface) 78%,transparent);backdrop-filter:blur(44px) saturate(1.55);-webkit-backdrop-filter:blur(44px) saturate(1.55);box-shadow:inset 0 0 0 1px var(--floating_card_border)}
${OPT.mat ? '' : `
.m-bar{background:var(--bg_base);backdrop-filter:none;box-shadow:none}.m-bar.line{border-bottom:1px solid var(--border_subtle)}
.m-immersive{background:var(--bg_base);backdrop-filter:none;box-shadow:none}
.m-thin{background:var(--bg_base);backdrop-filter:none;border-top:1px solid var(--border_subtle)}
.m-float{background:var(--bg_base);backdrop-filter:none;border-top:1px solid var(--border_subtle);box-shadow:none}
.m-thick{background:var(--sheet_surface);backdrop-filter:none;box-shadow:none}
.m-composer{background:var(--composer_surface)!important;box-shadow:inset 0 0 0 1px var(--composer_border)!important}`}
.nav{position:absolute;top:0;left:0;right:0;height:88px;padding-top:32px;z-index:40}
.nav .in{height:56px;display:flex;align-items:center;padding:0 16px;gap:8px}
.nav .ttl{font-size:18px;font-weight:600}
.ib{width:40px;height:40px;border-radius:999px;display:flex;align-items:center;justify-content:center;flex:none;color:var(--text_primary)}
.ib.bg{background:var(--translucent_fill)}
.ib.act{background:var(--accent_blue);color:var(--on_accent)}
.ib44{width:44px;height:44px}
.tabs{position:absolute;left:12px;right:12px;bottom:20px;height:64px;border-radius:999px;display:flex;padding:4px;z-index:40}
.tab{flex:1;min-width:0;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:2px;border-radius:999px;color:var(--text_muted);font-size:10px;font-weight:500;position:relative;padding:0 2px}
.tab span:not(.bdg){max-width:100%;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.tab.on{color:var(--text_primary);background:var(--translucent_fill)}
.bdg{position:absolute;top:2px;left:50%;margin-left:6px;min-width:17px;height:17px;padding:0 4px;border-radius:999px;background:var(--status_amber);color:#0a0a0a;font-size:11px;font-weight:700;display:flex;align-items:center;justify-content:center;box-shadow:0 0 0 1.5px var(--bg_base)}
.tabs.nomat{border-top:1px solid var(--border_subtle)}
.fab{position:absolute;right:18px;bottom:96px;width:56px;height:56px;border-radius:999px;background:var(--create_action_fill);color:var(--on_create_action_fill);display:flex;align-items:center;justify-content:center;z-index:35;box-shadow:inset 0 0 0 1px var(--floating_card_border)}
.scroll{position:absolute;inset:0;overflow:hidden}
.pad{padding:0 16px}
.card{background:var(--bg_panel);border:1px solid var(--border_subtle);border-radius:16px;overflow:hidden}
.grp{background:var(--sheet_group);border-radius:16px;overflow:hidden}
.lrow{display:flex;align-items:center;gap:12px;min-height:48px;padding:12px 16px;position:relative}
.lrow+.lrow::before{content:"";position:absolute;top:0;left:16px;right:0;height:1px;background:var(--border_subtle)}
.lrow .ttl{font-size:15px;font-weight:500}
.lrow .sub{font-size:13px;color:var(--text_secondary)}
.cnt{min-width:20px;height:20px;padding:0 6px;background:var(--status_amber);color:#0a0a0a;font-size:11px;font-weight:700;border-radius:999px;display:inline-flex;align-items:center;justify-content:center}
.tag{height:20px;padding:0 8px;border-radius:999px;background:var(--agent_question_tint);color:var(--agent_question_text);font-size:11px;font-weight:600;display:inline-flex;align-items:center;flex:none}
.btn{display:flex;align-items:center;justify-content:center;gap:8px;border-radius:12px;font-size:15px;font-weight:600;width:100%}
.btn.p{height:48px;background:var(--surface_bright);color:var(--bg_base)}
.btn.s{height:44px;color:var(--text_secondary);font-weight:500}
.btn.sm{width:auto;height:36px;min-height:32px;padding:0 14px;font-size:13px;background:var(--bg_raised);border:1px solid var(--border_subtle);color:var(--text_primary)}
.btn.danger{background:var(--status_red);color:var(--on_status_red)}
.btn.dis{opacity:.4}
.sk{background:var(--bg_raised);border-radius:6px}
.banner{display:flex;align-items:flex-start;gap:10px;padding:10px 12px;border-radius:16px;font-size:13px;border:1px solid var(--border_subtle)}
.banner.amber{background:color-mix(in srgb,var(--status_amber) 14%,var(--bg_base))}
.banner.red{background:color-mix(in srgb,var(--status_red) 12%,var(--bg_base))}
.sw{width:44px;height:26px;border-radius:999px;background:var(--translucent_fill);position:relative;flex:none}
.sw::after{content:"";position:absolute;top:3px;left:3px;width:20px;height:20px;border-radius:999px;background:var(--bg_base)}
.sw.on{background:var(--accent_blue)}.sw.on::after{left:21px;background:var(--on_accent)}
.seg{display:flex;background:var(--translucent_fill);border-radius:12px;padding:2px;height:36px}
.seg>div{flex:1;min-width:0;display:flex;align-items:center;justify-content:center;font-size:13px;font-weight:500;border-radius:10px;color:var(--text_primary);padding:0 4px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.seg>div.on{background:var(--bg_base);font-weight:600}
.inp{height:48px;border-radius:16px;background:var(--sheet_group);display:flex;align-items:center;padding:0 16px;font-size:16px;gap:8px}
.inp.bd{border:1px solid var(--input_border)}
.scrim{position:absolute;inset:0;background:var(--scrim);z-index:50}
.sheet{position:absolute;left:0;right:0;bottom:0;border-radius:16px 16px 0 0;z-index:55;padding:0 12px 28px}
.sheet .grab{width:36px;height:5px;border-radius:999px;background:var(--text_muted);opacity:.5;margin:8px auto 4px}
.sheet .hd{height:52px;display:flex;align-items:center;justify-content:space-between;padding:0 4px}
.sheet .hd .tt{font-size:18px;font-weight:600}
.sheet .hd .tb{font-size:16px;color:var(--text_primary);min-width:64px}
.menu{position:absolute;z-index:56;border-radius:16px;padding:6px;min-width:208px}
.mi{height:44px;display:flex;align-items:center;gap:12px;padding:0 12px;font-size:15px;border-radius:12px}
.mi.dg{color:var(--status_red)}.mi.sel{background:var(--translucent_fill)}
.dlg{position:absolute;z-index:56;left:28px;right:28px;top:50%;transform:translateY(-50%);border-radius:24px;padding:20px}
.state{display:flex;flex-direction:column;align-items:center;justify-content:center;text-align:center;padding:24px;gap:6px}
.state .st{margin-top:4px;font-size:15px;font-weight:600}.state .sm_{font-size:13px;color:var(--text_secondary);max-width:280px;line-height:1.35}
.keycap{height:36px;min-width:44px;padding:0 12px;border-radius:12px;background:var(--bg_raised);display:flex;align-items:center;justify-content:center;font-size:13px;font-weight:500;flex:none}
.term{background:var(--terminal_bg);color:#fafafa;font-size:12px;line-height:1.5;padding:10px 12px;white-space:pre;overflow:hidden}
.comp{border-radius:24px;background:var(--composer_surface);box-shadow:inset 0 0 0 1px var(--composer_border);display:flex;align-items:center;gap:8px;padding:6px 6px 6px 14px;min-height:48px}
.cbtn{width:36px;height:36px;border-radius:999px;background:var(--composer_control);display:flex;align-items:center;justify-content:center;flex:none;color:var(--text_primary)}
.cbtn.send{background:var(--surface_bright);color:var(--bg_base)}
.dotg{width:10px;height:10px;display:inline-flex;align-items:center;justify-content:center;flex:none}
.dotg i{width:6px;height:6px;border-radius:999px;display:block}
.hostpill{height:32px;padding:0 12px;border-radius:999px;background:var(--bg_raised);display:flex;align-items:center;gap:6px;font-size:13px;font-weight:600}
`;
}

/* Agent 状态图形（严格按 DESIGN.md 第 6.1 节：尺寸 agent_dot_size 10 vp / 实心点 6 vp） */
function agentDot(state) {
  const box = (inner) => `<span class="dotg">${inner}</span>`;
  if (state === 'working') return `<svg width="12" height="12" viewBox="0 0 12 12" style="flex:none"><circle cx="6" cy="6" r="4.5" fill="none" stroke="var(--agent_working)" stroke-width="1.7" stroke-linecap="round" stroke-dasharray="22 6" transform="rotate(-60 6 6)"/></svg>`;
  if (state === 'question') return `<svg width="16" height="16" viewBox="0 0 24 24" style="flex:none" fill="none" stroke="var(--agent_question)" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M21 15a2 2 0 0 1-2 2H7l-4 4V5a2 2 0 0 1 2-2h14a2 2 0 0 1 2 2z"/><path d="M9.6 8.6a2.5 2.5 0 1 1 3.4 2.3c-.6.3-1 .7-1 1.4M12 14.8h.01"/></svg>`;
  if (state === 'unconfirmed') return `<svg width="12" height="12" viewBox="0 0 12 12" style="flex:none"><circle cx="6" cy="6" r="4.5" fill="none" stroke="var(--status_amber)" stroke-width="1.6" stroke-dasharray="2.6 2.2"/></svg>`;
  const c = { done:'--agent_done', failed:'--agent_failed', interrupted:'--text_muted', idle:'--agent_idle' }[state];
  return box(`<i style="background:var(${c})"></i>`);
}
const STATE_LABEL = () => ({ working:L('工作中','Working'), question:L('等待输入','Waiting for input'), done:L('已完成','Done'), failed:L('失败','Failed'), idle:L('空闲','Idle'), unconfirmed:L('无法确认','Couldn’t confirm'), interrupted:L('已中断','Interrupted') });

const statusbar = (color) => `<div class="sb" style="color:${color||'var(--text_primary)'}"><span>09:41</span><span class="ico">${ic('wifi',15,2)}<svg width="22" height="12" viewBox="0 0 22 12"><rect x=".5" y=".5" width="18" height="11" rx="3" fill="none" stroke="currentColor" opacity=".6"/><rect x="2" y="2" width="12" height="8" rx="1.5" fill="currentColor"/><rect x="19.5" y="4" width="2" height="4" rx="1" fill="currentColor" opacity=".6"/></svg></span></div>`;
const indicator = (color) => `<div class="ind" style="${color ? 'background:' + color : ''}"></div>`;
const iconBtn = (n, label, o = {}) => `<div class="ib ${o.bg ? 'bg' : ''} ${o.act ? 'act' : ''} ${o.big ? 'ib44' : ''}" aria-label="${label}">${ic(n, o.s || 20, 1.8)}</div>`;

function navPrimary(title, trail = '', o = {}) {
  return `<div class="nav m-bar ${o.line === false ? '' : 'line'}">${statusbar()}<div class="in"><div class="t-display fill ell">${title}</div>${trail}</div></div>`;
}
function navSecondary(title, trail = '', o = {}) {
  return `<div class="nav m-immersive">${statusbar(o.sbColor)}<div class="in">${iconBtn('chevL', L('返回', 'Back'), { bg: true })}<div class="ttl fill ell">${title}</div>${trail}</div></div>`;
}
function tabs(active = 'feed', badges = {}) {
  const defs = [['feed', L('动态', 'Feed')], ['bots', 'Bots'], ['agents', L('智能体', 'Agents')], ['usage', L('使用情况', 'Usage')], ['automations', L('自动化', 'Automations')]];
  return `<div class="tabs m-float ${OPT.mat ? '' : 'nomat'}" style="${OPT.mat ? '' : 'border-radius:0;left:0;right:0;bottom:0;height:84px;padding-bottom:20px;align-items:flex-start'}">${defs.map(([k, n]) => `<div class="tab ${k === active ? 'on' : ''}" ${OPT.mat ? '' : 'style="height:56px"'}>${TABICON[k](k === active)}<span>${n}</span>${badges[k] ? `<span class="bdg">${badges[k] > 99 ? '99+' : badges[k]}</span>` : ''}</div>`).join('')}</div>`;
}
const fab = () => `<div class="fab" aria-label="${L('新建工作区','New workspace')}">${ic('plus', 24, 2.2)}</div>`;

function sheet(title, body, o = {}) {
  const lead = o.lead === undefined ? '<span class="tb"></span>' : `<span class="tb">${o.lead}</span>`;
  const tr = o.trail === undefined ? '<span class="tb"></span>' : `<span class="tb" style="text-align:right;font-weight:600;${o.trailDim ? 'opacity:.4' : ''}">${o.trail}</span>`;
  return `${o.noscrim ? '' : '<div class="scrim"></div>'}<div class="sheet m-thick" style="${o.style || ''}"><div class="grab"></div><div class="hd">${lead}<span class="tt">${title}</span>${tr}</div>${body}</div>`;
}
function menu(items, style, header = '') {
  return `<div class="menu m-thick" style="${style}">${header}${items.map(i => `<div class="mi ${i.dg ? 'dg' : ''} ${i.sel ? 'sel' : ''}">${i.icon ? ic(i.icon, 20, 1.8) : ''}<span class="fill">${i.t}</span></div>`).join('')}</div>`;
}
function dialog(title, msg, buttons) {
  return `<div class="scrim"></div><div class="dlg m-thick"><div class="t-headline" style="text-align:center">${title}</div><div class="t-bs sec" style="text-align:center;margin-top:8px;line-height:1.45">${msg}</div><div class="col" style="gap:8px;margin-top:20px">${buttons}</div></div>`;
}
const btnP = (t, o = {}) => `<div class="btn p ${o.dis ? 'dis' : ''} ${o.cls || ''}">${o.busy ? spinner(20, 'var(--bg_base)') : (o.icon ? ic(o.icon, 17, 2.2) : '') + t}</div>`;
const btnS = (t, o = {}) => `<div class="btn s ${o.dis ? 'dis' : ''}">${o.icon ? ic(o.icon, 17, 2) : ''}${t}</div>`;
const btnSm = (t) => `<div class="btn sm">${t}</div>`;
const spinner = (s = 22, color) => `<svg width="${s}" height="${s}" viewBox="0 0 24 24" fill="none" stroke="${color || 'var(--text_secondary)'}" stroke-width="2.4" stroke-linecap="round" style="flex:none"><path d="M12 3a9 9 0 1 0 9 9" opacity=".95"/><path d="M12 3a9 9 0 0 1 9 9" opacity=".25"/></svg>`;
function stateView(icon, title, msg, actions = '', o = {}) {
  return `<div class="state" style="${o.style || 'position:absolute;inset:0'}">${icon === 'spinner' ? spinner(24) : `<span class="mut">${ic(icon, 24, 1.75)}</span>`}<div class="st">${title}</div>${msg ? `<div class="sm_">${msg}</div>` : ''}${o.details ? `<div class="t-meta mut" style="margin-top:6px">${L('详情', 'Details')}</div>` : ''}${actions ? `<div class="row" style="gap:8px;margin-top:12px">${actions}</div>` : ''}</div>`;
}
function lrow(o) {
  const lead = o.leadHtml || (o.icon ? `<span style="width:28px;height:28px;border-radius:10px;background:var(--bg_raised);display:flex;align-items:center;justify-content:center;color:${o.iconColor || 'var(--text_primary)'};flex:none">${ic(o.icon, 16, 1.9)}</span>` : '');
  const acc = o.sw !== undefined ? `<div class="sw ${o.sw ? 'on' : ''}"></div>` : (o.value ? `<span class="sec t-bs">${o.value}</span>` : '') + (o.ext ? `<span class="mut">${ic('ext', 16)}</span>` : o.nav ? `<span class="mut">${ic('chevR', 16)}</span>` : '') + (o.check ? `<span style="color:var(--accent_blue)">${ic('check', 18, 2.2)}</span>` : '');
  return `<div class="lrow" style="${o.dg ? 'color:var(--status_red)' : o.accent ? 'color:var(--accent_blue)' : ''}"><div class="row" style="gap:12px;flex:1;min-width:0">${lead}<div class="fill col"><span class="ttl">${o.t}</span>${o.sub ? `<span class="sub" style="margin-top:2px;${o.subColor ? 'color:' + o.subColor : ''}">${o.sub}</span>` : ''}</div></div>${acc}</div>`;
}
const grp = (rows, style = '') => `<div class="grp" style="${style}">${rows.join('')}</div>`;
const sectionNote = (t, color) => `<div class="t-bs sec" style="padding:8px 16px 0;line-height:1.4;${color ? 'color:' + color : ''}">${t}</div>`;
const sectionHead = (t) => `<div class="t-meta mut" style="padding:16px 16px 8px">${t}</div>`;
const sk = (w, h = 12, extra = '') => `<div class="sk" style="width:${w};height:${h}px;${extra}"></div>`;

function terminal(lines, style = '') {
  return `<div class="term mono" style="${style}">${lines.join('\n')}</div>`;
}
function wrap(inner, cls = '', indColor = '') {
  return `<div class="screen ${cls}">${inner}${indicator(indColor)}</div>`;
}

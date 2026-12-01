// DS-01 批量导出脚本：使用 Microsoft Edge Headless 渲染全部批次 1 PNG 设计稿（@2x 高清，严格命名规范）
const { execFile } = require('child_process');
const fs = require('fs');
const path = require('path');

const EDGE = 'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe';
const SRC = __dirname;
const OUT = path.resolve(SRC, '..');
const base = 'file:///' + SRC.replace(/\\/g, '/') + '/render.html';
const only = (process.argv.find(a => a.startsWith('only=')) || '').slice(5);

function shot(query, file, w, h, scale = 2) {
  return new Promise((res, rej) => {
    const args = [
      '--headless=new',
      '--disable-gpu',
      '--hide-scrollbars',
      `--force-device-scale-factor=${scale}`,
      `--window-size=${w},${h}`,
      '--virtual-time-budget=1500',
      `--screenshot=${file}`,
      `${base}?${query}`
    ];
    execFile(EDGE, args, { timeout: 60000 }, (e) => (fs.existsSync(file) ? res() : rej(e || new Error('no file ' + file))));
  });
}

function manifest() {
  return new Promise((res, rej) =>
    execFile(EDGE, ['--headless=new', '--disable-gpu', '--dump-dom', `${base}?manifest=1`], { maxBuffer: 1 << 26 }, (e, out) => {
      const m = /<pre id="m">([\s\S]*?)<\/pre>/.exec(out || '');
      if (!m) return rej(e || new Error('no manifest'));
      res(JSON.parse(m[1].replace(/&quot;/g, '"').replace(/&amp;/g, '&').replace(/&lt;/g, '<').replace(/&gt;/g, '>')));
    })
  );
}

async function pool(jobs, concurrency) {
  let i = 0;
  let done = 0;
  const errs = [];
  await Promise.all(
    Array.from({ length: concurrency }, async () => {
      while (i < jobs.length) {
        const idx = i++;
        try {
          await jobs[idx]();
          done++;
          if (done % 25 === 0 || done === jobs.length) {
            console.log(`progress ${done}/${jobs.length}`);
          }
        } catch (e) {
          errs.push(String(e));
        }
      }
    })
  );
  return errs;
}

(async () => {
  if (!only) {
    // 清理旧的无主题后缀 spec 图（如 B1-06-home-frame-spec.png）
    for (const f of fs.readdirSync(OUT)) {
      if (/^B1-\d{2}-.*(?<!light|dark)-spec\.png$/.test(f)) {
        fs.unlinkSync(path.join(OUT, f));
      }
    }
  }
  const allPages = await manifest();
  fs.writeFileSync(path.join(SRC, 'manifest.json'), JSON.stringify(allPages, null, 2), 'utf8');
  const pages = allPages.filter(p => !only || p.n === only);
  const jobs = [];

  for (const p of pages) {
    for (const theme of ['light', 'dark']) {
      for (const st of p.states) {
        const f = `B1-${p.n}-${p.short}-${theme}${st === 'normal' ? '' : '-' + st}.png`;
        jobs.push(() => shot(`id=${p.n}&state=${st}&theme=${theme}`, path.join(OUT, f), 360, 780));
      }
      // 每页浅/深色规格标注卡：B1-<NN>-<short>-<light|dark>-spec.png
      jobs.push(() => shot(`id=${p.n}&state=normal&theme=${theme}&spec=1&w=820&sw=360`, path.join(OUT, `B1-${p.n}-${p.short}-${theme}-spec.png`), 820, 780));
    }
  }

  // 2 个信息最密页面 320 vp 窄屏版检查溢出：10 主机工作区页、11 会话页
  for (const id of ['10', '11']) {
    const p = pages.find(x => x.n === id);
    if (!p) continue;
    for (const theme of ['light', 'dark']) {
      jobs.push(() => shot(`id=${id}&state=normal&theme=${theme}&w=320`, path.join(OUT, `B1-${id}-${p.short}-${theme}-w320.png`), 320, 780));
    }
  }

  // 3 个页面英文版检查文案长度：02 首次引导、07 首页动态（含 5 Tab 英文标签）、15 设置首页
  for (const id of ['02', '07', '15']) {
    const p = pages.find(x => x.n === id);
    if (!p) continue;
    for (const theme of ['light', 'dark']) {
      jobs.push(() => shot(`id=${id}&state=normal&theme=${theme}&lang=en`, path.join(OUT, `B1-${id}-${p.short}-${theme}-en.png`), 360, 780));
    }
  }

  // 不支持材质降级版：首页框架（06）一张 + 任一底部弹层（03 粘贴配对码）一张（各含浅/深色）
  for (const [id, st] of [['06', 'normal'], ['03', 'normal']]) {
    const p = pages.find(x => x.n === id);
    if (!p) continue;
    for (const theme of ['light', 'dark']) {
      jobs.push(() => shot(`id=${id}&state=${st}&theme=${theme}&mat=0`, path.join(OUT, `B1-${id}-${p.short}-${theme}-nomaterial.png`), 360, 780));
    }
  }

  console.log('total jobs:', jobs.length);
  const errs = await pool(jobs, 6);
  console.log('completed; errors:', errs.length);
  errs.slice(0, 5).forEach(e => console.error(e));
  if (errs.length > 0) process.exit(1);
})();

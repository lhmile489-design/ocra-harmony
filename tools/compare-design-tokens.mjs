#!/usr/bin/env node
// DESIGN.md 第 3 节令牌与鸿蒙资源文件的逐项比对。
// 用法：node tools/compare-design-tokens.mjs [项目根目录]
// 退出码：0 = 完全一致；1 = 有脱节（缺令牌 / 多令牌 / 值不同 / 解析失败）。
//
// 命名规则（M0-03 提出，待用户确认）：
// - 颜色：令牌名原样写入 resources/base|dark/element/color.json；DESIGN 的 rgba(r,g,b,a)
//   换算为 #AARRGGBB（alpha 四舍五入到两位十六进制）。
// - 长度（第 3.6/3.7/3.9 节的 vp 值）：令牌名原样写入 float.json，值带 vp。
// - 字号（第 3.8 节，复合“字号 / 字重”）：拆为 <token>_size（fp）与 <token>_weight（无单位数值）。
// - 非长度类（opacity、ease、duration，及含 ms 的值）不落资源，本脚本跳过并计数。
import { readFileSync, existsSync } from 'node:fs';
import { resolve, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const projectRoot = process.argv[2]
  ? resolve(process.argv[2])
  : resolve(dirname(fileURLToPath(import.meta.url)), '..');

const DESIGN = resolve(projectRoot, 'DESIGN.md');
const COLOR_BASE = resolve(projectRoot, 'entry/src/main/resources/base/element/color.json');
const COLOR_DARK = resolve(projectRoot, 'entry/src/main/resources/dark/element/color.json');
const FLOAT_BASE = resolve(projectRoot, 'entry/src/main/resources/base/element/float.json');

const problems = [];
const skipped = [];

function fail(msg) {
  problems.push(msg);
}

function readJson(path) {
  if (!existsSync(path)) {
    fail(`缺少资源文件：${path}`);
    return null;
  }
  try {
    return JSON.parse(readFileSync(path, 'utf8'));
  } catch (e) {
    fail(`资源文件不是合法 JSON：${path}（${e.message}）`);
    return null;
  }
}

function parseTables(text) {
  const lines = text.split(/\r?\n/);
  const rows = [];
  let section = '';
  for (const line of lines) {
    if (/^#{2,4}\s/.test(line)) {
      const heading = line.match(/^#{2,4}\s+(3\.\d+)/);
      section = heading ? heading[1] : '';
      continue;
    }
    if (!line.startsWith('|') || /^\|\s*-+/.test(line) || !section) {
      continue;
    }
    const cells = line
      .split('|')
      .slice(1, -1)
      .map((c) => c.trim());
    if (!cells.length) {
      continue;
    }
    rows.push({ section, cells });
  }
  return rows;
}

function tickNames(cell) {
  return [...cell.matchAll(/`([a-z0-9_]+)`/g)].map((m) => m[1]);
}

function isHeader(cells) {
  return cells[0] === '令牌' || cells[0] === '门禁标识';
}

// DESIGN 颜色值 → #AARRGGBB（小写）
function canonicalColor(value) {
  const v = value.trim();
  const rgba = v.match(/^rgba?\(\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)\s*(?:,\s*([\d.]+)\s*)?\)$/);
  if (rgba) {
    const r = Number(rgba[1]).toString(16).padStart(2, '0');
    const g = Number(rgba[2]).toString(16).padStart(2, '0');
    const b = Number(rgba[3]).toString(16).padStart(2, '0');
    const a = rgba[4] === undefined ? 255 : Math.round(Number(rgba[4]) * 255);
    return `#${a.toString(16).padStart(2, '0')}${r}${g}${b}`;
  }
  const hex = v.match(/^#([0-9a-fA-F]{3}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$/);
  if (hex) {
    let h = hex[1].toLowerCase();
    if (h.length === 3) {
      h = h
        .split('')
        .map((c) => c + c)
        .join('');
    }
    return h.length === 6 ? `#ff${h}` : `#${h}`;
  }
  return null;
}

const designText = readFileSync(DESIGN, 'utf8');
const rows = parseTables(designText);

const expectedColors = new Map(); // name -> { light, dark }
const expectedFloats = new Map(); // name -> value string

for (const { section, cells } of rows) {
  if (isHeader(cells)) {
    continue;
  }
  const names = tickNames(cells[0]);
  // DESIGN 用反引号包裹值（如 `#ffffff`），解析前去掉反引号。
  const cleanCells = cells.map((c) => c.replace(/`/g, '').trim());

  if (section === '3.2' || section === '3.3' || section === '3.4' || section === '3.5') {
    if (names.length === 0) {
      continue;
    }
    const valueCells = cleanCells.slice(1).filter((c) => c.length > 0);
    const lightRaw = valueCells[valueCells.length - 2];
    const darkRaw = valueCells[valueCells.length - 1];
    if (!lightRaw || !darkRaw) {
      fail(`颜色行缺少浅/深值：${cells[0]}`);
      continue;
    }
    const lightParts = lightRaw.split('/').map((s) => s.trim());
    const darkParts = darkRaw.split('/').map((s) => s.trim());
    if (lightParts.length !== names.length || darkParts.length !== names.length) {
      fail(`颜色行令牌数与值数不一致：${cells[0]} / ${lightRaw} / ${darkRaw}`);
      continue;
    }
    names.forEach((name, i) => {
      const light = canonicalColor(lightParts[i]);
      const dark = canonicalColor(darkParts[i]);
      if (!light || !dark) {
        fail(`无法解析颜色值：${name} -> ${lightParts[i]} / ${darkParts[i]}`);
        return;
      }
      if (expectedColors.has(name)) {
        fail(`颜色令牌重复定义：${name}`);
      }
      expectedColors.set(name, { light, dark });
    });
    continue;
  }

  if (section === '3.6' || section === '3.7') {
    const raw = cleanCells[1];
    const num = raw.match(/^(\d+(?:\.\d+)?)$/);
    if (names.length !== 1 || !num) {
      fail(`无法解析间距/圆角行：${cells.join(' | ')}`);
      continue;
    }
    expectedFloats.set(names[0], `${num[1]}vp`);
    continue;
  }

  if (section === '3.8') {
    const raw = cleanCells[1];
    const pair = raw.match(/^(\d+(?:\.\d+)?)\s*\/\s*(\d+)$/);
    if (names.length !== 1 || !pair) {
      fail(`无法解析字号/字重行：${cells.join(' | ')}`);
      continue;
    }
    expectedFloats.set(`${names[0]}_size`, `${pair[1]}fp`);
    expectedFloats.set(`${names[0]}_weight`, pair[2]);
    continue;
  }

  if (section === '3.9') {
    const raw = cleanCells[1];
    const vp = raw.match(/^([\d\s./]+)\s*vp$/);
    if (!vp) {
      skipped.push(`3.9 ${names.join('/')}: ${raw}（非 vp 长度，不落资源）`);
      continue;
    }
    const nums = vp[1]
      .split('/')
      .map((s) => s.trim())
      .filter((s) => s.length > 0);
    if (nums.length !== names.length) {
      fail(`3.9 令牌数与数值数不一致：${cells[0]} / ${raw}`);
      continue;
    }
    names.forEach((name, i) => expectedFloats.set(name, `${nums[i]}vp`));
  }
}

// 颜色：base / dark 两份都必须与期望集合完全一致
function compareColors(path, field) {
  const json = readJson(path);
  if (!json || !Array.isArray(json.color)) {
    return;
  }
  const actual = new Map(json.color.map((c) => [c.name, String(c.value).toLowerCase()]));
  for (const [name, exp] of expectedColors) {
    const want = exp[field];
    if (!actual.has(name)) {
      fail(`${path}: 缺少颜色令牌 ${name}（期望 ${want}）`);
    } else if (canonicalColor(actual.get(name)) !== want) {
      fail(`${path}: 颜色值不符 ${name}：期望 ${want}，实际 ${actual.get(name)}`);
    }
  }
  for (const name of actual.keys()) {
    if (!expectedColors.has(name)) {
      fail(`${path}: 存在 DESIGN.md 未定义的令牌 ${name}`);
    }
  }
}

function compareFloats() {
  const json = readJson(FLOAT_BASE);
  if (!json || !Array.isArray(json.float)) {
    return;
  }
  const actual = new Map(json.float.map((f) => [f.name, String(f.value).trim()]));
  for (const [name, want] of expectedFloats) {
    if (!actual.has(name)) {
      fail(`${FLOAT_BASE}: 缺少尺寸令牌 ${name}（期望 ${want}）`);
    } else if (actual.get(name) !== want) {
      fail(`${FLOAT_BASE}: 尺寸值不符 ${name}：期望 ${want}，实际 ${actual.get(name)}`);
    }
  }
  for (const name of actual.keys()) {
    if (!expectedFloats.has(name)) {
      fail(`${FLOAT_BASE}: 存在 DESIGN.md 未定义的令牌 ${name}`);
    }
  }
}

compareColors(COLOR_BASE, 'light');
compareColors(COLOR_DARK, 'dark');
compareFloats();

const summary = `DESIGN 颜色 ${expectedColors.size} 个 ×2 主题，尺寸 ${expectedFloats.size} 个`;
if (problems.length > 0) {
  console.error(`✗ 令牌比对失败（${summary}）：`);
  for (const p of problems) {
    console.error('  - ' + p);
  }
  process.exit(1);
}
if (skipped.length > 0) {
  console.log(`跳过（非资源类令牌 ${skipped.length} 条）：`);
  for (const s of skipped) {
    console.log('  - ' + s);
  }
}
console.log(`✓ 令牌一致：${summary}`);

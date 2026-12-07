#!/usr/bin/env node
// CI 基础卫生检查（不依赖华为 SDK，可在 Linux/Windows 云端或本地执行）：
// 1. 多语言字符串资源 base 与 en_US 键集合完全一致、无重复键、合法 JSON；
// 2. 源码/文档/配置为 UTF-8 无 BOM、无替换字符（U+FFFD），SVG 仅含 ASCII；
// 3. Git 索引中未误跟踪签名证书、密钥或 local.properties。
// 用法：node tools/check-ci-hygiene.mjs [项目根目录]
import { readFileSync, readdirSync, existsSync } from 'node:fs';
import { execFileSync } from 'node:child_process';
import { resolve, dirname, extname, relative } from 'node:path';
import { fileURLToPath } from 'node:url';

const projectRoot = process.argv[2]
  ? resolve(process.argv[2])
  : resolve(dirname(fileURLToPath(import.meta.url)), '..');

const errors = [];

function fail(msg) {
  errors.push(msg);
}

// 1. i18n string.json 键一致性校验
function checkI18nStrings() {
  const basePath = resolve(projectRoot, 'entry/src/main/resources/base/element/string.json');
  const enPath = resolve(projectRoot, 'entry/src/main/resources/en_US/element/string.json');
  const readKeys = (filePath, label) => {
    if (!existsSync(filePath)) {
      fail(`缺少字符串资源文件：${label}`);
      return null;
    }
    let parsed;
    try {
      parsed = JSON.parse(readFileSync(filePath, 'utf8'));
    } catch (e) {
      fail(`字符串资源 JSON 解析失败（${label}）：${e.message}`);
      return null;
    }
    if (!Array.isArray(parsed.string)) {
      fail(`字符串资源缺少 string 数组：${label}`);
      return null;
    }
    const keys = new Set();
    for (const item of parsed.string) {
      if (!item || typeof item.name !== 'string' || item.name.length === 0) {
        fail(`字符串资源存在非法键名：${label}`);
        continue;
      }
      if (typeof item.value !== 'string') {
        fail(`字符串资源值非字符串（${label}）：${item.name}`);
      }
      if (keys.has(item.name)) {
        fail(`字符串资源存在重复键（${label}）：${item.name}`);
      }
      keys.add(item.name);
    }
    return keys;
  };

  const baseKeys = readKeys(basePath, 'base/element/string.json');
  const enKeys = readKeys(enPath, 'en_US/element/string.json');
  if (!baseKeys || !enKeys) {
    return 0;
  }
  for (const key of baseKeys) {
    if (!enKeys.has(key)) {
      fail(`en_US 缺失多语言键：${key}`);
    }
  }
  for (const key of enKeys) {
    if (!baseKeys.has(key)) {
      fail(`en_US 存在 base 未定义的键：${key}`);
    }
  }
  return baseKeys.size;
}

// 2. UTF-8 无 BOM 与 SVG 纯 ASCII 校验
function checkEncodingAndSvg() {
  const ignoreDirs = new Set([
    '.git',
    'node_modules',
    'oh_modules',
    'build',
    '.hvigor',
    '.test',
    '.idea',
    'rawfile',
    '_src',
    'evidence'
  ]);
  const textExts = new Set(['.ets', '.ts', '.mjs', '.json', '.json5', '.md', '.yml', '.yaml']);
  let scannedText = 0;
  let scannedSvg = 0;

  const walk = (dir) => {
    for (const ent of readdirSync(dir, { withFileTypes: true })) {
      if (ignoreDirs.has(ent.name)) {
        continue;
      }
      const full = resolve(dir, ent.name);
      if (ent.isDirectory()) {
        walk(full);
        continue;
      }
      const rel = relative(projectRoot, full).replace(/\\/g, '/');
      const ext = extname(ent.name).toLowerCase();
      if (ext === '.svg') {
        scannedSvg += 1;
        const content = readFileSync(full, 'utf8');
        if (/[^\x00-\x7F]/.test(content)) {
          fail(`SVG 包含非 ASCII 字符（可能导致图标渲染异常）：${rel}`);
        }
        continue;
      }
      if (!textExts.has(ext)) {
        continue;
      }
      scannedText += 1;
      const buf = readFileSync(full);
      if (buf.length >= 3 && buf[0] === 0xef && buf[1] === 0xbb && buf[2] === 0xbf) {
        fail(`文件包含 UTF-8 BOM：${rel}`);
      } else if (
        buf.length >= 2 &&
        ((buf[0] === 0xff && buf[1] === 0xfe) || (buf[0] === 0xfe && buf[1] === 0xff))
      ) {
        fail(`文件为 UTF-16 编码：${rel}`);
      } else if (buf.toString('utf8').includes('\uFFFD')) {
        fail(`文件包含非法替换字符 U+FFFD：${rel}`);
      }
    }
  };

  walk(projectRoot);
  return { scannedText, scannedSvg };
}

// 3. 禁止跟踪的敏感/本地文件检查
function checkTrackedSensitiveFiles() {
  if (!existsSync(resolve(projectRoot, '.git'))) {
    return;
  }
  let output = '';
  try {
    output = execFileSync('git', ['ls-files'], { cwd: projectRoot, encoding: 'utf8' });
  } catch {
    return;
  }
  const forbidden = /(^|\/)(local\.properties|docs\/keys?\/.*|.*\.(p12|p7b|cer|csr|jks|keystore))$/i;
  for (const line of output.split(/\r?\n/)) {
    const file = line.trim();
    if (file && forbidden.test(file)) {
      fail(`Git 跟踪了禁止提交的本地或签名文件：${file}`);
    }
  }
}

const i18nCount = checkI18nStrings();
const { scannedText, scannedSvg } = checkEncodingAndSvg();
checkTrackedSensitiveFiles();

if (errors.length > 0) {
  console.error(`CI 卫生检查失败（${errors.length} 项）：`);
  for (const err of errors) {
    console.error('  - ' + err);
  }
  process.exit(1);
}

console.log(
  `CI 卫生检查通过：多语言键 ${i18nCount} 条（base/en_US 一致），扫描文本 ${scannedText} 个、SVG ${scannedSvg} 个，无敏感文件入库`
);

/**
 * M2-02：将 Android 版 xterm 终端文档打包为鸿蒙 rawfile。
 * 来源只读：../../mobile/src/terminal/document/native-terminal-html.ts。
 * 运行：在 mobile 目录执行 `npx tsx <本文件绝对路径>`（复用 mobile 的 xterm 依赖）。
 */
import { writeFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { xtermWebViewSource } from '../../../mobile/src/terminal/document/native-terminal-html';

const scriptDir = dirname(fileURLToPath(import.meta.url));
const target = resolve(scriptDir, '../entry/src/main/resources/rawfile/terminal/index.html');

const source = xtermWebViewSource({
  textScale: 1,
  fontStyle: { font: 'system', lineHeight: 1, weight: 300 },
  shown: true
});

// Android 文档通过 ReactNativeWebView.postMessage 发事件；ArkWeb 用注入的 orcaTerminal.post 接收。
const bridgeShim =
  '<script>window.ReactNativeWebView={postMessage:function(message){' +
  'if(window.orcaTerminal&&window.orcaTerminal.post){window.orcaTerminal.post(String(message));}}};</script>';

const html = source.html.replace('<head>', `<head>${bridgeShim}`);
writeFileSync(target, html, { encoding: 'utf8' });
console.log(`wrote ${target} (${html.length} chars)`);

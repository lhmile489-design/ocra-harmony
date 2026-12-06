#!/usr/bin/env node
// 解析 hypium 测试结果摘要，断言失败/错误数为 0。
// 背景（M0-03 实测）：hvigorw test 在断言失败时仍返回退出码 0，必须解析结果文件，
// 否则 G-TEST 会静默放行失败用例。
// 用法：
//   node tools/assert-test-result.mjs <test_result.txt>
//   默认路径：entry/.test/default/intermediates/test/coverage_data/test_result.txt
// 退出码：0 = 通过；1 = 有失败/错误、无结果或解析失败。
import { readFileSync } from 'node:fs';
import { resolve, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const defaultPath = 'entry/.test/default/intermediates/test/coverage_data/test_result.txt';
const resultPath = process.argv[2]
  ? resolve(process.argv[2])
  : resolve(dirname(fileURLToPath(import.meta.url)), '..', defaultPath);

let text;
try {
  text = readFileSync(resultPath, 'utf8');
} catch (e) {
  console.error(`✗ 找不到测试结果文件：${resultPath}（先运行 hvigorw test）`);
  process.exit(1);
}

const summaryLines = text
  .split(/\r?\n/)
  .map((l) => l.trim())
  .filter((l) => /^Tests run:/.test(l));
const summary = summaryLines[summaryLines.length - 1];
if (!summary) {
  console.error(`✗ 结果文件中没有 "Tests run:" 摘要：${resultPath}`);
  process.exit(1);
}

const m = summary.match(
  /^Tests run:\s*(\d+),\s*Failure:\s*(\d+),\s*Error:\s*(\d+),\s*Pass:\s*(\d+),\s*Ignore:\s*(\d+)$/
);
if (!m) {
  console.error(`✗ 无法解析摘要：${summary}`);
  process.exit(1);
}
const [, run, failure, error, pass] = m.map(Number);

if (run <= 0) {
  console.error('✗ 没有执行任何测试用例（Tests run: 0）');
  process.exit(1);
}
if (failure > 0 || error > 0) {
  const failed = text
    .split(/\r?\n/)
    .filter((l) => /^(Error|Failure) in /.test(l.trim()));
  console.error(`✗ 测试未通过：${summary}`);
  for (const l of failed.slice(0, 20)) {
    console.error('  - ' + l.trim());
  }
  process.exit(1);
}
console.log(`✓ 测试通过：${summary}（Pass=${pass}）`);

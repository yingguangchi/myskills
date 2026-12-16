#!/usr/bin/env node
// memory-bank 归档：把「已经成为历史」的部分原样搬进 memory-bank/archive/，让在用的文件保持小而新。
// 只搬不改：被搬走的节逐字节不变；写之前确认原文件这期间没人动过，写之后把两边读回来核对长度和结尾。
//
// 用法（都先加 --dry-run 看一眼再真跑）：
//   node tools/memory-bank/archive.mjs progress [--keep-days 7] [--dry-run]
//       progress.md 里早于「最新一节日期 − keep-days」的节，按月份搬到 archive/progress-YYYY-MM.md。
//   node tools/memory-bank/archive.mjs plan --move 7-16,S系列 [--dry-run]
//       implementation-plan.md 里已经做完的线，按顶层小节搬进 archive/implementation-plan-done.md。
//       选择器：节号区间（标题形如「7 · …」）或标题开头的文字。没做完的小节别搬——未结事项要留在在用的文件里。
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { basename, dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const MB = join(dirname(fileURLToPath(import.meta.url)), '..', '..', 'memory-bank');
const ARCHIVE = join(MB, 'archive');
const args = process.argv.slice(2);
const cmd = args[0];
const DRY = args.includes('--dry-run');
const kb = (s) => `${(Buffer.byteLength(s) / 1024).toFixed(1)}KB`;

if (cmd !== 'progress' && cmd !== 'plan') {
  console.error('用法：node tools/memory-bank/archive.mjs <progress|plan> […] [--dry-run]（说明见文件头注释）');
  process.exit(2);
}

/** 收尾：remaining 是原文件留下的新内容；groups 是搬走的内容按归档文件分的组（text 为原样切片，按原顺序）。 */
function commit(file, original, remaining, groups) {
  const movedText = groups.map((g) => g.text).join('');
  if (remaining.length + movedText.length !== original.length) {
    console.error('长度对不上（留下的 + 搬走的 ≠ 原文件），不写');
    process.exit(1);
  }
  console.log(`${basename(file)}：${kb(original)} → 留下 ${kb(remaining)}` + `；搬走 ${groups.reduce((n, g) => n + g.count, 0)} 节 ${kb(movedText)}`);
  if (DRY) {
    console.log('（--dry-run：没有写任何文件）');
    return;
  }
  if (readFileSync(file, 'utf8') !== original) {
    console.error(`${basename(file)} 在脚本运行期间被别人改过，这次不写；重新跑一遍即可`);
    process.exit(1);
  }
  mkdirSync(ARCHIVE, { recursive: true });
  for (const g of groups) {
    let old = existsSync(g.file) ? readFileSync(g.file, 'utf8') : '';
    if (!old) old = g.header;
    else if (!old.endsWith('\n')) old += '\n'; // 上一批的最后一节没有结尾换行时补一个，免得和这一批粘在一起
    writeFileSync(g.file, old + g.text);
    console.log(`   → ${basename(g.file)}：${g.count} 节 ${kb(g.text)}`);
  }
  writeFileSync(file, remaining);
  const ok =
    readFileSync(file, 'utf8') === remaining &&
    groups.every((g) => readFileSync(g.file, 'utf8').endsWith(g.text));
  if (!ok) {
    console.error('核对失败：写回后读出来的内容与预期不一致，请用 git 恢复这两个文件后重试');
    process.exit(1);
  }
  console.log('核对通过：留下的原样在新文件里，搬走的原样在归档文件末尾，两边长度之和等于原文件');
}

if (cmd === 'progress') {
  const KEEP_DAYS = args.includes('--keep-days') ? Number(args[args.indexOf('--keep-days') + 1]) : 7;
  if (!(KEEP_DAYS >= 0)) {
    console.error('--keep-days 要是非负数');
    process.exit(2);
  }
  const file = join(MB, 'progress.md');
  const original = readFileSync(file, 'utf8');
  const chunks = original.split(/^## /m);
  const header = chunks[0];
  const secs = chunks.slice(1).map((s) => `## ${s}`);
  // 标题多数以日期开头，也有写成「## 某条线（2026-12-16）」的：取标题行里第一个日期；没有日期的节不动
  const dateOf = (s) => /^## [^\n]*?(\d{4}-\d{2}-\d{2})/.exec(s)?.[1] ?? null;
  const latest = dateOf(secs[secs.length - 1]);
  if (!latest) {
    console.error('progress.md 最后一节的标题不是以日期开头的，没法判断保留范围');
    process.exit(1);
  }
  const cutoff = new Date(Date.parse(`${latest}T00:00:00Z`) - KEEP_DAYS * 86_400_000).toISOString().slice(0, 10);
  const kept = secs.filter((s) => !dateOf(s) || dateOf(s) >= cutoff); // 认不出日期的节不动
  const moved = secs.filter((s) => dateOf(s) && dateOf(s) < cutoff);
  console.log(`最新一节 ${latest}；保留 ${cutoff} 及以后的节（最近 ${KEEP_DAYS} 天）`);
  if (!moved.length) {
    console.log('没有要搬的节');
    process.exit(0);
  }
  const byMonth = new Map();
  for (const s of moved) byMonth.set(dateOf(s).slice(0, 7), (byMonth.get(dateOf(s).slice(0, 7)) ?? []).concat(s));
  commit(
    file,
    original,
    header + kept.join(''),
    [...byMonth].map(([m, list]) => ({
      file: join(ARCHIVE, `progress-${m}.md`),
      count: list.length,
      text: list.join(''),
      header:
        `# 进度台账归档 · ${m}\n\n> 从 memory-bank/progress.md 按日期原样搬过来的旧节（搬运用 node tools/memory-bank/archive.mjs progress）。` +
        '内容逐字节不变、只追加不修改；找某一节可以直接在本目录 grep 标题。\n\n',
    })),
  );
  process.exit(0);
}

const mi = args.indexOf('--move');
if (mi === -1 || !args[mi + 1]) {
  console.error('plan 需要 --move <选择器，逗号分隔>，例如 --move 7-16,S系列');
  process.exit(2);
}
const selectors = args[mi + 1].split(',').map((s) => s.trim()).filter(Boolean);
const file = join(MB, 'implementation-plan.md');
const original = readFileSync(file, 'utf8');
const chunks = original.split(/^## /m);
const header = chunks[0];
const secs = chunks.slice(1).map((s) => `## ${s}`);
const match = (s) =>
  selectors.some((sel) => {
    const range = /^(\d+)-(\d+)$/.exec(sel);
    if (!range) return s.slice(3).startsWith(sel);
    const n = /^## (\d+) ·/.exec(s);
    return n && Number(range[1]) <= Number(n[1]) && Number(n[1]) <= Number(range[2]);
  });
const kept = secs.filter((s) => !match(s));
const moved = secs.filter(match);
if (!moved.length) {
  console.error('没有匹配到任何顶层小节');
  process.exit(1);
}
console.log('要搬走的顶层小节：');
for (const s of moved) console.log(`   ${s.split('\n', 1)[0].slice(0, 90)}`);
commit(file, original, header + kept.join(''), [
  {
    file: join(ARCHIVE, 'implementation-plan-done.md'),
    count: moved.length,
    text: moved.join(''),
    header:
      '# 施工计划归档 · 已完成的线\n\n> 从 memory-bank/implementation-plan.md 原样搬过来的已完成小节（搬运用 node tools/memory-bank/archive.mjs plan）。' +
      '内容逐字节不变、节号不变；别处引用「implementation-plan 第 N 节」时到这里找。只追加不修改。\n\n',
  },
]);

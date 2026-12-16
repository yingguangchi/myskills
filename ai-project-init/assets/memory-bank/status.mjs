#!/usr/bin/env node
// 当前进度摘要：从 memory-bank/progress.md 抽「最新若干节的标题 + 状态类小标题下的首段」，打印到标准输出。
// 为什么要有它：progress.md 是只追加的台账，新会话不需要读全量，只需要知道做到哪、什么在等人。
// 用法：pnpm status [--sections 25] [--chars 180]（等价 node tools/memory-bank/status.mjs）
// 只读不改；摘要永远现抽，不存在「摘要过期」。要细节按节标题去 progress.md 查，更早的在 memory-bank/archive/。
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = join(dirname(fileURLToPath(import.meta.url)), '..', '..');
const args = process.argv.slice(2);
const num = (flag, dflt) => {
  const i = args.indexOf(flag);
  return i !== -1 && Number(args[i + 1]) > 0 ? Number(args[i + 1]) : dflt;
};
const SECTIONS = num('--sections', 25);
const CHARS = num('--chars', 180);

// 状态类小标题：各节写法不完全统一，按关键词认（待办 / 没验的 / 等负责人 / 已知未修 / 遗留 / 没做的 …）
const STATUS_LABEL = /状态|等负责人|没验|没做|待办|遗留|已知未修|留给|下一步|未推送|没推送|剩余/;
// 没有状态类小标题的节，退而取第一段正文；只写了标题、正文在下一行的（「**做了什么**：」）不算正文
const isEmpty = (line) => !line.trim() || /^\*\*[^*]{2,16}\*\*[：:]\s*$/.test(line) || /^\*\*关键文件\*\*/.test(line);

const src = readFileSync(join(ROOT, 'memory-bank', 'progress.md'), 'utf8');
const chunks = src.split(/^## /m);
const sections = chunks.slice(1);
const picked = sections.slice(-SECTIONS).reverse(); // 最新的在前
const clip = (t, n) => {
  const one = t.replace(/\s+/g, ' ').trim();
  return one.length > n ? `${one.slice(0, n)}…` : one;
};
const titleOf = (sec) => clip(sec.split('\n', 1)[0], 110);
// 标题有的以日期开头、有的把日期写在括号里：取标题里第一个日期，没有就原样给标题开头
const dateOf = (sec) => /\d{4}-\d{2}-\d{2}/.exec(sec.split('\n', 1)[0])?.[0] ?? titleOf(sec).slice(0, 10);

const out = [];
out.push('# 当前进度（脚本从 memory-bank/progress.md 抽的，别手改）');
out.push(
  `台账共 ${sections.length} 节、${(Buffer.byteLength(src) / 1024).toFixed(0)}KB；下面是最新 ${picked.length} 节` +
    `（${dateOf(picked[picked.length - 1])} ～ ${dateOf(picked[0])}）。` +
    '细节按标题去 progress.md 查，更早的在 memory-bank/archive/。',
);
out.push('');
for (const sec of picked) {
  const body = sec.slice(sec.indexOf('\n') + 1);
  const lines = [];
  for (const m of body.matchAll(/^\*\*([^*\n]{2,16})\*\*([^\n]*)/gm)) {
    if (!STATUS_LABEL.test(m[1])) continue;
    const own = m[2].replace(/^\s*[：:]\s*/, '');
    const text =
      own || body.slice(m.index + m[0].length).split('\n').map((l) => l.trim()).find((l) => !isEmpty(l)) || '';
    if (text) lines.push(`- **${m[1]}**：${clip(text, CHARS)}`);
  }
  if (!lines.length) {
    const first = body.split('\n').map((l) => l.trim()).find((l) => !isEmpty(l));
    if (first) lines.push(`- ${clip(first, CHARS)}`);
  }
  out.push(`## ${titleOf(sec)}`, ...lines.slice(0, 4), '');
}
process.stdout.write(out.join('\n'));

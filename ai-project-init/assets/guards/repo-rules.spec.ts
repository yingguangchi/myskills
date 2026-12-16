import { readdirSync, readFileSync, statSync } from 'node:fs';
import { join, relative } from 'node:path';

// 源码扫描规则的骨架（jest + TypeScript；用 vitest 时把全局的 describe / it / expect 换成从 'vitest' 导入，其余不变）。
// 装到：<repo>/<端>/test/repo-rules.spec.ts。只读源码与配置，不连数据库、不起应用。
// 三条示例规则按铁律清单增删（对照表见 ai-project-init 技能的 assets/guards/rules-to-checks.md）；每条规则一个 it，失败信息给出「文件:行」。
// 每条新规则都要：故意写坏一次 → 看到红 → 恢复 → 绿；把这次红绿记进 progress.md。
const ROOT = join(__dirname, '..'); // 本端包根
const SRC = join(ROOT, 'src'); // 被扫的目录
const SKIP = new Set(['node_modules', 'dist']); // 不扫的目录名

/** 递归收集 dir 下的 .ts 文件（别的后缀按需加） */
function tsFiles(dir: string): string[] {
  const out: string[] = [];
  for (const name of readdirSync(dir)) {
    if (SKIP.has(name)) continue;
    const full = join(dir, name);
    if (statSync(full).isDirectory()) out.push(...tsFiles(full));
    else if (name.endsWith('.ts')) out.push(full);
  }
  return out;
}

/**
 * 去掉注释但保留字符串内容与换行（行号不变）。逐字符扫描：字符串里的 `//`（如 URL）不当注释。
 */
function stripComments(src: string): string {
  let out = '';
  let mode: 'code' | 'line' | 'block' | 'single' | 'double' | 'template' = 'code';
  for (let i = 0; i < src.length; ) {
    const c = src[i];
    const n = src[i + 1];
    if (mode === 'code') {
      if (c === '/' && n === '/') { mode = 'line'; out += '  '; i += 2; continue; }
      if (c === '/' && n === '*') { mode = 'block'; out += '  '; i += 2; continue; }
      if (c === "'") mode = 'single';
      else if (c === '"') mode = 'double';
      else if (c === '`') mode = 'template';
      out += c;
      i += 1;
      continue;
    }
    if (mode === 'line') {
      if (c === '\n') { mode = 'code'; out += c; } else out += ' ';
      i += 1;
      continue;
    }
    if (mode === 'block') {
      if (c === '*' && n === '/') { mode = 'code'; out += '  '; i += 2; }
      else { out += c === '\n' ? '\n' : ' '; i += 1; }
      continue;
    }
    // 字符串内：内容原样保留；跳过转义字符
    if (c === '\\') { out += c + (n ?? ''); i += 2; continue; }
    if ((mode === 'single' && c === "'") || (mode === 'double' && c === '"') || (mode === 'template' && c === '`')) {
      mode = 'code';
    }
    out += c;
    i += 1;
  }
  return out;
}

const files = tsFiles(SRC).map((full) => ({ rel: relative(ROOT, full), text: stripComments(readFileSync(full, 'utf8')) }));
/** 正则命中的位置，形如「文件:行」 */
const hits = (re: RegExp) =>
  files.flatMap((f) => f.text.split('\n').flatMap((line, i) => (re.test(line) ? [`${f.rel}:${i + 1}`] : [])));
/** 去掉行号，只留文件名——用来跟白名单比 */
const fileOf = (loc: string) => loc.replace(/:\d+$/, '');

// 没有这条的话，目录写错、后缀写错都会变成「扫了个空还全绿」
it('sanity：扫到了源码文件', () => {
  expect(files.length).toBeGreaterThan(10);
});

// 示例 A · 零容忍：某个调用只许出现在白名单文件里
it('规则 A：<某个调用> 只在白名单文件里出现', () => {
  const ALLOW = new Set<string>(['src/<目录>/<文件>.ts']);
  expect(hits(/\b<某个调用>\s*\(/).filter((loc) => !ALLOW.has(fileOf(loc)))).toEqual([]);
});

// 示例 B · 棘轮：存量违规只许降、不许升（基线 = 装这条检查那天的数；降了就把基线改成新数）
it('规则 B：不写字面色值（棘轮，基线 0）', () => {
  expect(hits(/#[0-9a-fA-F]{6}\b/).length).toBeLessThanOrEqual(0);
});

// 示例 C · 配置断言：依赖大版本锁定（升级经负责人裁定后改这里）
it('规则 C：<某个依赖> 主版本锁定在 6', () => {
  const pkg = JSON.parse(readFileSync(join(ROOT, 'package.json'), 'utf8'));
  expect(pkg.dependencies['<某个依赖>']).toMatch(/^\D*6\./);
});

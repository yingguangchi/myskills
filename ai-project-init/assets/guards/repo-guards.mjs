#!/usr/bin/env node
// 仓库级守卫（零依赖，Node ≥ 20，只用内置模块）——把写在说明文字里靠自觉的规矩变成机器检查。
// 用法：node tools/guards/repo-guards.mjs <secrets|history|schema> [--base <git 引用>]
//   secrets             已跟踪文件的密钥扫描（文件名规则 + 内容规则）
//   history --base ref  受保护目录不可变 + 不可变素材 + 改了真源要同步文档（--base 缺省 HEAD~1）
//   schema              ORM 模型是迁移结果的镜像（列与表层面；SCHEMA_CHECK 填了才有这个子命令）
// 输出只报「规则名 + 文件:行」，任何时候不回显命中内容；发现违规退出码 1。
// 模板来自 ai-project-init 技能：装到 <repo>/tools/guards/ 后只改下面「按项目改这一段」，其余不用动。
import { execFileSync } from 'node:child_process';
import { readFileSync } from 'node:fs';
import { join } from 'node:path';

// ==================== 按项目改这一段 ====================
// 受保护目录：提交后里面的文件不许改、不许删，只许「新增且文件名合规」。
//   dir：相对仓库根；label：规则名前缀；nameOk：新增文件必须满足的命名。
const PROTECTED = [{ dir: 'server/prisma/sql', label: '迁移', nameOk: /^\d{2}_[a-z0-9_]+\.sql$/ }];

// 不可变素材：不许删、不许改名；文本文件连「去掉第一行之后的全部字节」都不许变（首行标题允许随定稿改），二进制任何改动都算违规；新增不拦。
const IMMUTABLE = [{ dir: 'Docs/原始素材', label: '素材' }];

// 同步规则：when 目录在这批提交里有改动时，scope 下文件名匹配 then 的文档至少要有一个也改了。
const DOC_SYNC = [
  {
    when: 'server/prisma/sql',
    scope: 'Docs/需求解读',
    then: /\/15_/,
    label: '迁移-改了表没同步 15 号文档',
    hint: 'server/prisma/sql 有改动，但 Docs/需求解读/15_数据库设计规范.md 没改',
  },
];

// 密钥扫描的豁免：只放负责人裁定过的，逐条写明理由与日期；新项目默认留空（EXEMPT = []）。
//   scope：'all' = 这个文件名和内容都不查；'filename' = 只豁免文件名规则，内容照扫。
const EXEMPT = [
  {
    name: 'key/ 整目录',
    match: (rel) => rel.startsWith('key/'),
    scope: 'all',
    why: '签名证书、口令、第三方 AppSecret 与上传私钥放这里（负责人 2026-11-27、2026-12-07 裁定；仓库保持私有，泄露就去对应平台重置）',
  },
  {
    name: 'admin/.env*',
    match: (rel, name) => rel.startsWith('admin/') && DOTENV.test(name),
    scope: 'filename',
    why: '构建期开关，里面没有密钥',
  },
];

// ORM 模型与迁移结果一致（用 Prisma、且 DDL 的真源是 SQL 文件时才需要）：填成 { package, model } 后 schema 子命令才可用。
// 做法：问 Prisma「把当前库变成模型描述的样子要执行哪些语句」（migrate diff），只拦列与表层面的语句——默认值、外键、索引的
// 出入不拦：只有列对不上才会让读写悄悄丢数据（读的时候不返回模型里没有的列）。
const SCHEMA_CHECK = null; // 例：{ package: '@xxx/server', model: 'prisma/schema.prisma' }
// ==================== 以上按项目改，以下不用动 ====================

const GIT_MAX_BUFFER = 256 * 1024 * 1024; // git show 大图时兜底
// quotepath=off：中文路径按原样输出，不做八进制转义
const git = (...args) => execFileSync('git', ['-c', 'core.quotepath=off', ...args], { maxBuffer: GIT_MAX_BUFFER });

// ---------- 参数 ----------
const CMDS = SCHEMA_CHECK ? ['secrets', 'history', 'schema'] : ['secrets', 'history'];
const usage = `用法：node tools/guards/repo-guards.mjs <${CMDS.join('|')}> [--base <git 引用>]`;
const args = process.argv.slice(2);
const cmd = args[0];
const baseIdx = args.indexOf('--base');
const base = baseIdx !== -1 ? args[baseIdx + 1] : 'HEAD~1';
if (!CMDS.includes(cmd)) {
  console.error(usage);
  process.exit(2);
}

process.chdir(git('rev-parse', '--show-toplevel').toString().trim());

const violations = [];
const report = (rule, loc) => violations.push(`${rule}  ${loc}`);

// ---------- secrets ----------
const CERT_EXT = /\.(pem|p12|pfx|jks|keystore|key)$/;
const DOTENV = /^\.env(\..+)?$/;

// 内容规则（逐行匹配；一行至多记一条）
const LINE_RULES = [
  ['内容-API密钥(sk-)', /\bsk-[A-Za-z0-9]{20,}/],
  ['内容-私钥块头', /-----BEGIN [A-Z ]*PRIVATE KEY-----/],
  ['内容-阿里云AccessKeyID', /\bLTAI[A-Za-z0-9]{12,}\b/],
  ['内容-AppSecret十六进制', /\bappsecret\b['"\s:=]{0,8}[0-9a-f]{32}\b/i],
];
// 密钥环境变量被赋了具体值：等号/冒号后 ≥8 位非空白；值的引用/占位豁免见 isEnvValueRefOrPlaceholder。
// 这条只扫代码/配置类文件——.md 等散文里提环境变量名太常见，不适用；其余规则照旧扫全部文本文件。
// 变量名清单按项目改：只列真正是密钥的那几个。
const SECRET_ENVS = ['DASHSCOPE_API_KEY', 'OSS_ACCESS_KEY_SECRET', 'WECHAT_APP_SECRET', 'JWT_SECRET'];
const ENV_ASSIGN = new RegExp(`\\b(${SECRET_ENVS.join('|')})\\b['"]?\\s*[:=]\\s*["']?([^\\s"']{8,})`);
const ENV_ASSIGN_EXT = /\.(ts|js|mjs|cjs|json|yml|yaml|sh|toml|ini|conf|example)$/;
// 带密码的数据库连接串：postgres(ql)://用户:密码@
const DB_URL = /\bpostgres(?:ql)?:\/\/[^\s:@/]+:([^\s@/]+)@\S/;

// 命中的「值」是引用或占位（按形态豁免，不靠文件白名单）
const isEnvValueRefOrPlaceholder = (v) =>
  /^[A-Za-z_$][\w$]*(\.[\w$]+)+/.test(v) || // 带点的标识符链：ENV.secret / process.env.X / Joi.string()…
  v.includes('(') || // 含函数调用（Joi.string()…）
  /^[A-Z_][A-Z0-9_]*$/.test(v) || // 全大写常量名：MP_SECRET
  /^[A-Z_][A-Z0-9_]*=/.test(v) || // 看着像下一条赋值：VAR= 后紧跟别的变量
  /^[$<{]/.test(v) || // 以 $ / < / { 开头（环境引用、模板占位）
  /^(change-me|test|fake|stub|dummy|example|sample|placeholder|xxx|your-)/i.test(v); // 占位前缀
const isDbPlaceholder = (v) =>
  /^(postgres|password|xxx)$/i.test(v) || /^<.*>$/.test(v) || /^\$\{.*\}$/.test(v) || v.startsWith('$');

function scanContent(rel, name, buf) {
  // 赋值规则的适用面：代码/配置扩展名，或 .env* 这类点文件
  const envAssignApplies = ENV_ASSIGN_EXT.test(name) || name.startsWith('.env');
  const lines = buf.toString('utf8').split(/\r?\n/);
  for (let i = 0; i < lines.length; i++) {
    const line = lines[i];
    const loc = `${rel}:${i + 1}`;
    for (const [rule, re] of LINE_RULES) if (re.test(line)) report(rule, loc);
    const env = envAssignApplies ? line.match(ENV_ASSIGN) : null;
    // 捕获按「非空白引号串」取，尾部的语句标点（MP_SECRET; 的分号）不算值的一部分
    if (env && !isEnvValueRefOrPlaceholder(env[2].replace(/[;,'"]+$/, ''))) {
      report('内容-密钥环境变量赋值', loc);
    }
    const db = line.match(DB_URL);
    if (db && !isDbPlaceholder(db[1])) report('内容-数据库连接串带密码', loc);
  }
}

function cmdSecrets() {
  const files = git('ls-files', '-z').toString().split('\0').filter(Boolean);
  let scanned = 0;
  for (const rel of files) {
    const name = rel.replace(/.*\//, '');
    const exempt = EXEMPT.find((e) => e.match(rel, name));
    if (exempt?.scope === 'all') continue;
    const dotenvHit = DOTENV.test(name) && name !== '.env.example';
    if (CERT_EXT.test(name) || name.startsWith('id_rsa') || (dotenvHit && exempt?.scope !== 'filename')) {
      report(dotenvHit ? '文件名-.env入库' : '文件名-证书/私钥后缀', rel);
      continue; // 不该被跟踪的文件不再扫内容
    }
    const buf = readFileSync(join('.', rel));
    if (buf.length > 2 * 1024 * 1024) continue; // >2MB 跳过
    if (buf.includes(0)) continue; // 含 NUL 字节的二进制跳过
    scanned++;
    scanContent(rel, name, buf);
  }
  return scanned;
}

// ---------- history ----------
function cmdHistory(base) {
  try {
    git('rev-parse', '--verify', '--quiet', `${base}^{commit}`);
  } catch {
    console.error(`history: 基线引用无法解析：${base}`);
    process.exit(1);
  }

  const diff = (path) => git('diff', '--name-status', base, 'HEAD', '--', path).toString().split('\n').filter(Boolean);

  // 受保护目录：只允许「新增且文件名合规」，其余任何状态（M/D/R/T/C…）都意味着动过已提交的文件，一律违规
  for (const { dir, label, nameOk } of PROTECTED) {
    for (const line of diff(dir)) {
      const [st, ...paths] = line.split('\t');
      if (st.startsWith('A')) {
        const name = paths[paths.length - 1].replace(/.*\//, '');
        if (!nameOk.test(name)) report(`${label}-新增文件名不合规`, `${paths[0]} (A)`);
      } else {
        report(`${label}-已提交文件不可变`, `${paths[0]} (${st})`);
      }
    }
  }

  // 改了真源要同步文档：只查增量——建线之前已经脱节的部分不在本规则范围
  for (const { when, scope, then, label, hint } of DOC_SYNC) {
    if (diff(when).length === 0) continue;
    const docs = git('ls-files', '--', scope).toString().split('\n').filter((p) => then.test(p));
    if (!docs.some((p) => diff(p).length > 0)) report(label, hint);
  }

  // 不可变素材：D/R 违规；M 时二进制变更违规，文本文件比较「去掉第一行之后的全部字节」；新增不拦
  for (const { dir, label } of IMMUTABLE) {
    for (const line of diff(dir)) {
      const [st, ...paths] = line.split('\t');
      if (st.startsWith('A')) continue;
      const path = paths[0];
      if (!st.startsWith('M')) {
        report(`${label}-不可变`, `${path} (${st})`);
        continue;
      }
      const numstat = git('diff', '--numstat', base, 'HEAD', '--', path).toString();
      if (numstat.startsWith('-\t-\t')) {
        report(`${label}-不可变`, `${path} (二进制变更)`);
        continue;
      }
      const tailAfterFirstLine = (ref) => {
        const buf = git('show', `${ref}:${path}`);
        const nl = buf.indexOf(0x0a);
        return nl === -1 ? Buffer.alloc(0) : buf.subarray(nl + 1);
      };
      if (!tailAfterFirstLine(base).equals(tailAfterFirstLine('HEAD'))) {
        report(`${label}-不可变`, `${path} (首行之外有改动)`);
      }
    }
  }
}

// ---------- schema ----------
// 只拦列与表层面的语句：加列 / 删列 / 改类型 / 改可空 / 改列名 / 建表 / 删表 / 枚举
const SCHEMA_LEVEL =
  /\b(ADD COLUMN|DROP COLUMN|SET DATA TYPE|SET NOT NULL|DROP NOT NULL|RENAME COLUMN|CREATE TABLE|DROP TABLE|CREATE TYPE|DROP TYPE|ALTER TYPE|ADD VALUE)\b/;
function cmdSchema() {
  if (!process.env.DATABASE_URL) {
    console.error(`schema: 需要 DATABASE_URL 指向一个已灌完全部迁移的库（本地先跑迁移）`);
    process.exit(1);
  }
  let script;
  try {
    script = execFileSync(
      'pnpm',
      ['--filter', SCHEMA_CHECK.package, 'exec', 'prisma', 'migrate', 'diff',
        '--from-url', process.env.DATABASE_URL, '--to-schema-datamodel', SCHEMA_CHECK.model, '--script'],
      { encoding: 'utf8', stdio: ['ignore', 'pipe', 'inherit'], timeout: 120_000 },
    );
  } catch {
    console.error('schema: prisma migrate diff 没跑成功（见上方输出）');
    process.exit(1);
  }
  for (const stmt of script.split(/(?=^-- )/m)) {
    if (SCHEMA_LEVEL.test(stmt)) {
      report('镜像-模型与迁移结果不一致', stmt.trim().replace(/\s+/g, ' ').slice(0, 200));
    }
  }
}

// ---------- 主流程 ----------
const scanned = cmd === 'secrets' ? cmdSecrets() : cmd === 'history' ? (cmdHistory(base), 0) : (cmdSchema(), 0);

if (violations.length) {
  for (const v of violations) console.log(`违规 ${v}`);
  console.error(`repo-guards(${cmd})：共 ${violations.length} 处违规`);
  process.exit(1);
}
console.log(
  cmd === 'secrets'
    ? `repo-guards(secrets)：通过（已扫描 ${scanned} 个已跟踪文本文件；豁免 ${EXEMPT.length} 条${
        EXEMPT.length ? `：${EXEMPT.map((e) => e.name).join('、')}` : ''
      }）`
    : cmd === 'history'
      ? `repo-guards(history)：通过（基线 ${base}）`
      : 'repo-guards(schema)：通过（模型与迁移结果在列与表层面一致）',
);

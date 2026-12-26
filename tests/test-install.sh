#!/usr/bin/env bash
# myskills 安装行为端到端测试（独立入口，bash 无框架）
# 用法：bash tests/test-install.sh
# 原则：全部断言在 mktemp -d 的临时 HOME 沙箱里运行 install.sh，绝不触碰真实 HOME。
#       只断言外部行为（链接指向/备份内容/幂等/降级/非仓库内容未触碰），不断言脚本内部实现。
# 退出码：0 全部通过；1 有失败。

set -u

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
INSTALL_SH="$REPO_ROOT/install.sh"

PASS_COUNT=0
FAIL_COUNT=0
TMP_HOMES=()

say()  { printf '%s\n' "$*"; }
pass() { printf 'ok    %s\n' "$*"; PASS_COUNT=$((PASS_COUNT + 1)); }
fail() { printf 'FAIL  %s\n' "$*"; FAIL_COUNT=$((FAIL_COUNT + 1)); }

mk_home() { # 只创建并打印临时 HOME 路径；调用处负责 TMP_HOMES+=() 登记（子 shell 追加传不回父 shell）
  local h
  h="$(mktemp -d)" || { say "无法创建临时 HOME"; exit 1; }
  printf '%s' "$h"
}

cleanup() {
  local h
  for h in "${TMP_HOMES[@]:-}"; do
    [ -n "$h" ] && rm -rf "$h"
  done
}
trap cleanup EXIT

# 在指定 HOME 沙箱里执行安装；额外参数原样传给 install.sh
run_install() {
  local home="$1"; shift
  ( HOME="$home" bash "$INSTALL_SH" "$@" )
}

# 在指定 HOME 沙箱里以强制复制模式执行安装（环境变量方式）
run_install_copy_env() {
  local home="$1"
  ( HOME="$home" MYSKILLS_FORCE_COPY=1 bash "$INSTALL_SH" )
}

# ---------- 仓库自有清单（与安装契约同一规则：含 SKILL.md 的顶层目录，排除基础设施目录） ----------
SKILL_NAMES=()
for d in "$REPO_ROOT"/*/; do
  name="${d%/}"; name="${name##*/}"
  case "$name" in
    .*|docs|tests|agents|config|node_modules) continue ;;
  esac
  [ -f "$REPO_ROOT/$name/SKILL.md" ] && SKILL_NAMES+=("$name")
done

AGENT_FILES=()
for f in "$REPO_ROOT"/agents/*.md; do
  [ -f "$f" ] && AGENT_FILES+=("${f##*/}")
done

SKILL_ROOTS=(".zcode/skills" ".claude/skills" ".agents/skills")

# 额度脚本安装目标（相对 HOME）与仓库源
QUOTA_SRC="$REPO_ROOT/config/scripts/quota-snapshot.py"
QUOTA_TARGET_REL=".config/opencode/scripts/quota-snapshot.py"

# ---------- 断言辅助 ----------
assert_eq() { # <desc> <expected> <actual>
  if [ "$2" = "$3" ]; then pass "$1"; else fail "$1（期望 [$2]，实际 [$3]）"; fi
}

assert_symlink_to() { # <desc> <link-path> <expected-target>
  local actual
  if [ ! -L "$2" ]; then
    fail "$1（$2 不是 symlink）"
    return
  fi
  actual="$(readlink "$2")"
  assert_eq "$1" "$3" "$actual"
}

assert_file_same_as() { # <desc> <file> <src-file>
  if [ -L "$2" ]; then fail "$1（$2 是 symlink，期望真实文件）"; return; fi
  if cmp -s "$3" "$2"; then pass "$1"; else fail "$1（内容与 $3 不一致）"; fi
}

backup_count() { # <dir> -> 该目录下 *.bak-* 条目数
  local n=0 e
  for e in "$1"/*.bak-*; do
    [ -e "$e" ] || [ -L "$e" ] && n=$((n + 1))
  done
  printf '%d' "$n"
}

backup_dir_of() { # <path> -> 该条目的备份落点目录（扫描根内条目 → <root>-backups 兄弟目录；其余原地）
  local parent="${1%/*}" r
  for r in "${SKILL_ROOTS[@]}"; do
    case "$parent" in
      */"$r") printf '%s' "${parent}-backups"; return 0 ;;
    esac
  done
  case "$parent" in
    */.zcode/agents) printf '%s' "${parent}-backups"; return 0 ;;
  esac
  printf '%s' "$parent"
}

find_backup_of() { # <path> -> 输出备份落点目录下第一个 <名>.bak-*（无则返回 1）
  local bdir name e
  bdir="$(backup_dir_of "$1")"
  name="${1##*/}"
  for e in "$bdir/$name".bak-*; do
    if [ -e "$e" ] || [ -L "$e" ]; then printf '%s' "$e"; return 0; fi
  done
  return 1
}

assert_no_bak_in_scan_root() { # <desc> <dir>
  local e
  for e in "$2"/*.bak-*; do
    if [ -e "$e" ] || [ -L "$e" ]; then
      fail "$1（扫描根内发现备份残留：${e}）"
      return
    fi
  done
  pass "$1"
}

total_backup_count() { # <home> -> 全部备份总数（-backups 兄弟目录内 + 单文件原地备份）
  local home="$1" total=0 r e
  for r in "${SKILL_ROOTS[@]}"; do
    [ -d "$home/$r-backups" ] && total=$((total + $(backup_count "$home/$r-backups")))
  done
  [ -d "$home/.zcode/agents-backups" ] && total=$((total + $(backup_count "$home/.zcode/agents-backups")))
  for e in "$home/.zcode"/AGENTS.md.bak-*; do
    { [ -e "$e" ] || [ -L "$e" ]; } && total=$((total + 1))
  done
  for e in "$home/.config/opencode/scripts"/quota-snapshot.py.bak-*; do
    { [ -e "$e" ] || [ -L "$e" ]; } && total=$((total + 1))
  done
  printf '%d' "$total"
}

say "== myskills 安装行为端到端测试 =="
say "仓库：$REPO_ROOT"
say "清单：${#SKILL_NAMES[@]} 个技能目录，${#AGENT_FILES[@]} 个角色定义"

if [ ! -f "$INSTALL_SH" ]; then
  fail "install.sh 不存在（${INSTALL_SH}）"
  say ""
  say "结果：通过 ${PASS_COUNT}，失败 ${FAIL_COUNT}"
  exit 1
fi

# =====================================================================
# 场景 0：额度脚本与安装检测不写死本机绝对路径（bl / opencode-cli 动态发现）
# =====================================================================
say ""
say "[场景0] 额度脚本与安装检测使用动态路径，不硬编码 ServBay/个人目录"
if grep -q 'def find_bl' "$QUOTA_SRC" && ! grep -q 'ServBay' "$QUOTA_SRC" && ! grep -q '/Users/' "$QUOTA_SRC"; then
  pass "场景0 quota-snapshot.py 动态查找 bl，无 ServBay/个人绝对路径"
else
  fail "场景0 quota-snapshot.py 仍含硬编码路径或缺少 find_bl"
fi
if grep -q 'find_quota_cli' "$INSTALL_SH" && ! grep -q 'ServBay' "$INSTALL_SH" && ! grep -q '/Users/' "$INSTALL_SH"; then
  pass "场景0 install.sh 动态查找 opencode-cli/bl，无 ServBay/个人绝对路径"
else
  fail "场景0 install.sh 仍含硬编码路径或缺少 find_quota_cli"
fi

# =====================================================================
# 场景 1：全新临时 HOME，symlink 模式安装
# =====================================================================
say ""
say "[场景1] 干净 HOME：symlink 安装，链接指向仓库"
H1="$(mk_home)"; TMP_HOMES+=("$H1")
run_install "$H1" >/dev/null 2>&1; rc1=$?
assert_eq "场景1 install.sh 退出码为 0" "0" "$rc1"

mismatch=""
for r in "${SKILL_ROOTS[@]}"; do
  for s in "${SKILL_NAMES[@]}"; do
    t="$H1/$r/$s"
    if [ ! -L "$t" ] || [ "$(readlink "$t")" != "$REPO_ROOT/$s" ]; then
      mismatch="$mismatch $r/$s"
    fi
  done
done
if [ -z "$mismatch" ]; then
  pass "场景1 三个技能根目录下全部仓库技能均为 symlink 且指向仓库源（$(( ${#SKILL_ROOTS[@]} * ${#SKILL_NAMES[@]} )) 项）"
else
  fail "场景1 以下技能链接缺失或指向错误：$mismatch"
fi

mismatch=""
for a in "${AGENT_FILES[@]}"; do
  t="$H1/.zcode/agents/$a"
  if [ -L "$t" ] || [ ! -f "$t" ]; then mismatch="$mismatch $a(非真实文件)"; continue; fi
  cmp -s <(sed "s|~/.zcode/|$H1/.zcode/|g" "$REPO_ROOT/agents/$a") "$t" || mismatch="$mismatch $a(内容未按 ~ 展开)"
done
if [ -z "$mismatch" ]; then
  pass "场景1 全部角色定义为真实文件且 ~ 已展开为沙箱 HOME 绝对路径（ZCode 代理扫描不认 symlink）"
else
  fail "场景1 角色安装不符：$mismatch"
fi

assert_symlink_to "场景1 全局 AGENTS.md symlink 指向仓库 config/AGENTS.md" \
  "$H1/.zcode/AGENTS.md" "$REPO_ROOT/config/AGENTS.md"

if [ -f "$QUOTA_SRC" ]; then
  assert_symlink_to "场景1 额度脚本 symlink 指向仓库 config/scripts/quota-snapshot.py" \
    "$H1/$QUOTA_TARGET_REL" "$QUOTA_SRC"
else
  fail "场景1 仓库缺少 config/scripts/quota-snapshot.py，无法断言额度脚本安装"
fi

# =====================================================================
# 场景 2：预置外部内容 + 同名真实目录/文件 → 备份替换；重跑幂等
# =====================================================================
say ""
say "[场景2] 备份与幂等：外部内容不触碰，同名真实内容先备份，重跑不重复备份"
H2="$(mk_home)"; TMP_HOMES+=("$H2")
S0="${SKILL_NAMES[0]}"
A0="${AGENT_FILES[0]}"

# 非仓库来源内容（三个技能根 + 角色目录各放一份）
mkdir -p "$H2/.zcode/skills/foreign-skill" "$H2/.claude/skills/foreign-claude" "$H2/.agents/skills/foreign-agents" "$H2/.zcode/agents"
printf 'foreign-zcode\n'  > "$H2/.zcode/skills/foreign-skill/SKILL.md"
printf 'foreign-claude\n' > "$H2/.claude/skills/foreign-claude/SKILL.md"
printf 'foreign-agents\n' > "$H2/.agents/skills/foreign-agents/SKILL.md"
printf 'foreign-agent\n'  > "$H2/.zcode/agents/foreign-agent.md"
# 与仓库技能同名的本地真实目录（模拟本地漂移）
mkdir -p "$H2/.zcode/skills/$S0"
printf 'local-drift\n' > "$H2/.zcode/skills/$S0/LOCAL.md"
# 与仓库角色同名的本地真实文件
printf 'local-agent-drift\n' > "$H2/.zcode/agents/$A0"
# 另一个角色预置为指向仓库的旧 symlink（复现 2026-12-25 事故：ZCode 扫不到 symlink 致代理全灭）
A1="${AGENT_FILES[1]:-}"
if [ -n "$A1" ] && [ "$A1" != "$A0" ]; then
  ln -s "$REPO_ROOT/agents/$A1" "$H2/.zcode/agents/$A1"
fi
# 已有全局 AGENTS.md
printf 'my-local-global-rules\n' > "$H2/.zcode/AGENTS.md"
# 已有额度脚本（模拟本地旧版本）
mkdir -p "$H2/.config/opencode/scripts"
printf 'local-quota-drift\n' > "$H2/.config/opencode/scripts/quota-snapshot.py"

run_install "$H2" >/dev/null 2>&1; rc2=$?
assert_eq "场景2 install.sh 退出码为 0" "0" "$rc2"

# 非仓库内容未触碰、也未被备份
assert_eq "场景2 外部技能 foreign-skill 内容原样保留" \
  "foreign-zcode" "$(cat "$H2/.zcode/skills/foreign-skill/SKILL.md" 2>/dev/null)"
if [ ! -L "$H2/.zcode/skills/foreign-skill" ] && [ -d "$H2/.zcode/skills/foreign-skill" ]; then
  pass "场景2 foreign-skill 仍是真实目录（未被换成链接）"
else
  fail "场景2 foreign-skill 被改动（不再是真实目录）"
fi
if find_backup_of "$H2/.zcode/skills/foreign-skill" >/dev/null; then
  fail "场景2 foreign-skill 被误备份"
else
  pass "场景2 foreign-skill 无备份产生"
fi
if find_backup_of "$H2/.zcode/agents/foreign-agent.md" >/dev/null; then
  fail "场景2 foreign-agent.md 被误备份"
else
  assert_eq "场景2 外部角色 foreign-agent.md 内容原样保留" \
    "foreign-agent" "$(cat "$H2/.zcode/agents/foreign-agent.md" 2>/dev/null)"
fi
[ -d "$H2/.claude/skills/foreign-claude" ] && [ ! -L "$H2/.claude/skills/foreign-claude" ] \
  && pass "场景2 .claude 下外部技能未触碰" || fail "场景2 .claude 下外部技能被改动"
[ -d "$H2/.agents/skills/foreign-agents" ] && [ ! -L "$H2/.agents/skills/foreign-agents" ] \
  && pass "场景2 .agents 下外部技能未触碰" || fail "场景2 .agents 下外部技能被改动"

# 同名真实目录 → 备份后替换为链接
assert_symlink_to "场景2 同名技能目录已替换为指向仓库的 symlink" \
  "$H2/.zcode/skills/$S0" "$REPO_ROOT/$S0"
if bak="$(find_backup_of "$H2/.zcode/skills/$S0")"; then
  case "$bak" in
    *"$S0.bak-"*) pass "场景2 技能备份目录命名符合 <名>.bak-<时间戳>（${bak}）" ;;
    *) fail "场景2 技能备份目录命名不符合 <名>.bak-<时间戳>（${bak}）" ;;
  esac
  case "$bak" in
    "$H2/.zcode/skills-backups/"*) pass "场景2 技能备份落在扫描根外的 skills-backups 兄弟目录" ;;
    *) fail "场景2 技能备份未落在 skills-backups 兄弟目录（${bak}）" ;;
  esac
  assert_eq "场景2 技能备份保留本地漂移内容" "local-drift" "$(cat "$bak/LOCAL.md" 2>/dev/null)"
else
  fail "场景2 同名技能真实目录未产生备份"
  fail "场景2 技能备份落点（无备份可查）"
  fail "场景2 技能备份保留本地漂移内容（无备份可查）"
fi

# 同名角色文件 → 备份后替换为真实文件（~ 展开）
if [ ! -L "$H2/.zcode/agents/$A0" ] \
  && cmp -s <(sed "s|~/.zcode/|$H2/.zcode/|g" "$REPO_ROOT/agents/$A0") "$H2/.zcode/agents/$A0"; then
  pass "场景2 同名角色文件已替换为真实文件且 ~ 展开为绝对路径"
else
  fail "场景2 同名角色文件未被替换为正确展开的真实文件"
fi
# 旧 symlink → 替换为真实文件（ZCode 扫不到 symlink 的事故回归）
if [ -n "$A1" ] && [ "$A1" != "$A0" ]; then
  if [ ! -L "$H2/.zcode/agents/$A1" ] \
    && cmp -s <(sed "s|~/.zcode/|$H2/.zcode/|g" "$REPO_ROOT/agents/$A1") "$H2/.zcode/agents/$A1"; then
    pass "场景2 旧角色 symlink 已替换为真实文件（ZCode 扫描回归）"
  else
    fail "场景2 旧角色 symlink 未被替换为真实文件"
  fi
fi
if bak="$(find_backup_of "$H2/.zcode/agents/$A0")"; then
  case "$bak" in
    "$H2/.zcode/agents-backups/"*) pass "场景2 角色备份落在扫描根外的 agents-backups 兄弟目录" ;;
    *) fail "场景2 角色备份未落在 agents-backups 兄弟目录（${bak}）" ;;
  esac
  assert_eq "场景2 角色备份保留本地漂移内容" "local-agent-drift" "$(cat "$bak" 2>/dev/null)"
else
  fail "场景2 同名角色真实文件未产生备份"
  fail "场景2 角色备份保留本地漂移内容（无备份可查）"
fi

# 扫描根内不得残留任何 .bak 目录/文件（防止加载器把备份当技能/角色加载）
for r in "${SKILL_ROOTS[@]}"; do
  assert_no_bak_in_scan_root "场景2 ${r} 扫描根内无 .bak 残留" "$H2/$r"
done
assert_no_bak_in_scan_root "场景2 .zcode/agents 扫描根内无 .bak 残留" "$H2/.zcode/agents"

# 全局 AGENTS.md → 备份后替换为链接
if bak="$(find_backup_of "$H2/.zcode/AGENTS.md")"; then
  assert_eq "场景2 全局规范备份保留原内容" "my-local-global-rules" "$(cat "$bak" 2>/dev/null)"
else
  fail "场景2 全局 AGENTS.md 未产生备份"
fi
assert_symlink_to "场景2 全局 AGENTS.md 已替换为指向仓库 config/AGENTS.md 的 symlink" \
  "$H2/.zcode/AGENTS.md" "$REPO_ROOT/config/AGENTS.md"

# 额度脚本 → 备份旧文件后替换为链接
if bak="$(find_backup_of "$H2/$QUOTA_TARGET_REL")"; then
  assert_eq "场景2 额度脚本备份保留本地旧内容" "local-quota-drift" "$(cat "$bak" 2>/dev/null)"
else
  fail "场景2 额度脚本旧文件未产生备份"
fi
assert_symlink_to "场景2 额度脚本已替换为指向仓库的 symlink" \
  "$H2/$QUOTA_TARGET_REL" "$QUOTA_SRC"

# 幂等：重跑退出码 0、不新增备份、链接仍正确、外部内容仍原样
bak_before="$(total_backup_count "$H2")"
run_install "$H2" >/dev/null 2>&1; rc2b=$?
assert_eq "场景2 重跑退出码为 0" "0" "$rc2b"
bak_after="$(total_backup_count "$H2")"
assert_eq "场景2 重跑不新增备份（幂等）" "$bak_before" "$bak_after"
assert_symlink_to "场景2 重跑后技能链接仍正确" "$H2/.zcode/skills/$S0" "$REPO_ROOT/$S0"
[ ! -L "$H2/.zcode/agents/$A0" ] && pass "场景2 重跑后角色仍是真实文件" || fail "场景2 重跑后角色变成了链接"
assert_symlink_to "场景2 重跑后全局规范链接仍正确" "$H2/.zcode/AGENTS.md" "$REPO_ROOT/config/AGENTS.md"
assert_symlink_to "场景2 重跑后额度脚本链接仍正确" "$H2/$QUOTA_TARGET_REL" "$QUOTA_SRC"
assert_eq "场景2 重跑后外部技能内容仍原样" \
  "foreign-zcode" "$(cat "$H2/.zcode/skills/foreign-skill/SKILL.md" 2>/dev/null)"

# =====================================================================
# 场景 3：强制降级复制模式（环境变量 MYSKILLS_FORCE_COPY=1）
# =====================================================================
say ""
say "[场景3] 降级复制模式：真实目录/文件、内容与仓库一致、幂等"
H3="$(mk_home)"; TMP_HOMES+=("$H3")
S1="${SKILL_NAMES[0]}"
if [ ${#SKILL_NAMES[@]} -gt 1 ]; then S2="${SKILL_NAMES[1]}"; else S2="$S1"; fi

mkdir -p "$H3/.zcode/skills/foreign-skill"
printf 'foreign-zcode\n' > "$H3/.zcode/skills/foreign-skill/SKILL.md"
# 预置一个与仓库技能同名但内容不同的真实目录，验证复制模式也会备份
mkdir -p "$H3/.claude/skills/$S2"
printf 'stale-copy\n' > "$H3/.claude/skills/$S2/STALE.md"

run_install_copy_env "$H3" >/dev/null 2>&1; rc3=$?
assert_eq "场景3 复制模式退出码为 0" "0" "$rc3"

mismatch=""
for r in "${SKILL_ROOTS[@]}"; do
  for s in "${SKILL_NAMES[@]}"; do
    t="$H3/$r/$s"
    if [ -L "$t" ]; then mismatch="$mismatch $r/$s(是链接)"; continue; fi
    diff -rq "$REPO_ROOT/$s" "$t" >/dev/null 2>&1 || mismatch="$mismatch $r/$s"
  done
done
if [ -z "$mismatch" ]; then
  pass "场景3 三个技能根目录全部为真实目录且内容与仓库一致"
else
  fail "场景3 复制结果不符：$mismatch"
fi

mismatch=""
for a in "${AGENT_FILES[@]}"; do
  t="$H3/.zcode/agents/$a"
  if [ -L "$t" ] || ! cmp -s <(sed "s|~/.zcode/|$H3/.zcode/|g" "$REPO_ROOT/agents/$a") "$t"; then mismatch="$mismatch $a"; fi
done
[ -z "$mismatch" ] && pass "场景3 全部角色定义为真实文件且内容与仓库 ~ 展开后一致" \
  || fail "场景3 角色复制结果不符：$mismatch"

assert_file_same_as "场景3 全局 AGENTS.md 为真实文件且内容与仓库一致" \
  "$H3/.zcode/AGENTS.md" "$REPO_ROOT/config/AGENTS.md"

assert_file_same_as "场景3 额度脚本为真实文件且内容与仓库一致" \
  "$H3/$QUOTA_TARGET_REL" "$QUOTA_SRC"

assert_eq "场景3 外部技能内容原样保留" \
  "foreign-zcode" "$(cat "$H3/.zcode/skills/foreign-skill/SKILL.md" 2>/dev/null)"
[ ! -L "$H3/.claude/skills/$S2" ] && pass "场景3 复制模式下同名目录为真实目录（非链接）" \
  || fail "场景3 复制模式下同名目录仍是链接"
if bak="$(find_backup_of "$H3/.claude/skills/$S2")"; then
  case "$bak" in
    "$H3/.claude/skills-backups/"*) pass "场景3 复制模式备份落在扫描根外的 skills-backups 兄弟目录" ;;
    *) fail "场景3 复制模式备份未落在 skills-backups 兄弟目录（${bak}）" ;;
  esac
  assert_eq "场景3 复制模式下旧内容已备份" "stale-copy" "$(cat "$bak/STALE.md" 2>/dev/null)"
else
  fail "场景3 复制模式下旧真实目录未产生备份"
  fail "场景3 复制模式下旧内容已备份（无备份可查）"
fi
assert_no_bak_in_scan_root "场景3 .claude/skills 扫描根内无 .bak 残留" "$H3/.claude/skills"

bak_before3="$(total_backup_count "$H3")"
run_install_copy_env "$H3" >/dev/null 2>&1; rc3b=$?
assert_eq "场景3 复制模式重跑退出码为 0" "0" "$rc3b"
assert_eq "场景3 复制模式重跑不新增备份（内容一致则跳过）" "$bak_before3" "$(total_backup_count "$H3")"
diff -rq "$REPO_ROOT/$S1" "$H3/.zcode/skills/$S1" >/dev/null 2>&1 \
  && pass "场景3 复制模式重跑后内容仍与仓库一致" || fail "场景3 复制模式重跑后内容漂移"

# =====================================================================
# 场景 4：--copy 参数强制降级
# =====================================================================
say ""
say "[场景4] --copy 参数强制降级"
H4="$(mk_home)"; TMP_HOMES+=("$H4")
run_install "$H4" --copy >/dev/null 2>&1; rc4=$?
assert_eq "场景4 --copy 退出码为 0" "0" "$rc4"
t4="$H4/.zcode/skills/${SKILL_NAMES[0]}"
if [ -d "$t4" ] && [ ! -L "$t4" ]; then
  pass "场景4 --copy 模式安装出真实目录（非 symlink）"
else
  fail "场景4 --copy 模式未生效（${t4} 不是真实目录）"
fi

# =====================================================================
# 场景 5：依赖缺失只警告不中断（PATH 中无 git / python3；应用路径经测试接缝模拟缺失）
# =====================================================================
say ""
say "[场景5] 依赖缺失：警告但不中断安装"
H5="$(mk_home)"; TMP_HOMES+=("$H5")
FAKEBIN="$H5/fakebin"
mkdir -p "$FAKEBIN"
for tool in mkdir ln mv rm cp date readlink diff cmp cat ls dirname sed mktemp chmod; do
  src="$(command -v "$tool" 2>/dev/null)" && ln -s "$src" "$FAKEBIN/$tool"
done
FAKE_APP_A="/nonexistent-myskills-test/OpenCode.app/Contents/Resources/opencode-cli"
FAKE_APP_B="/nonexistent-myskills-test/package/node/current/bin/bl"
out5="$(env -i HOME="$H5" PATH="$FAKEBIN" MYSKILLS_QUOTA_APP_PATHS="$FAKE_APP_A:$FAKE_APP_B" /bin/bash "$INSTALL_SH" 2>&1)"; rc5=$?
assert_eq "场景5 缺 git/python3/应用路径时退出码仍为 0" "0" "$rc5"

# 只认「[警告] [依赖]」前缀的行，避免裸匹配 git/python3 字样造成假阳性
dep_warns="$(printf '%s\n' "$out5" | grep -F '[警告] [依赖]' || true)"
if [ -n "$dep_warns" ]; then
  pass "场景5 缺失依赖以 [警告] [依赖] 前缀输出"
else
  fail "场景5 输出中没有 [警告] [依赖] 前缀的依赖警告行"
fi
if printf '%s\n' "$dep_warns" | grep -qF 'git 未找到'; then
  pass "场景5 依赖警告包含 git 缺失"
else
  fail "场景5 依赖警告未提示 git 缺失"
fi
if printf '%s\n' "$dep_warns" | grep -qF 'python3 未找到'; then
  pass "场景5 依赖警告包含 python3 缺失"
else
  fail "场景5 依赖警告未提示 python3 缺失"
fi
if printf '%s\n' "$dep_warns" | grep -qF "$FAKE_APP_A"; then
  pass "场景5 依赖警告包含应用路径缺失：opencode-cli（${FAKE_APP_A}）"
else
  fail "场景5 依赖警告未提示应用路径缺失：opencode-cli"
fi
if printf '%s\n' "$dep_warns" | grep -qF "$FAKE_APP_B"; then
  pass "场景5 依赖警告包含应用路径缺失：bl（${FAKE_APP_B}）"
else
  fail "场景5 依赖警告未提示应用路径缺失：bl"
fi
t5="$H5/.zcode/skills/${SKILL_NAMES[0]}"
[ -L "$t5" ] && pass "场景5 依赖缺失不影响安装结果（链接已建立）" \
  || fail "场景5 依赖缺失时安装未完成"

# =====================================================================
say ""
say "结果：通过 ${PASS_COUNT}，失败 ${FAIL_COUNT}"
[ "$FAIL_COUNT" -eq 0 ] || exit 1
exit 0

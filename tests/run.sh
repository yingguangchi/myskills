#!/usr/bin/env bash
# myskills 内容校验入口（bash，无框架）
# 用法：bash tests/run.sh
# 校验：全部技能目录含 SKILL.md 且 frontmatter 有 name/description；技能互引无死链；
#       存在 tests/test-install.sh 时追加安装行为端到端测试（临时 HOME 沙箱）。
# 退出码：0 全部通过；1 有失败。

set -u

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

FAILURES=0
CHECKED_TOTAL=0
SCANNED_FILES=0
SKILL_NAMES=""

say() { printf '%s\n' "$*"; }

fail() {
  printf 'FAIL  %s\n' "$*"
  FAILURES=$((FAILURES + 1))
}

# 基础设施 / 文档 / 编排快照目录，不是技能目录
is_infra_dir() {
  case "$1" in
    .*|docs|tests|agents|config|node_modules) return 0 ;;
    *) return 1 ;;
  esac
}

# 提取首个 --- 块；要求首行是 --- 且存在结束 ---
frontmatter_of() {
  awk '
    NR == 1 {
      if ($0 !~ /^---[[:space:]]*$/) exit 1
      next
    }
    /^---[[:space:]]*$/ { closed = 1; exit 0 }
    { print }
    END { if (!closed) exit 1 }
  ' "$1"
}

# 从 frontmatter 文本中读取单行字段值
fm_field() {
  printf '%s\n' "$1" | awk -v key="$2" '
    index($0, key ":") == 1 {
      v = substr($0, length(key) + 2)
      sub(/^[ \t]+/, "", v)
      sub(/[ \t\r]+$/, "", v)
      print v
      exit
    }'
}

# 用 PyYAML 校验 frontmatter 块；失败时输出错误并返回非 0
validate_frontmatter_yaml() {
  printf '%s\n' "$1" | python3 -c '
import sys
import yaml

try:
    data = yaml.safe_load(sys.stdin.read())
except Exception as exc:
    print(exc, file=sys.stderr)
    sys.exit(1)
if not isinstance(data, dict):
    print("frontmatter 不是 YAML 映射", file=sys.stderr)
    sys.exit(1)
' 2>&1
}

say "== myskills 内容校验 =="

# ---------- 1. 技能目录与 frontmatter ----------
say ""
say "[1/2] 技能目录与 YAML frontmatter"

# PyYAML 可用时附加校验 frontmatter 的 YAML 语法；不可用时跳过并提示
HAS_PYYAML=0
if command -v python3 >/dev/null 2>&1 && python3 -c 'import yaml' >/dev/null 2>&1; then
  HAS_PYYAML=1
  say "  YAML 附加校验：PyYAML 可用，启用"
else
  say "  提示：未检测到 python3 或 PyYAML，跳过 YAML 附加校验（仅做行级 name/description 检查）"
fi

for dir_path in "$REPO_ROOT"/*/; do
  [ -d "$dir_path" ] || continue
  dir="$(basename "$dir_path")"
  if is_infra_dir "$dir"; then
    continue
  fi
  SKILL_NAMES="$SKILL_NAMES $dir"

  md="$dir_path/SKILL.md"
  rel="$dir/SKILL.md"
  if [ ! -f "$md" ]; then
    fail "$dir/ 缺少 SKILL.md"
    continue
  fi

  if ! fm="$(frontmatter_of "$md")"; then
    fail "$rel 缺少合法 YAML frontmatter（首行 ---，并以 --- 结束）"
    continue
  fi

  name="$(fm_field "$fm" name)"
  name="$(printf '%s' "$name" | sed "s/^[\"']//; s/[\"']$//")"
  desc="$(fm_field "$fm" description)"
  desc="$(printf '%s' "$desc" | sed "s/^[\"']//; s/[\"']$//")"

  skill_ok=1
  if [ -z "$name" ]; then
    fail "$rel frontmatter 缺少 name"
    skill_ok=0
  elif [ "$name" != "$dir" ]; then
    fail "$rel frontmatter name=\"$name\" 与目录名 \"$dir\" 不一致"
    skill_ok=0
  fi
  if [ -z "$desc" ]; then
    fail "$rel frontmatter 缺少 description"
    skill_ok=0
  fi
  if [ "$HAS_PYYAML" -eq 1 ]; then
    if ! yaml_err="$(validate_frontmatter_yaml "$fm")"; then
      yaml_msg="$(printf '%s' "$yaml_err" | tr '\n' ' ' | sed 's/[[:space:]]*$//')"
      fail "$rel frontmatter 不是合法 YAML：$yaml_msg"
      skill_ok=0
    fi
  fi
  if [ "$skill_ok" -eq 1 ]; then
    say "OK    $dir (name=$name)"
  fi
done

SKILL_NAMES="${SKILL_NAMES# }"
if [ -z "$SKILL_NAMES" ]; then
  fail "未发现任何技能目录"
fi

# ---------- 2. 技能互引检查 ----------
say ""
say "[2/2] 技能互引无死链"
say "  规则：校验本仓技能名，以及形如 *-workflow / *-setup / *-init / *-toolkit 的引用；"
say "        外部工具、命令命名空间（如 /opsx:*）、文件路径与 URL 不视为技能引用。"
say "  扫描范围：技能目录内全部 .md 文件（含 assets/、references/ 等子目录）。"

for dir in $SKILL_NAMES; do
  [ -d "$REPO_ROOT/$dir" ] || continue
  while IFS= read -r md; do
    [ -n "$md" ] || continue
    rel="${md#$REPO_ROOT/}"
    SCANNED_FILES=$((SCANNED_FILES + 1))
    case "$md" in
      */SKILL.md) is_skill=1 ;;
      *) is_skill=0 ;;
    esac

    ref_output="$(awk -v reg="$SKILL_NAMES" -v rel="$rel" -v is_skill="$is_skill" '
      BEGIN {
        n = split(reg, names, " ")
        for (i = 1; i <= n; i++) {
          if (names[i] != "") exists[names[i]] = 1
        }
        shape = "^[a-z][a-z0-9]*(-[a-z0-9]+)*-(workflow|setup|init|toolkit)$"
        printed_header = 0
      }
      # 仅对 SKILL.md 跳过 frontmatter（其中 name 是本技能自身声明，不算互引）
      is_skill && NR == 1 && /^---[[:space:]]*$/ { infm = 1; next }
      is_skill && infm && /^---[[:space:]]*$/ { infm = 0; next }
      is_skill && infm { next }
      {
        line = $0
        # 去掉 URL，避免把链接里的路径片段当成技能名
        gsub(/https?:\/\/[^ )>]+/, "", line)
        m = split(line, toks, "[^A-Za-z0-9_-]+")
        for (i = 1; i <= m; i++) {
          t = toks[i]
          if (t == "") continue
          if (!(t in exists) && t !~ shape) continue
          if (t in seen) continue
          seen[t] = 1
          if (!printed_header) {
            printf "  -- %s\n", rel
            printed_header = 1
          }
          if (t in exists) {
            printf "  OK    %s:%d  %s -> %s/\n", rel, NR, t, t
          } else {
            printf "  DEAD  %s:%d  %s (目录不存在)\n", rel, NR, t
          }
        }
      }
    ' "$md")"

    if [ -n "$ref_output" ]; then
      printf '%s\n' "$ref_output"
      ok_n="$(printf '%s\n' "$ref_output" | grep -c '^  OK    ' || true)"
      dead_n="$(printf '%s\n' "$ref_output" | grep -c '^  DEAD  ' || true)"
      CHECKED_TOTAL=$((CHECKED_TOTAL + ok_n + dead_n))
      if [ "$dead_n" -gt 0 ]; then
        FAILURES=$((FAILURES + dead_n))
      fi
    fi
  done < <(find "$REPO_ROOT/$dir" -type f -name '*.md' | sort)
done

# ---------- 3. 安装行为端到端测试 ----------
if [ -f "$SCRIPT_DIR/test-install.sh" ]; then
  say ""
  say "[3/3] 安装行为端到端测试（tests/test-install.sh，临时 HOME 沙箱）"
  if bash "$SCRIPT_DIR/test-install.sh"; then
    say "OK    安装行为测试全部通过"
  else
    fail "安装行为测试未通过（详见上方输出）"
  fi
fi

say ""
if [ "$FAILURES" -eq 0 ]; then
  say "通过：技能 frontmatter 全部齐全；扫描 $SCANNED_FILES 个 .md 文件，检查技能互引 $CHECKED_TOTAL 条全部可解析（无死链）。"
  exit 0
else
  say "失败：共 $FAILURES 项未通过（扫描 $SCANNED_FILES 个 .md 文件，检查技能引用 $CHECKED_TOTAL 条）。"
  exit 1
fi

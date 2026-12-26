#!/usr/bin/env bash
# myskills 安装脚本
#
# 用法：
#   ./install.sh            # 默认 symlink 模式（探测失败自动降级复制）
#   ./install.sh --copy     # 强制复制模式（等价于 MYSKILLS_FORCE_COPY=1）
#   ./install.sh --help     # 查看帮助
#
# 行为契约：
#   - 按下方集中式「目标→路径」映射表安装：仓库自有技能（含 SKILL.md 的顶层目录）
#     → 各 harness 技能根目录；agents/*.md → ZCode 角色目录；config/AGENTS.md → ZCode 全局规范；
#     config/scripts/quota-snapshot.py → ~/.config/opencode/scripts/quota-snapshot.py（额度脚本）。
#   - 清单 = 仓库目录本身（不另设 manifest）；绝不触碰目标目录里其他来源的内容。
#   - 技能/全局规范/额度脚本逐项 symlink；角色定义始终复制为真实文件并展开正文里的 ~/.zcode/ 为绝对路径
#     （ZCode 代理加载器只认真实文件：readdir 的 Dirent.isFile() 对 symlink 返回 false；Read 工具要求绝对路径）。
#   - 已有同名真实目录/文件先备份为 <名>.bak-<时间戳> 再替换；
#     被加载器扫描的目录（技能根、角色目录）内条目备份到扫描根外的兄弟目录 <root>-backups/，
#     单文件备份（全局 AGENTS.md、额度脚本）原地；
#     已是指向仓库的正确链接则跳过；重复执行幂等（不重复备份、不报错）。
#   - 装前依赖检测：git、python3、额度脚本写死的两个应用路径；缺失只警告不中断。
#   - symlink 支持探测：在目标目录建临时链接并验证可读；失败则整体降级复制并明确告知。
set -euo pipefail

# 仓库根推导：不依赖外部 dirname（受限 PATH 下可能缺失，cd "" 会静默停在 cwd）
_self="${BASH_SOURCE[0]}"
case "$_self" in
  */*) _script_dir="${_self%/*}" ;;
  *)   _script_dir="." ;;
esac
REPO_ROOT="$(cd "$_script_dir" && pwd)" || exit 1
[ -n "$REPO_ROOT" ] || { printf '%s\n' "[错误] 无法推导仓库根目录" >&2; exit 1; }

# ---------- 集中式「目标→路径」映射表（后续追加 harness 只改这里） ----------
# 技能安装目标根目录（仓库每个技能目录会分别链接/复制到这三处）
SKILL_TARGET_ROOTS=(
  "$HOME/.zcode/skills"
  "$HOME/.claude/skills"
  "$HOME/.agents/skills"
)
# 角色定义安装目标目录
AGENT_TARGET_DIR="$HOME/.zcode/agents"
# 全局编排规范安装目标文件
GLOBAL_AGENTS_MD_TARGET="$HOME/.zcode/AGENTS.md"
# 额度脚本安装目标（全局 AGENTS.md 的额度水位检查从该路径运行脚本）
QUOTA_SCRIPT_TARGET="$HOME/.config/opencode/scripts/quota-snapshot.py"

# ---------- 仓库侧来源 ----------
AGENT_SRC_DIR="$REPO_ROOT/agents"
GLOBAL_AGENTS_MD_SRC="$REPO_ROOT/config/AGENTS.md"
QUOTA_SCRIPT_SRC="$REPO_ROOT/config/scripts/quota-snapshot.py"

# 额度脚本依赖的两个外部 CLI：opencode-cli 与 bl（阿里百炼 npm 包的 bl 命令）。
# 仅用于装前检测：按 PATH / 标准安装位置 / $HOME 下的 nvm 动态探测，不写死本机绝对路径。
find_quota_cli() { # <opencode-cli|bl>；找到输出路径并返回 0
  case "$1" in
    opencode-cli)
      if command -v opencode-cli >/dev/null 2>&1; then
        command -v opencode-cli; return 0
      fi
      if [ -x "/Applications/OpenCode.app/Contents/Resources/opencode-cli" ]; then
        printf '%s
' "/Applications/OpenCode.app/Contents/Resources/opencode-cli"; return 0
      fi
      ;;
    bl)
      if command -v bl >/dev/null 2>&1; then
        command -v bl; return 0
      fi
      local candidate
      for candidate in "$HOME"/.nvm/versions/node/*/bin/bl "$HOME"/.local/bin/bl /opt/homebrew/bin/bl /usr/local/bin/bl; do
        if [ -x "$candidate" ]; then printf '%s
' "$candidate"; return 0; fi
      done
      ;;
  esac
  return 1
}

# 仓库根部的基础设施/文档目录，不算技能
is_infra_name() {
  case "$1" in
    .*|docs|tests|agents|config|node_modules) return 0 ;;
    *) return 1 ;;
  esac
}

say()  { printf '%s\n' "$*"; }
warn() { printf '%s\n' "[警告] $*" >&2; }
die()  { printf '%s\n' "[错误] $*" >&2; exit 1; }

usage() {
  cat <<'EOF'
用法：./install.sh [--copy]
  （无参数）   symlink 模式安装；目标目录不支持 symlink 时自动整体降级为复制
  --copy       强制复制模式（等价于环境变量 MYSKILLS_FORCE_COPY=1）
  -h, --help   显示本帮助
注意：角色定义（~/.zcode/agents/）无论何种模式都安装为真实文件，并把 ~ 路径展开为绝对路径。
EOF
}

# ---------- 装前依赖检测（缺失只警告，不中断） ----------
check_dependencies() {
  local missing=() p
  command -v git >/dev/null 2>&1 || missing+=("git 未找到 —— 技能同步（git 提交/推送）将不可用")
  command -v python3 >/dev/null 2>&1 || missing+=("python3 未找到 —— 额度脚本 config/scripts/quota-snapshot.py 无法运行")
  if [ -n "${MYSKILLS_QUOTA_APP_PATHS:-}" ]; then
    # 测试接缝：冒号分隔的候选路径列表（用于模拟路径缺失）
    local _old_ifs="$IFS"
    IFS=':'
    read -r -a QUOTA_APP_PATHS <<< "$MYSKILLS_QUOTA_APP_PATHS"
    IFS="$_old_ifs"
    for p in ${QUOTA_APP_PATHS[@]+"${QUOTA_APP_PATHS[@]}"}; do
      [ -x "$p" ] || missing+=("额度脚本依赖的应用路径不存在：$p —— 对应额度池查询将不可用")
    done
  else
    find_quota_cli opencode-cli >/dev/null 2>&1 || missing+=("opencode-cli 未找到 —— 对应额度池查询将不可用")
    find_quota_cli bl >/dev/null 2>&1 || missing+=("bl 未找到 —— 阿里 Token Plan 额度查询将不可用（npm i -g bailian-cli）")
  fi
  if [ "${#missing[@]}" -gt 0 ]; then
    local m
    for m in ${missing[@]+"${missing[@]}"}; do warn "[依赖] ${m}（不中断安装）"; done
  else
    say "[依赖] 检测通过：git、python3、额度脚本应用路径均可用"
  fi
}

# ---------- symlink 支持探测：在目标目录建临时链接并验证可读 ----------
probe_symlink_support() { # <dir>
  local dir="$1" probe="$1/.myskills-symlink-probe.$$"
  ln -s "$REPO_ROOT" "$probe" 2>/dev/null || return 1
  if [ -d "$probe" ] && [ -r "$probe" ]; then
    rm -f "$probe"
    return 0
  fi
  rm -f "$probe"
  return 1
}

# ---------- 安装统计 ----------
LINKED=0
COPIED=0
SKIPPED=0
BACKED_UP=0
TS="$(date +%Y%m%d-%H%M%S)"

# 备份落点：技能根/角色目录是被加载器扫描的目录，其中的条目备份必须挪到扫描根之外的
# 兄弟目录（<root>-backups），否则 .bak 目录会被当成技能/角色加载（同名遮蔽真身）。
# 单文件备份（全局 AGENTS.md、额度脚本）不在扫描根内，继续原地备份。
backup_dir_for() { # <target> -> 输出备份应落入的目录
  local parent="${1%/*}"
  local root
  for root in ${SKILL_TARGET_ROOTS[@]+"${SKILL_TARGET_ROOTS[@]}"}; do
    if [ "$parent" = "$root" ]; then printf '%s' "${root}-backups"; return 0; fi
  done
  if [ "$parent" = "$AGENT_TARGET_DIR" ]; then
    printf '%s' "${AGENT_TARGET_DIR}-backups"; return 0
  fi
  printf '%s' "$parent"
}

do_backup() { # <target>；备份名保持 <名>.bak-<时间戳>，同秒冲突加 -N 后缀
  local bdir name base p n
  bdir="$(backup_dir_for "$1")"
  name="${1##*/}"
  [ -d "$bdir" ] || mkdir -p "$bdir"
  base="$bdir/$name.bak-$TS"
  p="$base"
  n=1
  while [ -e "$p" ] || [ -L "$p" ]; do
    p="$base-$n"; n=$((n + 1))
  done
  mv "$1" "$p"
  BACKED_UP=$((BACKED_UP + 1))
  say "  备份：$1 -> $p"
}

same_content() { # <src> <target>；忽略 .DS_Store 等杂散文件，避免复制模式反复备份重拷
  if [ -d "$1" ]; then
    diff -rq -x .DS_Store "$1" "$2" >/dev/null 2>&1
  else
    cmp -s "$1" "$2"
  fi
}

copy_item() { # <src> <target>
  if [ -d "$1" ]; then
    cp -R "$1" "$2"
  else
    cp "$1" "$2"
  fi
}

# ---------- 角色定义安装：始终复制 + 展开 ~ 路径 ----------
# ZCode 代理加载器按 readdir 的 Dirent.isFile() 过滤，symlink 返回 false → 链接会让代理全部消失，
# 因此角色无论 link/copy 模式都必须落成真实文件。仓库源文件用 ~/.zcode/... 保持跨设备可移植，
# 而 Read 工具要求绝对路径，安装时统一展开为 $HOME。
install_agent_file() { # <src> <target>
  local src="$1" target="$2" tmp
  tmp="$(mktemp "${TMPDIR:-/tmp}/myskills-agent.XXXXXX")" || die "无法创建临时文件（角色路径展开）"
  sed "s|~/.zcode/|$HOME/.zcode/|g" "$src" > "$tmp"
  chmod 644 "$tmp"
  install_item "$tmp" "$target" "copy"
  rm -f "$tmp"
}

# ---------- 单条目安装（幂等核心） ----------
install_item() { # <src> <target> <mode: link|copy>
  local src="$1" target="$2" mode="$3"
  local parent="${target%/*}"
  [ -d "$parent" ] || mkdir -p "$parent"

  if [ "$mode" = "link" ]; then
    if [ -L "$target" ]; then
      if [ "$(readlink "$target")" = "$src" ]; then
        SKIPPED=$((SKIPPED + 1)); return 0   # 已是正确链接，跳过（幂等）
      fi
      do_backup "$target"                    # 指向别处的链接也先备份再替换
      ln -s "$src" "$target"
      LINKED=$((LINKED + 1)); return 0
    fi
    if [ -e "$target" ]; then
      do_backup "$target"                     # 同名真实目录/文件：先备份再替换
    fi
    ln -s "$src" "$target"
    LINKED=$((LINKED + 1))
  else
    if [ -L "$target" ]; then
      if [ "$(readlink "$target")" = "$src" ]; then
        rm "$target"                          # 本脚本此前建的链接，内容在仓库，无需备份
      else
        do_backup "$target"
      fi
      copy_item "$src" "$target"
      COPIED=$((COPIED + 1)); return 0
    fi
    if [ -e "$target" ]; then
      if same_content "$src" "$target"; then
        SKIPPED=$((SKIPPED + 1)); return 0    # 内容一致，跳过（复制模式幂等）
      fi
      do_backup "$target"
    fi
    copy_item "$src" "$target"
    COPIED=$((COPIED + 1))
  fi
}

# ---------- 主流程 ----------
main() {
  local arg mode=""
  for arg in "$@"; do
    case "$arg" in
      --copy) mode="copy" ;;
      -h|--help) usage; exit 0 ;;
      *) usage >&2; die "未知参数：$arg" ;;
    esac
  done
  [ -n "${MYSKILLS_FORCE_COPY:-}" ] && mode="copy"

  say "== myskills 安装 =="
  say "仓库：$REPO_ROOT"
  say "目标 HOME：$HOME"

  [ -f "$GLOBAL_AGENTS_MD_SRC" ] || die "未找到 ${GLOBAL_AGENTS_MD_SRC}，请在仓库根目录运行本脚本"
  [ -d "$AGENT_SRC_DIR" ] || die "未找到 ${AGENT_SRC_DIR}，请在仓库根目录运行本脚本"

  check_dependencies

  # 收集清单：仓库自有技能目录（含 SKILL.md 的顶层目录，排除基础设施目录）
  local skill_names=() d name
  for d in "$REPO_ROOT"/*/; do
    [ -d "$d" ] || continue
    name="${d%/}"; name="${name##*/}"
    is_infra_name "$name" && continue
    [ -f "$REPO_ROOT/$name/SKILL.md" ] && skill_names+=("$name")
  done
  local agent_files=() f
  for f in "$AGENT_SRC_DIR"/*.md; do
    [ -f "$f" ] && agent_files+=("${f##*/}")
  done
  say "[清单] 技能 ${#skill_names[@]} 个，角色定义 ${#agent_files[@]} 个，全局规范 1 份"

  # 准备目标父目录并决定安装模式
  local root
  for root in ${SKILL_TARGET_ROOTS[@]+"${SKILL_TARGET_ROOTS[@]}"}; do mkdir -p "$root"; done
  mkdir -p "$AGENT_TARGET_DIR"
  mkdir -p "${GLOBAL_AGENTS_MD_TARGET%/*}"
  mkdir -p "${QUOTA_SCRIPT_TARGET%/*}"

  if [ "$mode" = "copy" ]; then
    say "[模式] 复制模式（强制降级：内容复制进目标目录，本地编辑不会落回仓库）"
  else
    mode="link"
    local probe_failed=""
    for root in ${SKILL_TARGET_ROOTS[@]+"${SKILL_TARGET_ROOTS[@]}"} "${GLOBAL_AGENTS_MD_TARGET%/*}" "${QUOTA_SCRIPT_TARGET%/*}"; do
      probe_symlink_support "$root" || probe_failed="$probe_failed $root"
    done
    if [ -n "$probe_failed" ]; then
      mode="copy"
      warn "以下目标目录不支持 symlink：$probe_failed"
      warn "整体降级为复制模式安装：功能可用，但在 harness 目录里的本地编辑不会落回仓库，请改仓库后重跑 ./install.sh"
    else
      say "[模式] symlink 模式（探测通过；在 harness 目录编辑技能将直接落仓库）"
    fi
  fi

  # 技能 → 各技能根目录
  for root in ${SKILL_TARGET_ROOTS[@]+"${SKILL_TARGET_ROOTS[@]}"}; do
    say "[技能] -> $root"
    for name in ${skill_names[@]+"${skill_names[@]}"}; do
      install_item "$REPO_ROOT/$name" "$root/$name" "$mode"
    done
  done

  # 角色定义 → ZCode 角色目录（始终真实文件 + ~ 展开，原因见 install_agent_file）
  say "[角色] -> ${AGENT_TARGET_DIR}（始终复制并展开 ~ 为绝对路径）"
  for f in ${agent_files[@]+"${agent_files[@]}"}; do
    install_agent_file "$AGENT_SRC_DIR/$f" "$AGENT_TARGET_DIR/$f"
  done

  # 全局规范 → ZCode 全局 AGENTS.md（已有真实文件会在 install_item 里先备份）
  say "[全局规范] -> $GLOBAL_AGENTS_MD_TARGET"
  install_item "$GLOBAL_AGENTS_MD_SRC" "$GLOBAL_AGENTS_MD_TARGET" "$mode"

  # 额度脚本 → ~/.config/opencode/scripts/（全局 AGENTS.md 的额度水位检查依赖该路径）
  if [ -f "$QUOTA_SCRIPT_SRC" ]; then
    say "[额度脚本] -> $QUOTA_SCRIPT_TARGET"
    install_item "$QUOTA_SCRIPT_SRC" "$QUOTA_SCRIPT_TARGET" "$mode"
  else
    warn "[额度脚本] 仓库缺少 ${QUOTA_SCRIPT_SRC}，跳过安装（额度水位检查将不可用）"
  fi

  say ""
  say "== 安装完成（模式：${mode}；新建链接 ${LINKED}，复制 ${COPIED}，跳过 ${SKIPPED}，备份 ${BACKED_UP}）=="
  if [ "$BACKED_UP" -gt 0 ]; then
    say "提示：原有内容已备份为 <名>.bak-${TS}* ；技能/角色备份位于各扫描根的 -backups 兄弟目录，单文件备份在原位置，确认无误后可自行清理"
  fi
}

main "$@"

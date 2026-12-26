# myskills — AI 开发工作流包

不只是技能仓库：这是一整套 **AI 开发工作流包 = 技能（怎么做一件事）+ 派单角色定义（谁来做）+ 全局编排规范（怎么协作）**。任意设备 `git clone` + `./install.sh` 一条命令恢复完整工作流；技能目录全部 symlink 进仓库工作区，本地编辑即落仓，同步退化为 git 操作，永不漂移。

## 生命周期索引

按项目所处阶段选技能；入口元技能教 agent「响应前先查技能、宣告在用哪个技能、按链选技能」：

| 阶段 | 技能 | 干什么 |
|---|---|---|
| 入口 | `using-my-workflow` | 入口元技能：查技能规矩 + 生命周期链 + 编排规范入口 |
| 初始化 | `ai-project-init` | 想法/需求 → 可开工仓库：选型→骨架→规矩机械化→memory-bank→CI，五阶段带验收判据 + 可选阶段⑥（上线后持续维护） |
| 原型 | `hi-fi-prototype-workflow` | 需求澄清六步 →《原型需求基线》九节 → 可离线打开的单文件 HTML 评审原型 + 自动走查 |
| 开发 | `general-project-workflow` | 全栈项目 0→1 六阶段：定位→原型→技术方案→测试→开发审查→文档 |
| 开发（小程序） | `miniprogram-workflow` | 继承通用阶段，新增云开发环境配置，整合 CloudBase 官方技能（认证/数据库/AI） |
| 规范管理 | `openspec-cn` | OpenSpec-cn 中文规范：proposal→specs→design→tasks→implement |
| 维护 | `ai-maintenance-toolkit` | 上线后持续维护工具箱，子技能按需选装：`no-mistakes-setup`（推送前独立验收，强烈推荐）、`backpass-setup`（记忆复盘，可选）、`vision-setup`（愿景挖掘，暂不推荐） |
| 同步 | `auto-sync-skills-to-github` | git 同步薄封装：推 = status/add/commit/push，拉 = pull + 重跑安装 |

链条：`ai-project-init` → `hi-fi-prototype-workflow` → `general-project-workflow` / `miniprogram-workflow`（技术方案阶段调 `openspec-cn`）→ 上线后 `ai-maintenance-toolkit`。已有仓库从 `ai-project-init` 阶段③（补协作层）进入，不重做初始化。

## agents/ 与 config/

| 目录 | 内容 | 安装到 |
|---|---|---|
| `agents/` | 15 个派单角色定义快照：主力 `explorer`（只读探索）、`slice-worker`（切片执行）、`frontend-worker`（前端执行）、`qa-fixer`（排错修复）、`reviewer`（审查）、`expert-solver`（疑难攻坚）；除 expert-solver 外各按其类型配变体（explorer-fallback/-fallback-2、slice-worker-night/-escalation、frontend-worker-night/-fallback、qa-fixer-fallback、reviewer-fallback/-cross） | `~/.zcode/agents/` |
| `config/` | 全局编排规范 `AGENTS.md` 快照（主控调度、Task Brief 六项、路由改派、额度水位、Handoff Gate）+ `scripts/quota-snapshot.py` 额度水位脚本（无密钥，密钥运行时从 harness 鉴权导出） | `AGENTS.md` → `~/.zcode/AGENTS.md`；`scripts/quota-snapshot.py` → `~/.config/opencode/scripts/quota-snapshot.py`。均安装前先备份现有文件、幂等，与其他项同一套 symlink/降级逻辑——全局规范的额度水位检查依赖该脚本路径 |

## 安装

```bash
git clone <本仓库地址> && cd myskills
./install.sh
```

安装脚本按内置「目标 → 路径」映射表逐项安装，行为契约：

- **symlink 优先**：仓库自有技能链接到三个技能根目录（ZCode `~/.zcode/skills/`、Claude `~/.claude/skills/`、共享 `~/.agents/skills/`），全局规范安装到 `~/.zcode/AGENTS.md`。**角色定义例外：始终复制为真实文件**到 `~/.zcode/agents/`，并在安装时把正文里的 `~/.zcode/` 展开为绝对路径——ZCode 代理加载器只认真实文件（symlink 会让代理全部消失），且 Read 工具要求绝对路径。改角色定义要改仓库 `agents/` 再重跑安装。
- **只管仓库自有内容**：仓库目录即清单，其他来源的技能（Matt Pocock 套件、bailian 等）绝不触碰。
- **备份再替换**：目标位置已有同名真实目录/文件时，先备份为 `<名>.bak-<时间戳>` 再替换，本地未进仓的改动不丢。技能/角色目录的备份一律放到扫描根之外的 `-backups` 兄弟目录（如 `~/.zcode/skills-backups/`、`~/.zcode/agents-backups/`），避免加载器把 `.bak` 目录误当技能发现；单文件备份（`~/.zcode/AGENTS.md`、`quota-snapshot.py`）仍在原位置。
- **幂等**：重复跑只刷新链接，不重复备份、不报错，可随时重跑恢复一致状态。
- **依赖检测**：装前检测 git、python3、额度脚本依赖的两个本机应用路径；缺依赖警告不中断。密钥不在安装检测范围——由额度脚本运行时从 harness 鉴权导出，未登录时脚本自身会提示。
- **降级复制**：探测到目标文件系统不支持 symlink 时，自动整体降级为复制安装并明确告知。注意探测只能覆盖文件系统层，验证不了 harness 加载器是否识别 symlink——若加载器不认，用 `./install.sh --copy`（或 `MYSKILLS_FORCE_COPY=1 ./install.sh`）强制复制安装。

## 同步

symlink 之下没有「同步」这个独立动作——在任意 harness 技能目录里编辑，改动直接落在仓库工作区：

- **推**：仓库内 `git status` → `git add` → `git commit` → `git push`（`auto-sync-skills-to-github` 技能提供引导薄封装）。
- **拉**：`git pull` + 重跑 `./install.sh`（幂等刷新，新增的技能/角色随之就位）。

## 测试

```bash
bash tests/run.sh           # 内容校验：全部技能 frontmatter（name/description）合法、技能互引无死链
bash tests/test-install.sh  # 安装行为端到端：临时 HOME 沙箱内断言链接/备份/幂等/降级/非仓库内容未触碰
```

## 仓库布局

技能目录根部平铺（兼容各加载器与既有 clone 用法）；`agents/`、`config/`、`docs/`、`tests/`、`install.sh` 为工作流包模块。设计依据见 `docs/specs/2026-12-24-workflow-pack-restructure.md`。

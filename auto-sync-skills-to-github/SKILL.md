---
name: auto-sync-skills-to-github
description: git 同步薄封装。推 = 在 myskills 仓库内 git status/add/commit/push，拉 = git pull + 重跑 ./install.sh 幂等刷新；symlink 安装下在任意 harness 目录编辑技能即直接落仓库工作区，复制降级模式下本地改动需手动拷回仓库再提交；同步源始终是仓库本身，任意设备通用。
---

# 同步技能（git 薄封装）

**定位**：myskills 仓库本身就是技能、角色定义与全局规范的唯一真源。`./install.sh` 安装后，各 harness 技能目录里的仓库自有技能都是指向仓库的 symlink，在 harness 目录编辑就等于在仓库工作区编辑。因此本技能不复制文件、不另建仓库、不含任何设备专属路径——同步就是在仓库里做 git 操作，任意设备通用。目录名保留 github 字样只为不破坏既有引用；实际同步目标是仓库已配置的 git 远程，与托管平台无关。

## 前提

- 本机已 clone myskills 仓库（路径任意），并至少跑过一次 `./install.sh`。
- **symlink 模式（默认）**：在任意 harness 技能目录里编辑技能，改动直接落在仓库工作区，天然进入 git，没有独立的「复制同步」步骤。
- **复制降级模式**（`./install.sh --copy`，或 symlink 探测失败时自动整体降级，安装输出会明确告知）：harness 目录里是副本，本地编辑不会落回仓库。提交前需手动把改动的文件拷回仓库对应目录，再重跑 `./install.sh` 刷新本地副本；更稳妥的做法是只改仓库内的文件，改完同样重跑 `./install.sh` 刷新。
- 远程推拉使用 git 自身的鉴权（SSH key 或 HTTPS 凭据），属 git 通用配置，不在本技能范围内。

## 推流程（本地改动 → 远程）

全部命令在仓库根目录执行：

```bash
cd <myskills 仓库路径>
git status          # symlink 模式下，任何 harness 目录里的编辑都会出现在这里
git add <路径>       # 按需添加；确认全部改动都要提交时才用 git add -A
git commit -m "<type>(<技能或模块名>): <一句话>"
git push
```

**提交信息约定**：`type(scope): subject`，type 取 `feat` / `fix` / `docs` / `refactor` / `test` / `chore`，scope 用技能目录名或模块名。示例：

- `feat(auto-sync-skills-to-github): 重写为 git 同步薄封装`
- `fix(install): 复制模式幂等跳过不再重复备份`
- `docs(readme): 更新同步节`

## 拉流程（远程更新 → 本地）

```bash
cd <myskills 仓库路径>
git pull
./install.sh        # 幂等刷新：新增的技能/角色/规范自动就位，已正确的链接跳过，不重复备份
```

`git pull` 遇冲突按 git 标准流程解决（修改后 `git add` + `git commit`，或 `git pull --rebase`），解决完跑一遍 `bash tests/run.sh` 确认内容校验全绿再推送。

## Agent 执行指引（用户说「同步技能」时）

1. **定位仓库**：symlink 模式下解析任一已安装技能链接的真实路径即得仓库位置，例如 `readlink ~/.zcode/skills/using-my-workflow`（install.sh 的映射目标之一，输出路径的上级目录即仓库根）。复制模式下解析不到链接时向用户询问仓库路径，不要猜。
2. **确认方向**：默认推（本地改动上远程）；用户提到「拉取 / 更新 / 新设备」则走拉流程。
3. **推**：`git status` 向用户展示改动 → 按约定写提交信息 add/commit → `git push`，回报提交哈希与推送结果。
4. **拉**：`git pull` → `./install.sh` → 回报安装摘要（新建链接/复制/跳过/备份数量）。
5. **无变更**时直接回报「没有变更，跳过同步」，不制造空提交。

## 红线（杜绝旧实现的错误）

- 不在任何 harness 技能目录里另建或初始化 git 仓库——唯一同步源是 myskills 仓库本身。
- 不做 harness 目录之间的文件复制来「同步」——symlink 下它们本就是同一份文件。
- 不写死账号名、设备专属绝对路径或远程地址——远程信息一律读仓库现有 git 配置（`git remote -v`）。
- 不承诺任何「每次启动自动同步」——本技能只在用户或 agent 主动调用时执行。

## 相关技能

- `using-my-workflow`：入口元技能；本技能是其生命周期链中的「同步」环节。
- `ai-maintenance-toolkit`：上线后维护工具箱，涉及推送前验收时配合使用。

---
name: using-my-workflow
description: "入口元技能——新会话响应任何请求（含澄清提问）前先查技能是否适用，命中即加载并宣告「Using [skill] to…」，按生命周期技能链（初始化→原型→开发→规范管理→维护）选对技能，编排与派单遵循全局编排规范。"
---

# 使用我的工作流（入口元技能）

本技能是 myskills 工作流包的入口：教 agent 三条规矩——**响应前先查技能**、**宣告在用哪个技能**、**按生命周期链选对技能**，并指向全局编排规范与派单角色。

## 规矩一：响应前先查技能

在任何响应或行动（包括澄清提问、探索代码）之前，先过一遍可用技能列表：只要有技能可能适用——哪怕只有一成把握——就先加载它再回应。加载后发现不合适，可以不用，但必须先查。

查技能时尊重技能自身的调用标志：标记 `disable-model-invocation: true` 的技能（如 `ai-project-init`）只能由用户手动调用，模型不得自动加载执行，只可在回应中建议用户使用。

多个技能同时适用时的顺序：

1. **流程类技能优先**（决定怎么做）：本技能的生命周期链、调试/排错类流程。
2. **实现类技能其次**（指导执行）：具体开发、原型、规范管理技能。

## 规矩二：宣告在用哪个技能

命中技能后，先用一句话宣告，再开始干活：

> **Using [技能名] to [本次目的]**
> 例：Using hi-fi-prototype-workflow to 把这份需求澄清成可点击的评审原型。

技能带检查清单时，把清单项逐条立为待办再执行；技能正文与记忆冲突时，以加载到的当前版本为准（技能会演化，不要凭印象复述）。

优先级：用户显式指令（AGENTS.md、直接要求）＞ 技能内容 ＞ 默认行为。用户说「不要走某流程」时听用户的。

## 规矩三：按生命周期链选技能

先判断项目处在哪个阶段，再加载对应技能：

| 阶段 | 干什么 | 用哪个技能 |
|---|---|---|
| 入口 | 会话开始，确定查技能与选链规矩 | `using-my-workflow`（本技能） |
| 初始化 | 把想法/需求变成可开工仓库：选型→骨架→规矩机械化→memory-bank→CI | `ai-project-init` |
| 原型 | 需求澄清六步→《原型需求基线》九节→可离线打开的单文件 HTML 评审原型 | `hi-fi-prototype-workflow` |
| 开发 | 全栈项目从 0 到 1 的六阶段：定位→原型→技术方案→测试→开发审查→文档 | `general-project-workflow` |
| 开发（小程序） | 微信小程序 + CloudBase 云开发，整合官方认证/数据库/AI 技能 | `miniprogram-workflow` |
| 规范管理 | OpenSpec-cn 中文规范：proposal→specs→design→tasks→implement | `openspec-cn` |
| 维护 | 上线后持续维护：推送前独立验收、记忆复盘、愿景挖掘 | `ai-maintenance-toolkit` |

链条怎么串（文本显式互引，非目录分组）：

- `ai-project-init` 产出可开工仓库 → 需求不清或要做评审演示时进 `hi-fi-prototype-workflow` 出原型基线 → 进 `general-project-workflow`（小程序项目用 `miniprogram-workflow`，它继承前者的通用阶段）开发；两个开发流程的技术方案阶段都调 `openspec-cn` → 上线后由 `ai-maintenance-toolkit` 接管（它是 `ai-project-init` 的阶段⑥ 互补件）。
- `ai-maintenance-toolkit` 的三个子技能按需选装：`no-mistakes-setup`（强烈推荐）、`backpass-setup`（可选）、`vision-setup`（暂不推荐）。
- 已有仓库不重做初始化：从 `ai-project-init` 的阶段③（补协作层）进入。

## 编排规范与派单角色

技能管「一件事怎么做」，编排规范管「多个 agent 怎么协作」：

- **全局编排规范**：安装后位于 `~/.zcode/AGENTS.md`（仓库快照 `config/AGENTS.md`）。主控只做需求对齐、拆票、派发、终审；Task Brief 必含六项；标准闭环为调研→拷问对齐→规格拆票→人工卡点→并行派单→终审收口；含额度路由与 Handoff Gate。
- **派单角色定义**：安装后位于 `~/.zcode/agents/`（仓库快照 `agents/`，15 个角色）。主力：`explorer`（只读探索）、`slice-worker`（切片执行）、`frontend-worker`（前端执行）、`qa-fixer`（排错修复）、`reviewer`（审查）、`expert-solver`（疑难攻坚/骨架咨询）。除 `expert-solver` 无变体外，其余角色各按其类型配变体：explorer-fallback / explorer-fallback-2、slice-worker-night / slice-worker-escalation、frontend-worker-night / frontend-worker-fallback、qa-fixer-fallback、reviewer-fallback / reviewer-cross（关键变更二审），按额度水位路由。
- 被派发执行单票的 Subagent 跳过本技能：你的 Task Brief 与角色定义（如 `slice-worker`）就是全部规矩，按票执行即可。

## 红旗：出现这些念头就停下

| 念头 | 现实 |
|---|---|
| 「这只是个简单问题」 | 问题也是任务，先查技能 |
| 「我先了解下上下文」 | 查技能在澄清提问之前 |
| 「先探索下代码库」 | 技能会告诉你怎么探索，先查 |
| 「这个不用正式走技能」 | 只要技能存在，就用它 |
| 「我记得这个技能的内容」 | 技能会演化，加载当前版本 |
| 「技能太重了，杀鸡用牛刀」 | 简单事会变复杂，按链走 |
| 「先把这一件小事做了」 | 动手之前先查 |

## 仓库同步一句话

本包技能在三个技能根目录均为 symlink 指向仓库工作区：改了就是改了仓库，推 = 仓库内 `git commit` + `git push`，拉 = `git pull` + 重跑 `./install.sh`（幂等）。引导封装见 `auto-sync-skills-to-github`，完整说明见仓库 README。

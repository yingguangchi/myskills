---
name: ai-maintenance-toolkit
description: AI 项目上线后的持续维护工具包——推送前独立验收（no-mistakes）、记忆自动复盘（backpass）、愿景自动挖掘（vision）。与 ai-project-init 互补，覆盖「从可开工仓库到长期稳定维护」的全生命周期。
---

# AI 项目持续维护工具包

项目上线后，以下三个工具可作为持续维护的补充机制。按优先级排序：**no-mistakes**（强烈推荐）> **backpass**（可选）> **vision**（暂不推荐）。

## 工具定位

| 工具 | 解决什么问题 | 核心机制 | 引入成本 |
|---|---|---|---|
| **no-mistakes** | 大文件失控、热点文件高频改动、AI 自改测试凑通过 | `git push no-mistakes` 替代 `git push origin`——隔离 worktree + 跨模型对抗性 Review + 自动化校验流水线 | 低（一条 curl） |
| **backpass** | 说明文件无限膨胀、教训散落各处、progress.md 回写滞后 | 读历史 AI 会话 transcript，对 AGENTS.md 提议有原文证据支撑的修改（每条需至少两个独立会话证据） | 中（需 Node >= 22.5 + acpx） |
| **vision** | 从零起步的项目需要自动生成愿景文档 | 从仓库真实 PR/commit 历史里挖掘项目愿景，生成 VISION.md 或 STRATEGY.md 的 Vision 小节 | 低（npx skills add） |

## 与 ai-project-init 的关系

- **ai-project-init** 覆盖「从想法到可开工仓库」（阶段①～⑤）
- **ai-maintenance-toolkit** 覆盖「上线后的持续维护」（阶段⑥）
- 三个工具是阶段⑥ 的可选组件，不是必选项

## 子技能

| 子技能 | 用途 |
|---|---|
| `/vision-setup` | 从 PR 历史自动挖掘项目愿景（适合从零起步且无文档的项目） |
| `/backpass-setup` | 读历史会话自动提议 AGENTS.md 修改（防止说明文件膨胀） |
| `/no-mistakes-setup` | 推送前独立验收（隔离 worktree + 跨模型审查） |

## 引入顺序建议

1. **先引入 no-mistakes**：解决大文件失控和热点文件冲突，引入成本低
2. **可选引入 backpass**：解决说明文件膨胀和 progress.md 回写滞后
3. **暂不引入 vision**：重叠度高，仅在「完全从零起步且无文档」时考虑

## 坑提醒

- `no-mistakes`：不要用 `npm install no-mistakes`（那是另一个项目）
- `backpass`：不要搜 `backtrack`（那是 SAT 求解器）
- `vision`：不要搜 "VisionGuard"（那是计算机视觉项目）

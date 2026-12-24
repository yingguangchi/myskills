---
name: vision-setup
description: 愿景自动挖掘工具——从仓库真实 PR/commit 历史里挖掘项目愿景，生成 VISION.md 或 STRATEGY.md 的 Vision 小节。适合从零起步且无文档的项目。
---

# vision 愿景自动挖掘

## 解决什么问题

- **从零起步的项目需要自动生成愿景文档**
- **避免空泛美德**：每条原则必须引用真实 PR/commit

## 核心机制

- 输入：仓库的合并 PR 和提交历史
- 过程：自动挖证据 → 起草可测试的验收策略 → 用 8-12 个假设情境压力测试 → 交互式看板让你逐条裁决
- 输出：每条原则必须引用真实 PR/commit

## 安装与使用

```bash
# 安装（无需全局）
npx skills add kunchenguid/vision -g

# 在任意 harness 里运行
/vision

# 审阅看板
npx -y lavish-axi
```

## 与现有体系的关系

- **重叠度高**：你已有 AGENTS.md + memory-bank/workflow.md 作为北极星
- **产品口径 SSOT**：Docs/需求解读/ 已经是项目的愿景文档
- **仅在「完全从零起步且无文档」时考虑**

## 坑提醒

- **不要搜 "VisionGuard"**（那是计算机视觉项目：异常检测、PII 检测、安全帽检测等）
- 必须搜 `kunchenguid/vision`

## 项目信息

- 仓库：`kunchenguid/vision`（562 星，MIT，活跃维护）
- 功能：Agent Skill，从 PR 历史自动挖掘愿景

## 与 ai-project-init 的关系

- **ai-project-init** 覆盖「从想法到可开工仓库」（阶段①～⑤）
- **vision** 覆盖「上线后的愿景自动挖掘」（阶段⑥）
- 重叠度高，仅在「完全从零起步且无文档」时考虑

## 引入成本

**低**：npx skills add，无需全局安装。

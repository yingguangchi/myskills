---
name: backpass-setup
description: 记忆自动复盘工具——读历史 AI 会话 transcript，对 AGENTS.md / CLAUDE.md 提议有原文证据支撑的修改。解决说明文件无限膨胀、教训散落各处、progress.md 回写滞后。
---

# backpass 记忆自动复盘

## 解决什么问题

- **说明文件无限膨胀**：AGENTS.md 越写越长
- **教训散落各处**：workflow.md、progress.md、各节「踩坑与决定」
- **progress.md 回写滞后**：新会话不整读，台账更新不及时

## 核心机制

- 直接读取本地磁盘上 7 种 agent harness 的会话 transcript
- 每条 add/rewrite/remove 都必须有**至少两个不同会话**的证据
- 在 token 预算内做小幅有界修改
- 人来最终把关

## 安装与使用

```bash
# 安装
npm install -g backpass   # 或 npx backpass

# 要求：Node >= 22.5 且 PATH 上有 acpx（模型调用都走 acpx，自身无 API key）

# 每仓库初始化一次
backpass init

# 只分析不写（看提议）
backpass

# 逐条审阅后写入
backpass apply
```

## 与现有体系的关系

- **互补 archive.mjs**：archive 按时间归档（台账超过 7 天自动归档），backpass 按证据提议修改（防止说明文件膨胀）
- **互补 memory-bank 五件套**：memory-bank 是施工事实源，backpass 是自动复盘机制

## 坑提醒

- **不要用 `npm install backtrack`**（那是 2012 年的 SAT 求解器）
- **不要用 `@backtrack/*`**（那是 chrisblossom 的构建任务 runner）
- 必须用 `backpass`，不是 `backtrack`
- 要求 Node >= 22.5 且 PATH 上有 acpx

## 项目信息

- 仓库：`kunchenguid/backpass`（1,580 星，MIT，当天仍有提交）
- npm 包：`backpass`，最新 0.1.47
- 有完整 CI/release-please 工作流

## 与 ai-project-init 的关系

- **ai-project-init** 覆盖「从想法到可开工仓库」（阶段①～⑤）
- **backpass** 覆盖「上线后的记忆自动复盘」（阶段⑥）
- 两者互补，不重叠

## 引入成本

**中**：要求 Node >= 22.5 + acpx，需 PATH 配置。

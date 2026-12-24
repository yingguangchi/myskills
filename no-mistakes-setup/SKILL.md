---
name: no-mistakes-setup
description: 推送前独立验收工具——`git push no-mistakes` 替代 `git push origin`，隔离 worktree + 跨模型对抗性 Review + 自动化校验流水线。解决大文件失控、热点文件高频改动、AI 自改测试凑通过。
---

# no-mistakes 推送前独立验收

## 解决什么问题

- **大文件失控**：单文件超 1000 行无 lint 上限
- **热点文件高频改动**：多线程开发频繁冲突
- **AI 自改测试凑通过**：测试是对自己理解的复述

## 核心机制

- 本地 Git 代理把分支拉进**隔离 worktree**
- 跑「review → test → docs → lint → push → PR → CI」流水线
- **跨模型对抗性 Review**（独立模型在干净上下文里审查）
- 全部通过才转发到真实远端并开出干净 PR

## 安装与使用

```bash
# 安装（一条命令）
curl -fsSL https://raw.githubusercontent.com/kunchenguid/no-mistakes/main/docs/install.sh | sh

# 每仓库初始化一次
no-mistakes init

# 日常使用：替代 git push
git push no-mistakes <branch>

# 盯进度并对 findings 拍板
no-mistakes
```

## 支持的工具

Claude Code、Codex、Grok、OpenCode、Pi、Copilot、Antigravity（Cursor/Devin 经 acpx）。

## 与现有体系的关系

- **互补守卫流水线**：守卫查历史与全仓库（密钥扫描、受保护目录、ORM 模型镜像），no-mistakes 查单次推送的隔离审查
- **互补黑盒测试台**：黑盒测真实用户场景，no-mistakes 测代码架构与过度设计

## 坑提醒

- **不要用 `npm install no-mistakes`**（那是另一个项目：jongleberry 的，14 星）
- 必须用官方 install 脚本
- npm 上 `no-mistakes` 是另一个项目，装不到视频里那个

## 项目信息

- 仓库：`kunchenguid/no-mistakes`（9,451 星，MIT，活跃维护）
- 文档站：kunchenguid.github.io/no-mistakes
- 13 种语言 README 含简体中文

## 与 ai-project-init 的关系

- **ai-project-init** 覆盖「从想法到可开工仓库」（阶段①～⑤）
- **no-mistakes** 覆盖「上线后的推送前验收」（阶段⑥）
- 两者互补，不重叠

## 引入成本

**低**：一条 curl 安装，每仓库 `no-mistakes init` 一次。

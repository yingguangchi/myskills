# My Claude Code Skills

这个仓库存储我所有的Claude Code skills，通过自动同步工具维护。

## Skills列表

- openspec-cn: 技术方案规划工具（中文版）
- general-project-workflow: 通用项目开发流程
- miniprogram-workflow: 小程序专用开发流程（含腾讯云官方skills）
- project-workflow: 项目开发流程（旧版，已弃用）
- project-init: 项目规则文档生成（旧版，已被 ai-project-init 取代）
- ai-project-init: 项目初始化全链路框架——选型→仓库骨架→AGENTS 分层→memory-bank→CI，五阶段带验收判据，含 13 个模板资产（AGENTS/规则层/memory-bank/CI）
- hi-fi-prototype-workflow: 高保真评审原型工作流——需求基线九节→页面规划→可离线打开的单文件 HTML 评审原型（任务目录/演示条件/模拟时钟）+ 自动走查；与 ai-project-init 上下游协同
- auto-sync-skills-to-github: Skills自动同步工具

## 同步信息

- **同步方式**: SSH (无需token，更安全)
- **自动触发**: 每次Claude Code启动时
- **手动触发**: 对话中说"同步skills到GitHub"

## 技术栈

- Git
- GitHub SSH Key
- Claude Code Skills

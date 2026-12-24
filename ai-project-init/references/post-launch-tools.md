# 上线后的持续维护工具（可选组件）

项目上线后，以下三个工具可作为持续维护的补充机制。按优先级排序：no-mistakes（强烈推荐）> backpass（可选）> vision（暂不推荐）。

---

## 1. no-mistakes：推送前独立验收（强烈推荐）

**定位**：`git push no-mistakes` 替代 `git push origin`——AI 驱动的推送前校验网关。

**解决什么问题**：
- 大文件失控（单文件超 1000 行无 lint 上限）
- 热点文件高频改动（多线程开发频繁冲突）
- AI 自改测试凑通过（测试是对自己理解的复述）

**核心机制**：
- 本地 Git 代理把分支拉进隔离 worktree
- 跑「review → test → docs → lint → push → PR → CI」流水线
- 跨模型对抗性 Review（独立模型在干净上下文里审查）
- 全部通过才转发到真实远端并开出干净 PR

**安装与使用**：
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

**支持的工具**：Claude Code、Codex、Grok、OpenCode、Pi、Copilot、Antigravity（Cursor/Devin 经 acpx）。

**与现有体系的关系**：
- **互补守卫流水线**：守卫查历史与全仓库（密钥扫描、受保护目录、ORM 模型镜像），no-mistakes 查单次推送的隔离审查
- **互补黑盒测试台**：黑盒测真实用户场景，no-mistakes 测代码架构与过度设计

**坑提醒**：
- npm 上 `no-mistakes` 是另一个项目（jongleberry 的，14 星），装不到视频里那个
- 必须用官方 install 脚本，不要用 `npm install no-mistakes`

**项目信息**：
- 仓库：`kunchenguid/no-mistakes`（9,451 星，MIT，活跃维护）
- 文档站：kunchenguid.github.io/no-mistakes
- 13 种语言 README 含简体中文

---

## 2. backpass：记忆自动复盘（可选）

**定位**：「agent 记忆的梯度下降」——读历史 AI 会话 transcript，对 AGENTS.md / CLAUDE.md 提议有原文证据支撑的修改。

**解决什么问题**：
- 说明文件无限膨胀（AGENTS.md 越写越长）
- 教训散落各处（workflow.md、progress.md、各节「踩坑与决定」）
- progress.md 回写滞后（新会话不整读，台账更新不及时）

**核心机制**：
- 直接读取本地磁盘上 7 种 agent harness 的会话 transcript
- 每条 add/rewrite/remove 都必须有**至少两个不同会话**的证据
- 在 token 预算内做小幅有界修改
- 人来最终把关

**安装与使用**：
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

**与现有体系的关系**：
- **互补 archive.mjs**：archive 按时间归档（台账超过 7 天自动归档），backpass 按证据提议修改（防止说明文件膨胀）
- **互补 memory-bank 五件套**：memory-bank 是施工事实源，backpass 是自动复盘机制

**坑提醒**：
- npm 上 `backtrack` 是 2012 年的 SAT 求解器，与视频无关
- `@backtrack/*` 系列是 chrisblossom 的构建任务 runner，也与视频无关
- 必须用 `backpass`，不是 `backtrack`

**项目信息**：
- 仓库：`kunchenguid/backpass`（1,580 星，MIT，当天仍有提交）
- npm 包：`backpass`，最新 0.1.47
- 有完整 CI/release-please 工作流

---

## 3. vision：愿景自动挖掘（暂不推荐）

**定位**：从仓库真实 PR/commit 历史里挖掘项目愿景，生成 `VISION.md` 或 `STRATEGY.md` 的 Vision 小节。

**解决什么问题**：
- 从零起步的项目需要自动生成愿景文档
- 避免空泛美德（每条原则必须引用真实 PR/commit）

**核心机制**：
- 输入：仓库的合并 PR 和提交历史
- 过程：自动挖证据 → 起草可测试的验收策略 → 用 8-12 个假设情境压力测试 → 交互式看板让你逐条裁决
- 输出：每条原则必须引用真实 PR/commit

**安装与使用**：
```bash
# 安装（无需全局）
npx skills add kunchenguid/vision -g

# 在任意 harness 里运行
/vision

# 审阅看板
npx -y lavish-axi
```

**与现有体系的关系**：
- **重叠度高**：你已有 AGENTS.md + memory-bank/workflow.md 作为北极星
- **产品口径 SSOT**：Docs/需求解读/ 已经是项目的愿景文档
- **仅在「完全从零起步且无文档」时考虑**

**坑提醒**：
- GitHub 搜 "VisionGuard" 会出一堆计算机视觉项目（异常检测、PII 检测、安全帽检测等），均与视频无关
- 必须搜 `kunchenguid/vision`，不要搜 "VisionGuard"

**项目信息**：
- 仓库：`kunchenguid/vision`（562 星，MIT，活跃维护）
- 功能：Agent Skill，从 PR 历史自动挖掘愿景

---

## 综合建议

**引入顺序**：
1. **先引入 no-mistakes**（强烈推荐）：解决大文件失控和热点文件冲突，引入成本低（一条 curl）
2. **可选引入 backpass**：解决说明文件膨胀和 progress.md 回写滞后，引入成本中（需 Node >= 22.5 + acpx）
3. **暂不引入 vision**：重叠度高，仅在「完全从零起步且无文档」时考虑

**与 ai-project-init 的关系**：
- 阶段①～⑤ 覆盖「从想法到可开工仓库」
- 阶段⑥ 覆盖「上线后的持续维护」
- 三个工具是阶段⑥ 的可选组件，不是必选项

**坑汇总**：
- `no-mistakes`：不要用 `npm install no-mistakes`（那是另一个项目）
- `backpass`：不要搜 `backtrack`（那是 SAT 求解器）
- `vision`：不要搜 "VisionGuard"（那是计算机视觉项目）

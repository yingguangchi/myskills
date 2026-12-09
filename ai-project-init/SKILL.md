---
name: ai-project-init
description: 通用项目初始化框架——从需求/选型到可开工的工程骨架 + AI 协作全链路配置（技术栈无关，手动调用）。
disable-model-invocation: true
---

# 项目初始化（栈无关全链路框架）

把「一个想法/一份需求」变成「AI 可持续施工的可开工仓库」：选型 → 仓库骨架 → AGENTS 分层 → memory-bank + AI 协作配置 → CI 与验证，五阶段一次做对。模板在 `assets/`，按项目栈现场实例化。

**分界**：本技能只装**流程纪律**（怎么决策、怎么分层、怎么验收）；栈特定知识（框架写法、API 用法）由对应栈的技能/文档承担，坑记进项目自己的 AGENTS.md。

## 开工前检查（缺什么先向用户要，不猜）

- [ ] 项目一句话目标（做什么、给谁）
- [ ] 栈已定？定了收集：目标端、框架全家桶及其版本、包管理器、数据存储
- [ ] 栈未定？→ 阶段① 输出；已定？→ 直接从阶段② 开始
- [ ] 现有代码库？（brownfield 跳过骨架创建，直接从阶段③ 补协作层）

## 阶段① 选型决策（栈未定时）

**三轴决策**（答案组合指向栈，不给唯一答案，给推荐 + 理由）：

| 轴 | 问什么 | 影响 |
|---|---|---|
| 团队形态 | solo + AI？多人？ | solo 优先单仓与 AI 协作层；多人加分仓边界 |
| 目标端 | Web / 移动 App / 小程序 / 桌面 / CLI / 库 | 多端 → 一套多端框架（如跨端方案）或分端包 |
| 数据与合规 | 数据敏感度、部署环境（云/自建/离线） | 敏感 → 数据库与密钥边界前置设计 |

完成判据：**`memory-bank/tech-stack.md` 就位**——选了什么、为什么、否决了什么（决策留痕，模板见 `assets/memory-bank/tech-stack.md`）。

## 阶段② 仓库策略与骨架

**决策树**：跨端/多包且契约共享频繁（改接口要同时动两端）→ **monorepo**（主线）；单端或独立发布 → **单包**（降级：砍契约包、CI 合一）。

- 按选型创建骨架：每端一个包 + 共享契约包（monorepo）/ 单包；包管理器 workspace 配置
- **通用纪律**：框架全家桶版本统一锁定；编译器/构建器与框架强耦合时禁单独升级（先查耦合再动）
- **通用纪律**：现代包管理器（pnpm≥10 / npm / yarn）默认拦截依赖安装脚本——装完若构建工具未生效，检查并显式白名单（pnpm 在 workspace 文件 `onlyBuiltDependencies`）

完成判据：**包管理器 install 通过**，workspace 三包（或单包）相互可解析。

## 阶段③ AGENTS 分层

**分界原则**：**常驻 = 编辑时约束**（行为准则、铁律——写代码那一刻必须生效的）；**按需 = 开工时流程**（步骤、细则——开工三读时才翻的）。分错的代价：常驻太长稀释注意力，按需放了铁律则在长上下文中被忽略。

用模板实例化（占位符见文件内注释）：

- `assets/AGENTS-root.md` → 根 AGENTS.md（铁律 ≤10 条 + 行为准则压缩版 + 三读指针）
- `assets/AGENTS-end.md` → 每端一份（client/AGENTS.md、server/AGENTS.md…）：请求层/目录/验证命令等端级细则；**单包项目不单开端文件，端级细则并入根**（根可放宽至 ≤50 行）

**可选第三层——模块细则 `rules/`**（仅当模块级规则多到端文件放不下、或需按目录生效时启用，否则不加——三层已够）：`rules/overview.md`（导航+维护纪律）+ 每模块一个 `{{模块}}-rules.md`（头部 `globs:` 声明适用目录，AI 按此匹配加载）。维护三纪律：**每文件只管一个领域；重复内容引用不复制；增删改同步 overview 索引**。模板 `assets/rules-overview.md`、`assets/rules-module.md`。

完成判据：**根 + 每端 AGENTS.md 就位**，根文件 ≤40 行。

## 阶段④ memory-bank + AI 协作配置

**memory-bank 五件套**（模板在 `assets/memory-bank/`，施工事实源，随 git 提交）：

| 文件 | 作用 |
|---|---|
| `tech-stack.md` | 选型决策留痕（阶段①产物） |
| `implementation-plan.md` | 施工步骤清单：小步 + 每步验证锚点，不含代码 |
| `progress.md` | 进度台账：每步做了什么/改了哪些文件/踩坑——**新会话第一个读** |
| `architecture.md` | 开发地图：目录地图/调用链/高频区/高风险区/新会话阅读顺序 |
| `workflow.md` | 施工流程完整版：计划模式先行/一步一会话/收步三件/行为准则全文 |

维护触发器：**AI 重复询问同一问题 = 该答案写进 memory-bank 的信号**。

**AI 协作配置**：

- 技能安装原则：**官方或久经验证（高星/官方仓）优先；技能补流程纪律，不补框架知识**——栈知识交给 Context7 等实时文档工具
- 项目级技能放 `<repo>/.agents/skills/`（随 git 共享）；个人通用技能放用户级目录
- MCP 按需接入：实时文档类（如 Context7）+ 只读数据类（如数据库）；凭证走 env

完成判据：**五件就位 + 至少一条施工管线可达**（本机有 mattpocock 管线则在 workflow.md 写明衔接；没有则 workflow 自含）。

## 阶段⑤ CI 与验证

CI 按端拆分、原生路径触发（monorepo 用 `assets/ci-monorepo.yml`，单包用 `assets/ci-single.yml` 实例化）；共享契约包变更同时触发各端做集成兜底。

**总验收（7 项全绿才算 init 完成，converge：不绿不收）**：

- [ ] 包管理器 install 通过
- [ ] 门槛命令存在且绿（typecheck / lint）
- [ ] **每端跑通一次冒烟构建**（build/generate——比「文件存在」硬，能抓版本不兼容类真错；含后台服务启动时等待留足或用健康检查重试，固定 sleep 易假失败）
- [ ] 根 + 各端 AGENTS.md 就位
- [ ] memory-bank 五件就位
- [ ] CI workflow 文件语法合法（YAML 可解析）
- [ ] git 首次 commit 完成

## 收尾（init 的终点 = 施工的起点）

向用户请示：「初始化完成，7 项验收全绿。是否进入需求细化（/grill-with-docs）、先做评审原型（/hi-fi-prototype-workflow）或直接开始第一个施工步？」——**经确认才进入**，不自动开工。

## 上下游协同（hi-fi-prototype-workflow）

**需求先行**（还没起库就先做原型）：`/hi-fi-prototype-workflow` 的《原型需求基线》直接作为本技能「开工前检查」的正式输入——平台与设备 → `tech-stack.md` 目标端轴；本期范围 P0 / 非目标 → `implementation-plan.md` 的步骤与不做清单；设计假设与待确认项 → `progress.md` 待裁定项 + `tech-stack.md`「否决了什么」；原型验收重点 3～5 条 → 业务验收锚点（本技能阶段⑤只覆盖门槛命令，业务验收由原型线提供）。

**起库先行**（init 完成后再验证页面与口径）：评审备注「已拍板 → 要同步的文档与端」回填项目口径目录；阶段⑤的验收重点可再抽成页面走查清单。

**产物位置**：原型与分段源码放 `原型/`（见 `assets/project-layout.md`）；基线落项目口径目录。口径文档由原型线产出、本技能只引用，**不在两处各写一份**（防漂移）。

## 模板清单

```
assets/
├── AGENTS-root.md          根 AGENTS 模板（铁律/行为准则/三读指针）
├── AGENTS-end.md           端级 AGENTS 模板
├── project-layout.md       项目目录分类规范（docs/rules/map/key/scripts…）
├── rules-overview.md       rules/ 导航模板（使用方式/优先级/维护纪律）
├── rules-module.md         模块细则模板（globs 适用范围/约束/好坏示例）
├── memory-bank/
│   ├── tech-stack.md       选型决策记录
│   ├── implementation-plan.md  施工步骤清单
│   ├── progress.md         进度台账
│   ├── architecture.md     开发地图
│   └── workflow.md         施工流程 + 行为准则全文
├── ci-monorepo.yml         多端 CI（按路径触发 + 契约双挂）
└── ci-single.yml           单包 CI
```

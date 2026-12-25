# 规格：myskills 体系化重规划（工作流包）

日期：2026-12-24
状态：ready-for-agent（本地文件模式，仓库未配置 issue tracker）
来源：grilling 对齐 6 项决策 + superpowers/OpenSpec 结构调研（结论见「Further Notes」）

## Problem Statement

用户的完整 AI 开发工作流分散在三处：myskills 仓库里的 12 个技能、`~/.zcode/agents/` 的 15 个派单角色定义、全局 AGENTS.md 的编排规范。换一台设备只 clone 技能仓库，编排流程跑不起来。仓库本身 also 失修：5 个技能缺 frontmatter（加载器识别不了）、2 个弃用技能占位、同步工具硬编码单设备路径且同步源与仓库对不上、README 过时、没有安装脚本。本机三个 harness 技能目录是独立复制，已漂移（71/70/65 项不一致）。

## Solution

把仓库重做成一个「工作流包」：技能 + 角色定义 + 全局编排规范整套进仓，任意设备 `git clone` + `./install.sh` 一条命令恢复完整工作流。结构学 superpowers（平铺技能 + 入口元技能 + 文本串联），安装学 OpenSpec（映射表驱动 + 幂等刷新），用 symlink 让本地编辑直接落仓库，同步退化为 git commit/push，永不漂移。

## User Stories

1. As a 多设备用户, I want 在新设备 clone 仓库后跑一条安装命令就恢复全部技能、角色定义和全局编排规范, so that 不用手动复制十几个目录、不会漏装错装。
2. As a 多设备用户, I want 安装脚本幂等（重复跑只刷新不重复备份、不报错）, so that 随时可以重跑恢复一致状态。
3. As a 多设备用户, I want 安装前自动检测依赖（git、python3、额度脚本依赖的应用路径）并给出明确提示, so that 装完不会因缺环境而半残。
4. As a 多设备用户, I want 安装只管理仓库自己的技能/角色、绝不碰其他来源的同目录内容, so that Matt Pocock 套件、bailian 等外部技能不受影响。
5. As a 多设备用户, I want 目标位置已有同名真实目录时先备份再替换, so that 本地未进仓的改动不会丢。
6. As a 多设备用户, I want 加载器不认 symlink 时安装自动降级为复制并明确告知, so that 任何 harness 都能装上。
7. As a 技能编辑者, I want 在任意 harness 目录里改技能都直接落在仓库工作区（symlink）, so that 改动天然进 git，不再漂移。
8. As a 技能编辑者, I want 同步技能就是一句 git 同步（薄封装技能指引 status/add/commit/push 与 pull+重装）, so that 不再维护硬编码路径的坏同步脚本。
9. As a agent, I want 一个入口元技能告诉我技能链和编排规矩（先查技能、宣告在用哪个技能、生命周期顺序）, so that 新会话不用用户反复解释流程。
10. As a agent, I want 技能间引用全部用技能名/相对路径且无死链, so that 换设备换目录引用不失效。
11. As a 用户, I want README 是生命周期索引（初始化→原型→开发→规范管理→维护）+ 安装/同步说明, so that 一眼看清包里有什么、怎么串。
12. As a 用户, I want 弃用的 project-init、project-workflow 从仓库删除, so that 新设备不会装进死重（git 历史仍可找回）。
13. As a 用户, I want 所有在用技能都有合法 frontmatter（name/description）, so that 加载器能识别全部技能。
14. As a 用户, I want 全局 AGENTS.md 与 15 个角色定义原样快照进仓, so that 同一套账号的多台设备装完即有完整编排与额度路由。
15. As a 用户, I want 额度脚本进仓且不含密钥（密钥运行时从 harness 鉴权导出）, so that 仓库可安全公开推送。
16. As a 用户, I want 首次在本机安装时先把本地比仓库新的内容收编进仓再替换为链接, so that 之前会话在本地做的更新（如 ai-project-init 阶段⑥）不丢。
17. As a 用户, I want 全局 AGENTS.md 安装到 ZCode 全局位置时先备份现有文件, so that 本机已有规范不被静默覆盖。
18. As a 维护者, I want 一个测试入口在临时 HOME 里端到端验证安装行为（链接/备份/幂等/降级）+ 内容校验（frontmatter/死链）, so that 每次改动有回归保障。
19. As a 维护者, I want 安装映射表是脚本内一处集中定义, so that 后续追加常见 agent harness 适配只改一处。
20. As a 用户, I want 入口元技能与现有技能链（ai-project-init ↔ hi-fi-prototype-workflow ↔ 开发流程 ↔ ai-maintenance-toolkit）显式互引, so that 组合像 superpowers 一样靠文本串联而非目录分组。

## Implementation Decisions

- **仓库布局**：技能目录保持根部平铺（兼容加载器与现有 clone 用法）。新增四个根部模块：`agents/`（15 个角色定义快照）、`config/`（全局 AGENTS.md 快照 + 额度脚本）、安装脚本、测试入口。README 重写为生命周期索引。
- **入口元技能**：新增一个 bootstrap 技能（仿 superpowers 的 using-superpowers，轻量版）：要求响应前先查技能、宣告「Using [skill] to…」、给出生命周期技能链与编排规范入口。命名在拆票时定，倾向 `using-my-workflow`。
- **安装脚本契约**：内置「目标→路径」映射表（ZCode 技能根、Claude 技能根、共享 .agents 技能根、ZCode 角色目录、ZCode 全局 AGENTS.md 位置）；逐项 symlink；已有真实目录备份为 `<名>.bak-<时间戳>`；幂等重跑；装前依赖检测（缺依赖警告不中断，密钥类缺失明确提示）；symlink 支持探测失败则整体降级复制并告知；只处理仓库自有清单（仓库目录即清单，不另设 manifest 文件）。
- **首次迁移顺序（本机）**：先对账——逐个比较本地 live 版本与仓库版本，本地更新者收编进仓并提交；再跑安装替换为链接。顺序不可颠倒，否则本地新内容被旧仓库覆盖。
- **同步机制**：auto-sync 技能重写为 git 同步薄封装（推：仓库内 status/add/commit/push；拉：pull + 重跑安装脚本）。保留原目录名避免引用断裂。删除全部硬编码账号/单设备路径逻辑。
- **机器相关内容**：全局 AGENTS.md 与角色定义原样进仓（多设备同账号，规则通用）；额度脚本无硬编码密钥可进仓，其写死的两个本机应用路径由安装检测覆盖并提示。
- **清理**：删除两个弃用技能目录；给三个缺 frontmatter 的在用技能补 name/description；技能正文本轮不做内容去重。
- **全局规范安装范围**：本轮只装 ZCode 全局位置；Claude 等其他 harness 的全局规范适配属后续扩展。

## Testing Decisions

- **唯一接缝**：测试入口脚本（bash，无框架）。把 HOME 指向临时目录端到端跑安装脚本，断言外部行为：链接指向正确、备份保留原内容、重跑幂等、降级模式生效、非仓库内容未被触碰、全局规范备份生效。
- **内容校验挂同一入口**：全部在用技能 frontmatter 含 name/description；技能互引的技能名均存在（无死链）。
- **好测试标准**：只断言安装结果与内容契约，不断言脚本内部实现；每条断言可独立复现。
- **先例**：仓库无现成测试；风格对齐 ai-project-init 的守卫哲学（确定性规则交给程序查，不留给模型自觉）。

## Out of Scope

- miniprogram-workflow 与 general-project-workflow 的正文内容去重（只补 frontmatter）。
- 更多常见 agent harness 的适配（用户明确后续再做；映射表设计预留追加能力）。
- npm 发布 / plugin marketplace 打包。
- 其他来源技能（Matt Pocock 套件、bailian、arkcli 等）的管理与同步。
- Claude 等其他 harness 的全局规范文件安装。
- 技能正文重写（除 frontmatter 与 auto-sync 重写外不动内容）。

## Further Notes

- **调研结论**：superpowers = 平铺 skills + 入口元技能（SessionStart 注入）+ 纯文本依赖 + 每 harness 薄适配目录；OpenSpec = CLI + 30+ 工具映射表驱动生成 + 幂等 update + skills-only 降级；两者都不管理全局 AGENTS.md，该层由本包安装脚本自行覆盖。plugin marketplace 锁生态，个人仓库用 git + 安装脚本替代。
- **迁移风险（实测）**：仓库的 ai-project-init 缺上一会话在本地加的「阶段⑥」与 post-launch-tools 参考文档——本地 live 比仓库新，首次迁移必须先收编。
- **额度约束**：智谱 Plan 本周额度 100%，expert-solver 骨架咨询不可派；本任务架构难度低，骨架由本规格直接给出。
- **待实测**：ZCode/Claude 加载器对 symlink 技能目录的兼容性（安装脚本探测 + 降级兜底，测试覆盖两条路径）。
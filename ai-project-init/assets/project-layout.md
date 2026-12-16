# 项目目录分类规范（project-layout）

> 通用分类：什么内容放什么目录、怎么命名。按项目规模裁剪——小项目可合并，大项目可细分，但**同类内容必须同目录**（防散落）。

## 标准目录

| 目录 | 放什么 | 不放什么 | 命名约定 |
|---|---|---|---|
| `docs/` | 需求、口径、规范、决策记录等**人类消费**的文档 | 代码注释的替代品；AI 配置（那是 `.agents/`） | 中文文件名可用；编号前缀定序（`01_`、`02_`…） |
| `原型/` | 高保真/评审原型：单文件 HTML + 分段源码 + 构建脚本 + 演示数据（`hi-fi-prototype-workflow` 产物） | 正式前端实现（那是 `{{端}}/`）；接口与业务代码 | 单文件定名；源码 `src/` 按序号分段；构建 `build.mjs` |
| `rules/` | 机器/Agent 消费的规则：AGENTS.md（根+各端）、模块细则 `{{模块}}-rules.md`（头部 globs 声明适用目录） | 人看的说明书（那是 docs/） | AGENTS.md 固定名；模块细则 `{{模块}}-rules.md`，索引固定 `rules/overview.md` |
| `map/` | 地图类：架构图、调用链、目录地图（若项目大，从 memory-bank/architecture.md 拆出图件） | 进度类内容 | `{{主题}}-map.md` |
| `key/` | 密钥与凭证（**gitignore 排除**；只放 `.example` 模板入库） | 配置正文；任何会提交的内容 | `*.example` 入库，真件永不 |
| `tools/` | 随仓库长期用的脚本：仓库守卫（`guards/`）、台账摘要与归档（`memory-bank/`）、文档生成；零依赖、接进 `package.json` scripts 或 CI | 业务代码；测试（归各端 test 目录） | kebab-case，`{{动词}}-{{对象}}.mjs`；一次性脚本不入库 |
| `.agents/skills/` | 项目级 AI 技能（随 git 共享给所有协作者/会话） | 个人通用技能（放用户级目录） | kebab-case 目录 + SKILL.md |
| `memory-bank/` | 施工事实源五件套（tech-stack / implementation-plan / progress / architecture / workflow） | 口径文档（那是 docs/）；日志 | 固定五文件名 |
| `contracts/` | monorepo 共享契约包（类型/错误码/枚举） | 端内实现 | 包名 `@{{org}}/contracts` |
| `{{端}}/` | 各端全部实现代码 | 跨端共享（那是 contracts/） | 每端一个顶层目录 |

## 布局原则

1. **同类同目录**：同一类内容散落多处 = 漂移起点
2. **人类/机器分家**：docs 给人读，rules/map 给 agent 读，混放两头都费
3. **密钥物理隔离**：key/ 单独目录 + gitignore + example 模板三件套
4. **单源标注**：每个真源文件在 architecture.md 地图上标 ★
5. **小项目裁剪**：单包项目 docs+rules 可并入根，map 并入 architecture.md；**contracts 和 memory-bank 保留**

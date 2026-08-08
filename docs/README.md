# 项目文档

本目录存放 PhotoClean 的当前规范、视觉设计、开发资料、执行计划与历史记录；根目录的 `README.md` 保持为项目入口。

| 分类 | 文档 | 用途 |
| --- | --- | --- |
| 程序规格 | [specification/README.md](specification/README.md) | 当前产品行为、架构、质量目标与验收基线 |
| 视觉设计 | [design/README.md](design/README.md) | 品牌语言、组件与页面视觉规则 |
| 开发 | [development/README.md](development/README.md) | 本地开发、测试、签名与提交前检查 |
| 计划 | [plans/README.md](plans/README.md) | 进行中的工作包与长期实施计划 |
| 历史 | [history/README.md](history/README.md) | 已完成工作的过程记录与迁移说明 |

## 文档维护

- 面向使用者的运行、权限与隐私信息放在根目录 `README.md`。
- 涉及产品行为、架构或验收标准的变更，应同步更新 `specification/`。
- 视觉与品牌规则放入 `design/`；开发和验证方法放入 `development/`。
- 复杂任务在 `plans/active/YYYY-MM-<topic>/` 使用 `task-plan.md`、`findings.md`、`progress.md` 跟踪。
- 已完成的工作包整体迁移到 `history/YYYY-MM-<topic>/`，不在项目根目录创建临时 Markdown 文件。
- 可复用的结论应沉淀到设计或开发指南中，而不是只保留在历史记录里。

# 项目文档

本目录存放 PhotoClean 的产品、设计与开发资料；根目录的 `README.md` 保持为项目入口。

| 分类 | 文档 | 用途 |
| --- | --- | --- |
| 开发 | [DEVELOPMENT.md](DEVELOPMENT.md) | 本地开发、测试与提交前检查 |
| 设计 | [design/product-design.md](design/product-design.md) | 产品需求、交互、架构与验收标准 |
| 计划 | [plans/initial-implementation.md](plans/initial-implementation.md) | 初始实现的执行计划与环境风险 |
| 历史 | [history/README.md](history/README.md) | 已完成工作的过程记录与迁移说明 |

## 文档维护

- 面向使用者的运行、权限与隐私信息放在根目录 `README.md`。
- 涉及产品行为、架构或验收标准的变更，应同步更新设计说明。
- 新的设计、方案和实施计划分别放入 `design/` 或 `plans/`；文件名应描述内容，而不是生成工具。
- 已完成工作的过程记录放入 `history/YYYY-MM-<topic>/`，不在根目录创建临时 Markdown 文件。
- 可复用的结论应沉淀到设计或开发指南中，而不是只保留在历史记录里。

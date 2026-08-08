# 项目文档

Sift 只维护三份正式文档。为了兼容已安装版本，Bundle Identifier 和本地 SwiftData 存储名仍保留 PhotoClean：

| 文档 | 内容 |
| --- | --- |
| [product.md](product.md) | 产品行为、交互、视觉、架构、隐私、测试与验收标准 |
| [development.md](development.md) | Xcode 运行、签名、测试、真机安装与提交检查 |
| [progress.md](progress.md) | 项目总体状态、已完成里程碑、验证基线与下一步 |

根目录 [README.md](../README.md) 面向使用者，是项目入口。

## 维护规则

- 当前有效的产品或技术结论只写入 `product.md`。
- 可重复执行的开发操作只写入 `development.md`。
- `progress.md` 只维护总体状态、里程碑、验证基线和下一步，不保存逐步计划或排错流水。
- 一项改动涉及多个文档时，在同一次提交中同步更新；不为单次任务新增目录。

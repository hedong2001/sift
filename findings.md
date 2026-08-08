# Findings

- 当前首页只有媒体总数与每轮数量，缺少照片/视频拆分和清理成果。
- `MediaAsset` 已有像素尺寸、媒体类型、视频时长，可用于稳定且快速的空间估算，不需要读取或下载 iCloud 原文件。
- `SessionStore` 已负责 SwiftData 持久化，可扩展一个 Codable 清理统计载荷。
- 当前 Xcode 项目文件包含用户设置的 `DEVELOPMENT_TEAM = 9C33HU5JX5` 与 `com.hedong.PhotoClean`，必须保留。
- 上一轮全屏启动与触感修复仍在工作区，尚未提交，将和本次修改一起验证。
- Xcode 项目目前没有 Asset Catalog 或 Resources 构建阶段；接入图标需要新增 `Assets.xcassets/AppIcon.appiconset` 并更新项目文件。
- 累计清理统计可复用 `StoredPayload` 的键值存储，不需要迁移 SwiftData schema。
- 已生成并目检图标：靛紫渐变底、三层照片卡片、回旋箭头与青色星光；无文字、无预制圆角，适合由 iOS 自动裁切。

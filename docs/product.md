# Sift 完整产品与程序设计

- 状态：已确认
- 日期：2026-08-08
- 平台：iPhone，iOS 17 及以上
- 技术栈：Swift、SwiftUI、PhotoKit、AVKit/AVFoundation、SwiftData
- 用户显示名称：Sift
- 工程、target 与模块名称：Sift
- 兼容标识：Bundle Identifier 和 SwiftData 存储名保留 PhotoClean

## 1. 文档目的

本文定义 Sift 首个可发布版本的产品体验、系统架构、数据模型、模块边界、状态流转、异常策略、隐私要求、测试范围和验收标准。实现阶段以本文为唯一产品与技术基线。

产品参考「去留」所验证的“随机浏览相册、轻量做出保留或删除决定”理念，但不复制其品牌、文案、视觉资产或专有界面。Sift 使用独立的设计语言与代码实现。

## 2. 产品目标

Sift 提供短时、连续的相册浏览流程。用户打开 App 后，从系统相册随机看到照片与视频，通过手势浏览，并把不需要的内容加入待删除列表。浏览结束后统一复核并提交删除。

首版必须实现以下闭环：

1. 申请并正确处理系统相册读写权限。
2. 从用户允许访问的系统相册中随机选取照片和视频。
3. 一次全屏显示一项媒体，照片清晰可见，视频可直接播放。
4. 左滑查看下一项，右滑返回上一项；浏览导航不隐式改变删除选择。
5. 上滑把当前项加入待删除队列。
6. 在复核页查看和移除待删除项。
7. 统一调用系统 PhotoKit 删除流程并正确处理成功、取消和失败。
8. 全程在设备本地运行，不上传用户媒体。

## 3. 首版范围

### 3.1 包含

- iPhone 竖屏优先的原生 SwiftUI App。
- 完整、有限、拒绝、受限和未决定五种相册权限状态。
- 照片、普通视频和 Live Photo 全屏预览；视频和 Live Photo 支持播放。
- 每轮默认随机抽取 10 项。
- 同一轮不重复，优先抽取近期没有看过的媒体。
- 上滑待删除、左滑下一项、右滑返回上一项。
- 浏览页以手势为主；底部保留媒体详情入口，视频额外保留静音入口与播放进度。
- 操作历史、撤销、待删除复核和批量提交。
- 图片预加载、视频异步加载、iCloud 下载进度与重试。
- 本地浏览历史、会话恢复和基础清理统计。
- 深色/浅色外观、动态字体、VoiceOver 和 Reduce Motion。
- 中文界面，并为后续英文国际化保留字符串资源结构。

### 3.2 不包含

- 账号、登录、服务端或云同步。
- 广告、订阅、内购或浏览次数限制。
- AI 相似图、模糊图、重复图识别。
- 照片编辑、裁剪、压缩、分享或创建相册。
- “回到那天”、人物或智能分类。
- iPad 专用布局、Mac、Android 或 Web 版本。
- 对系统“最近删除”内容的永久清除。

这些能力可在核心体验稳定后单独设计，不能混入首版实现。

## 4. 用户体验设计

### 4.1 首次启动与权限

首次启动先展示一页简短说明，而不是立即触发系统权限框：

- 标题：整理相册，从这里开始。
- 隐私说明：照片和视频只在本机读取，App 不上传媒体。
- 删除说明：只有复核并通过系统确认后才会删除，内容仍进入系统“最近删除”。
- 主按钮：开始浏览。

用户点击“开始浏览”后请求 `.readWrite` 相册权限：

- `.authorized`：进入首页并加载全部可访问媒体。
- `.limited`：正常进入首页，同时显示“当前只可访问部分照片”和“管理照片”入口。
- `.denied`：展示原因说明与“前往设置”按钮。
- `.restricted`：说明权限受系统或家长控制限制，不显示无效重试按钮。
- `.notDetermined`：保持等待状态，避免重复请求。

App 每次进入前台时重新读取权限状态，用户在系统设置中改变权限后无需重启。

### 4.2 首页

首页采用“相册编辑台”布局，在单一目标下保留有辨识度的大卡片与成果层次，包含：

- App 标题和简短隐私提示。
- 一张相册概览大卡片，展示估算总空间、媒体总数和品牌双相片母题。
- 照片、视频数量与估算空间的并列摘要卡。
- “浏览 10 项”主按钮。
- 上次未完成会话存在时显示“继续浏览”。
- 最近一次成果：已浏览数量、已删除数量、估算释放空间。
- 设置入口。
- 有限权限状态下的“管理可访问照片”入口。

如果可访问媒体少于所选数量，本轮使用全部媒体；如果为 0，显示相应空状态，不创建空会话。

### 4.3 随机浏览页

浏览页一次只展示一项媒体，减少认知负担：

- 媒体以 aspect fit 完整展示在安全区域内。
- 背景使用取自当前媒体的低分辨率模糊图或中性色，不裁掉主体。
- 顶部显示拍摄日期、`当前序号 / 本轮总数`、待删除数量和关闭按钮。
- 底部仅显示媒体详情图标；视频额外显示静音按钮和可拖动进度条。

手势定义：

| 手势 | 阈值 | 结果 |
| --- | --- | --- |
| 左滑 | 水平位移超过 80pt，且水平量为主 | 当前项标记为已浏览，进入下一项 |
| 右滑 | 水平位移超过 80pt，且水平量为主 | 返回上一项，不改变已有待删除选择 |
| 上滑 | 向上位移超过 90pt，且垂直量至少为水平量的 1.15 倍 | 当前项加入待删除队列，播放上抛动画后进入下一项 |
| 双指缩放 | 照片、视频或 Live Photo | 在 1x–4x 间缩放；放大后单指拖动查看细节，双击恢复原始大小 |
| 未过阈值 | 任意方向 | 卡片回弹，不改变状态 |

交互细节：

- 拖动过程中卡片跟手位移；上滑时出现红色“待删除”提示，左滑时出现中性的“下一张”提示。
- 上滑成功提供警示触感，左右切换提供轻触感。
- 开启 Reduce Motion 时改用淡入淡出，避免大幅飞出动画。
- 手势处理期间锁定重复提交，动画完成后再允许下一次操作。
- 右滑只能回到本轮已经展示过的项；位于第一项时回弹并显示轻提示。返回浏览不会自动取消待删除状态，用户可在复核页明确移除。
- 删除只是一项会话决定，不在浏览页调用 PhotoKit 变更接口。

### 4.4 照片展示

- 先显示快速低质量结果，再替换为适配屏幕像素尺寸的高质量图片。
- 超宽或超长照片保持完整比例，背景填充空余区域。
- 点击照片切换界面控件显隐。
- 支持 1x–4x 手动缩放；放大后可拖动查看，双击恢复原始大小。切换媒体时自动复位。
- 不提供编辑或导出。
- Live Photo 使用系统 `PHLivePhotoView` 展示并播放动态部分；音频遵循本轮静音状态。
- 通过详情图标打开分组信息页，展示拍摄/修改时间、文件名、分辨率、媒体特性、状态和可用 EXIF 拍摄参数；存在坐标时显示拍摄地点地图。

### 4.5 视频展示

- 视频成为当前项时自动加载并静音播放。
- 离开当前项立即暂停并释放不再需要的播放器资源。
- 底部显示可拖动进度条、当前时间和总时长。
- 提供静音切换按钮，默认静音状态在本轮内保持。
- 视频支持与照片一致的 1x–4x 双指缩放、放大后拖动和双击复位。
- 播放结束后循环播放。
- iCloud 视频下载时显示环形进度；允许取消、重试或跳过。
- 视频加载失败不自动加入任何决策，用户可重试或左滑跳过。

### 4.6 本轮结束与复核

本轮自然结束或用户点击“结束本轮”后进入复核页：

- 顶部显示本轮浏览数、待删除数与预计释放空间。
- 待删除内容以三列缩略图网格展示；视频显示时长角标。
- 点击缩略图可全屏预览。
- 点击移除按钮将其从待删除队列恢复为保留。
- “删除 N 项”是主操作；N 为 0 时改为“完成本轮”。
- 点击删除前先显示 App 内说明，随后调用系统 PhotoKit 删除确认。

提交结果：

- 成功：移除已删除 ID，写入统计并展示完成页。
- 用户取消系统确认：留在复核页，队列不丢失。
- 部分资源已不存在：过滤失效 ID，说明变化后允许提交剩余内容。
- 系统错误：保留队列，显示可读错误与重试按钮。

### 4.7 完成页

显示本轮结果：

- 浏览了多少项。
- 删除了多少张照片和多少个视频。
- 预计释放空间；如果无法准确取得资源大小，明确标记为估算值。
- “再来一轮”和“返回首页”按钮。

### 4.8 设置

首版设置仅包含：

- 每轮数量：5、10、30，默认 10。
- 视频默认静音：默认开启。
- 触感反馈：默认开启。
- 管理有限照片权限。
- 重置浏览历史。重置前必须二次确认；不影响系统照片。
- 隐私说明与版本信息。

## 5. 信息架构与导航

```mermaid
flowchart TD
    A["App 启动"] --> B{"相册权限"}
    B -->|未决定| C["权限说明"]
    C --> D["系统授权"]
    D --> B
    B -->|完整或有限| E["首页"]
    B -->|拒绝或受限| F["权限状态页"]
    E --> G["随机浏览"]
    G -->|左滑| G
    G -->|右滑上一项| G
    G -->|上滑待删除| G
    G -->|结束| H["删除复核"]
    H -->|继续浏览| G
    H -->|系统取消或失败| H
    H -->|确认成功| I["完成页"]
    I -->|再来一轮| G
    I -->|返回| E
```

根导航使用 `NavigationStack`。浏览页以全屏路由呈现；复核页和完成页属于同一个会话流程，避免通过多个不受控 sheet 叠加。

## 6. 系统架构

### 6.1 架构原则

- SwiftUI 负责声明式界面，业务状态不直接写在 View 中。
- PhotoKit、AVFoundation 和持久化通过协议隔离，便于替换和测试。
- 会话规则是纯 Swift 领域逻辑，不依赖 UI 或系统框架。
- 所有 UI 状态由 `@MainActor` ViewModel 更新。
- 系统异步回调桥接为 `async/await`，并支持取消。
- 删除是一条单向事务：复核队列 → 系统请求 → 成功提交或完整回滚到可重试状态。

### 6.2 分层

```text
SiftApp
├── Presentation
│   ├── Permission
│   ├── Home
│   ├── ReviewSession
│   ├── DeletionReview
│   ├── Completion
│   └── Settings
├── Domain
│   ├── Models
│   ├── RandomSessionEngine
│   ├── SessionReducer
│   └── UseCases
├── Data
│   ├── PhotoLibraryClient
│   ├── MediaContentLoader
│   ├── SessionHistoryStore
│   └── SettingsStore
└── Infrastructure
    ├── Haptics
    ├── Logging
    └── DependencyContainer
```

### 6.3 核心组件

#### `PhotoLibraryClient`

职责：

- 查询和请求 `.readWrite` 权限。
- 获取可访问的 `PHAsset` 元数据。
- 监听 `PHPhotoLibraryChangeObserver` 变化。
- 提交删除请求。
- 展示有限照片选择器。

对外协议不暴露 `PHFetchResult`，而是转换为领域模型，防止 UI 依赖 PhotoKit 细节。

#### `RandomSessionEngine`

职责：

- 基于候选 ID、近期浏览集合和配置数量创建随机队列。
- 保证单轮不重复。
- 在未看池不足时先耗尽未看项，再从已看项中补足。
- 采用可注入的随机数生成器，使测试可复现。

#### `SessionReducer`

职责：

- 维护当前索引、已展示项、待删除集合和操作栈。
- 接收 `next`、`back`、`markForDeletion`、`undo`、`finish` 事件。
- 保证同一 ID 不会在待删除集合中重复。
- `back` 只改变浏览索引；显式 `undo` 才恢复上一事件之前的索引和删除状态。

#### `MediaContentLoader`

职责：

- 通过 `PHCachingImageManager` 加载照片预览和缩略图。
- 通过 PhotoKit 请求视频 `AVPlayerItem`。
- 管理 iCloud 网络访问、进度、取消和错误映射。
- 预热当前项后两项，停止缓存已经远离的项。

#### `VideoPlaybackController`

职责：

- 为当前视频创建和持有单个 `AVPlayer`。
- 播放、暂停、循环、静音和进度观察。
- 页面切换、进入后台或资源失效时释放观察者及播放器项。

#### `DeletionCoordinator`

职责：

- 在提交前重新解析本地标识符，过滤已失效资源。
- 使用 PhotoKit change request 一次性删除有效资源。
- 将系统取消和真正失败区分为不同结果。
- 只有成功后才通知历史存储更新。

#### `SessionHistoryStore`

使用 SwiftData 保存轻量元数据，不保存媒体二进制：

- 最近看过的资源本地标识符和时间。
- 未完成会话的队列、当前位置、待删除集合及操作栈摘要。
- 已完成会话统计。

读取资源时始终以 PhotoKit 当前结果为准；历史中的失效标识符会被惰性清理。

## 7. 领域数据模型

```swift
enum MediaKind: String, Codable, Sendable {
    case photo
    case video
    case livePhoto
}

struct MediaAsset: Identifiable, Hashable, Sendable {
    let id: String                 // PHAsset.localIdentifier
    let kind: MediaKind
    let creationDate: Date?
    let pixelWidth: Int
    let pixelHeight: Int
    let duration: TimeInterval     // 非视频为 0
    let modificationDate: Date?
    let addedDate: Date?
    let latitude: Double?
    let longitude: Double?
    let isFavorite: Bool
    let isHidden: Bool
    let hasAdjustments: Bool
    let mediaSubtypes: [String]
}

enum SessionAction: Codable, Equatable, Sendable {
    case advanced(assetID: String)
    case markedForDeletion(assetID: String)
}

struct ReviewSession: Identifiable, Codable, Sendable {
    let id: UUID
    let createdAt: Date
    var assetIDs: [String]
    var currentIndex: Int
    var pendingDeletionIDs: Set<String>
    var actionHistory: [SessionAction]
    var muted: Bool
}

struct SessionSummary: Codable, Sendable {
    let sessionID: UUID
    let viewedCount: Int
    let deletedPhotoCount: Int
    let deletedVideoCount: Int
    let estimatedFreedBytes: Int64?
    let completedAt: Date
}
```

`MediaAsset` 是运行时领域对象；SwiftData 持久化类型使用独立记录模型，以避免持久化框架侵入领域层。

## 8. 随机会话算法

输入：

- 所有当前可访问、类型为 image 或 video 的资源 ID。
- 本地近期浏览 ID 集合。
- 用户配置的本轮数量 `limit`。
- 可注入随机数生成器。

步骤：

1. 去除重复 ID 和 PhotoKit 已经无法解析的 ID。
2. 拆分为 `unseen` 与 `seen` 两个数组。
3. 分别使用 Fisher–Yates 洗牌。
4. 优先从 `unseen` 取 `min(limit, unseen.count)` 项。
5. 未达到 limit 时从 `seen` 补足。
6. 如果全部候选均已看过，则清空浏览周期标记后重新洗牌。
7. 把结果快照写入会话，进行中不因新增照片而重排。

随机单位是资源而不是日期，照片与视频按相册中的自然比例混合。算法不强制视频配额，避免对用户媒体分布做意外偏置。

## 9. 状态机

### 9.1 App 状态

```swift
enum AppState {
    case checkingPermission
    case needsPermissionExplanation
    case permissionUnavailable(PermissionReason)
    case ready(LibrarySummary)
    case loadingSession
    case reviewing(ReviewSession)
    case deletionReview(ReviewSession)
    case deleting(ReviewSession)
    case completed(SessionSummary)
    case failed(AppError)
}
```

非法转换必须被 reducer 拒绝，例如 `deleting → reviewing` 不能由普通滑动事件触发。

### 9.2 会话不变量

- `currentIndex` 永远位于 `0...assetIDs.count`。
- `pendingDeletionIDs` 必须是 `assetIDs` 的子集。
- 同一资源在一轮中最多出现一次。
- 删除提交期间禁止修改队列。
- 系统删除成功前不写入“已删除”统计。
- 浏览返回不得隐式改变待删除状态；显式撤销必须同时恢复索引和待删除状态。

## 10. PhotoKit 与权限设计

### 10.1 权限配置

`Info.plist` 必须包含：

```text
NSPhotoLibraryUsageDescription = 用于浏览和筛选您选择的照片与视频；删除前会再次确认。内容仅在本机处理。
```

只请求 `.readWrite`；不请求相机、麦克风、位置或网络追踪权限。

### 10.2 资源获取

- 使用 `PHAsset.fetchAssets(with:)` 获取图片与视频。
- 首版包含系统相册中用户授权可见的普通照片、截图、视频和 Live Photo。
- 不对收藏、隐藏、屏幕录制等类型做默认排除。
- 全库扫描只读取轻量 `PHAsset` 字段；文件名和 EXIF 仅在用户打开详情页时按需读取，避免主线程按资源下载或解析。

### 10.3 有限照片权限

- PhotoKit 在有限权限下按可访问集合正常工作。
- 首页明确显示当前范围，不能暗示已经扫描全部相册。
- “管理照片”调用系统有限照片选择界面。
- 选择范围改变后取消旧加载任务，重新拉取资源并校正未完成会话。

### 10.4 相册变化监听

注册 `PHPhotoLibraryChangeObserver`：

- 新增资源：下一轮可参与抽取，不插入当前队列。
- 删除资源：从当前未展示队列和待删除集合中移除。
- 权限范围变化：重新获取，并展示非侵入提示。
- App 退出时注销 observer。

## 11. 媒体加载与缓存

### 11.1 图片

- 请求目标尺寸为媒体视图 point 尺寸乘屏幕 scale。
- `deliveryMode` 采用 opportunistic，允许快速图和高质量图依次返回。
- `resizeMode` 使用 fast 或 exact，依据最终性能测试选择；接口层不把该选择暴露给 UI。
- 当前项和后两项进入缓存，向前一项保留到下一次手势完成，以支持撤销无闪烁。

### 11.2 视频

- 仅为当前项请求 `AVPlayerItem`，后一个视频只预取缩略图，避免内存与网络压力。
- `PHVideoRequestOptions.isNetworkAccessAllowed = true`，向 UI 转发下载进度。
- 用户离开时取消尚未完成的 PhotoKit 请求。
- 监听 App 生命周期：后台暂停，回到前台时仅恢复此前处于播放状态的视频。

### 11.3 Live Photo 与详情元数据

- 当前项为 Live Photo 时使用 `PHImageManager.requestLivePhoto` 请求系统播放资源。
- 详情页按需读取 `PHAssetResource` 的原始文件名，并从当前照片数据读取可用 EXIF 拍摄参数。
- 详情地图仅在资产保存了拍摄坐标时创建；不向系统请求当前位置。

### 11.4 内存策略

- 内存警告时停止全部预热，只保留当前媒体。
- 不缓存原始媒体 `Data`，不写临时媒体副本。
- SwiftUI 图片按显示尺寸解码，避免把超高像素原图长期放入内存。

## 12. 删除事务设计

删除只能从复核页发起：

1. 锁定复核界面，生成待删除 ID 快照。
2. 通过 PhotoKit 重新获取资源，分离有效和失效 ID。
3. 如果没有有效资源，清理队列并返回完成页。
4. 在 `PHPhotoLibrary.performChanges` 内调用 `PHAssetChangeRequest.deleteAssets`。
5. 等待系统确认与异步完成结果。
6. 成功后记录删除统计，清理会话和缓存。
7. 取消或失败时解除界面锁定，完整保留仍有效的待删除 ID。

App 不承诺永久释放空间，因为系统会把删除内容移入“最近删除”，且 iCloud 与设备存储策略由系统控制。界面统一使用“预计释放”措辞。

## 13. 持久化设计

SwiftData 容器包含：

- `ViewedAssetRecord`：asset ID、最近浏览时间、浏览周期编号。
- `PendingSessionRecord`：会话 ID、创建时间、队列、位置、待删除 ID、操作摘要、静音状态。
- `SessionSummaryRecord`：完成统计。

策略：

- 每次成功手势后以轻量防抖方式保存会话，App 被系统终止后可恢复。
- 不持久化缩略图、照片、视频或完整 PhotoKit 元数据。
- 历史记录默认本地保留；用户可在设置中重置。
- 模型迁移从显式 schema version 1 开始。

## 14. 错误模型与恢复

```swift
enum AppError: Error, Equatable {
    case permissionDenied
    case permissionRestricted
    case emptyLibrary
    case assetUnavailable(String)
    case networkUnavailable
    case mediaLoadFailed(String)
    case deletionCancelled
    case deletionFailed(String)
    case persistenceFailed(String)
    case unknown(String)
}
```

恢复规则：

| 场景 | 用户看到的结果 | 恢复动作 |
| --- | --- | --- |
| 权限拒绝 | 权限说明页 | 前往系统设置 |
| 有限权限无内容 | 空状态 | 管理可访问照片 |
| 媒体从 iCloud 下载失败 | 当前项错误占位 | 重试或跳过 |
| 当前资源被外部删除 | 简短提示 | 自动跳到下一项 |
| 系统删除取消 | 返回复核页 | 保持队列 |
| 系统删除失败 | 错误提示 | 重试或返回 |
| 会话保存失败 | 非阻断提示 | 保持内存会话并再次保存 |
| 相册为空 | 欢迎空状态 | 退出或稍后重试 |

错误文案不得展示底层 `NSError` 原文；日志保留错误域和代码，但不记录资源内容、文件名或路径。

## 15. 可访问性与本地化

- 所有按钮有明确 VoiceOver label、hint 和 value。
- 媒体容器朗读类型、日期、序号及是否已加入待删除。
- 所有手势都有可聚焦按钮替代操作。
- 颜色不是唯一状态提示；“待删除”同时使用图标和文字。
- 支持 Dynamic Type，顶部和底部控件在大字体下换行或缩短，不覆盖媒体。
- 支持 Increase Contrast、Reduce Transparency 与 Reduce Motion。
- 日期使用系统 locale 格式化。
- 用户可见字符串全部放入 String Catalog，不在 View 内硬编码。

## 16. 视觉方向

视觉概念为“相册编辑台（Gallery Desk）”：首页有内容层次与品牌辨识度，浏览页保持“安静的私人放映室”。Sift 参考 Apple 平台的清晰排版、克制动效、触感品质和可访问性，但不复制 Apple 系统 App 的页面结构、品牌图形或专有视觉。

### 16.1 设计立场与品牌母题

- 大卡片是品牌的重要组成部分，负责聚合相册总量、存储和浏览入口；系统列表只用于设置等高密度工具页面。
- 核心图形是“错位叠放的两张相片”：后层代表仍在相册中的记忆，前层代表正在做出的整理选择。
- 不使用 Apple Photos 彩色花瓣、系统设置齿轮或直接照搬的 SF Symbol 作为品牌标志。
- 品牌语气安静、清醒、有温度，避免“垃圾清理”“一键瘦身”等焦虑式表达。

### 16.2 色彩

| 角色 | 浅色模式 | 用途 |
| --- | --- | --- |
| Ink | `#16324F` | 主卡深色基底、重要文字 |
| Lake | `#3979F6` | 主操作、链接、进度 |
| Mint | `#BFE6D0` | 相片母题点缀、积极成果 |
| Paper | `#F4F3EF` | 页面背景，提供轻微暖度 |
| Surface | `#FFFFFF` | 次级内容卡 |
| Danger | 系统红 | 待删除与最终删除操作 |

深色模式使用语义化系统背景，并把 Ink 卡片提升到偏蓝的深灰。颜色不能作为唯一状态提示。

### 16.3 排版与空间

- 正文和操作使用系统字体，保证动态字体与中文可读性。
- 相册总空间使用 SF Serif 设计作为展示数字；其余统计使用系统无衬线数字。
- 页面水平边距 20pt；主卡圆角 26pt，次级卡圆角 18pt，按钮圆角由系统控件决定。
- 主卡允许有大面积留白和抽象图形；信息卡保持高密度但不挤压。
- 阴影只用于主卡与漂浮相片图形，透明度低、扩散宽，不制造悬浮塑料感。

### 16.4 页面规则

首页：

- 顶部保留品牌标题和简短问候。
- 第一屏核心是“相册概览”大卡片，展示估算总空间、媒体总数和叠放相片图形。
- 照片与视频使用并列小卡片；清理成果使用横向成果卡；浏览进度使用独立进度卡。
- 主操作固定在底部安全区域，保持单一强调色。

权限页：

- 使用品牌相片母题，不用单独巨大的系统图标作为整页视觉中心。
- 文案强调本机处理与双重确认，按钮保持系统交互行为。

浏览页：

- 媒体是唯一视觉主角，黑色舞台不加入品牌大色块。
- 顶部信息和底部操作使用轻量材质；左滑下一项、右滑上一项、上滑待删除。
- 触感区分选择、返回、警示和完成，不用声音代替触感。

删除复核：

- 顶部使用摘要卡说明待删除数量与预计空间，下方网格保持内容主导。
- 待删除使用系统红，移出待删除使用中性控件。

完成页：

- 用品牌色成果圆环和简洁统计表达完成感，不模拟 Apple 系统完成页面。
- “再来一轮”是主操作，“返回首页”是次操作。

设置页允许使用系统 `Form`，因为这里的目标是密度、熟悉度与无障碍，而非品牌展示。

### 16.5 图标

- 1024×1024，无预制圆角、无透明通道、无文字。
- 使用 Ink 到 Lake 的克制深色基底，主体是独立绘制的错位双相片母题，Mint 只作为小面积识别点。
- 不使用 Apple Photos 花瓣、系统蓝白 SF Symbol、垃圾桶、齿轮或对勾作为主体。
- 在 60pt 尺寸仍能识别双相片轮廓，避免细线和复杂纹理。

### 16.6 动效与触感

- 页面切换优先使用系统导航；内容更新使用 0.2–0.35 秒的柔和弹性动画。
- 卡片拖动只反馈当前手势，不做夸张旋转。
- 左滑下一项使用轻选择触感；右滑上一项使用中等轻触；上滑待删除使用警示触感；完成删除使用成功触感。
- Reduce Motion 开启时停止大位移动画，改用淡入淡出。

## 17. 性能与质量目标

- 授权后的首页媒体计数在常见相册规模下 1 秒内出现；超大相册先显示加载状态。
- 缓存命中时左右切换视觉响应不超过 100ms。
- 手势动画保持接近屏幕刷新率，不在拖动回调中做 PhotoKit I/O。
- 当前照片高质量结果在本地资源条件下目标 500ms 内出现。
- 持续浏览 100 项不出现播放器、观察者或大图内存持续增长。
- App 进入后台后停止视频播放和无必要的媒体请求。
- 删除、权限与持久化错误不得导致崩溃或丢失待删除队列。

这些是开发验收目标，不是对 iCloud 网络速度的承诺。

## 18. 隐私与安全

- 所有媒体处理在本机完成。
- 首版不集成分析 SDK、广告 SDK、崩溃上传 SDK 或第三方媒体库。
- 日志不包含 `PHAsset.localIdentifier` 全值；如需关联，仅记录进程内生成的短哈希。
- 不读取与功能无关的 EXIF、位置、人脸或相册名称。
- 不创建媒体副本，不访问剪贴板，不请求不必要权限。
- 删除必须经过 App 复核和系统确认两道用户动作。
- 隐私说明准确披露有限权限与系统“最近删除”的行为。

## 19. 依赖注入与可测试性

生产实现通过 `DependencyContainer` 注入协议：

```swift
protocol PhotoLibraryProviding: Sendable {
    func authorizationStatus() -> LibraryAuthorization
    func requestAuthorization() async -> LibraryAuthorization
    func fetchAssets() async throws -> [MediaAsset]
    func deleteAssets(ids: [String]) async throws -> DeletionResult
}

protocol SessionHistoryStoring: Sendable {
    func loadPendingSession() async throws -> ReviewSession?
    func savePendingSession(_ session: ReviewSession) async throws
    func completeSession(_ summary: SessionSummary) async throws
    func recentViewedIDs() async throws -> Set<String>
}

protocol RandomSessionGenerating: Sendable {
    func makeSession(
        candidates: [MediaAsset],
        recentViewedIDs: Set<String>,
        limit: Int
    ) -> ReviewSession
}
```

测试使用内存 fake，预览使用固定样例媒体模型，真机运行使用 PhotoKit adapter。领域层不直接 import Photos、AVKit 或 SwiftUI。

## 20. 测试设计

### 20.1 单元测试

`RandomSessionEngineTests`：

- 候选多于 limit 时数量正确且无重复。
- 候选少于 limit 时返回全部候选。
- 未看内容优先于已看内容。
- 未看池不足时能从已看池补足。
- 固定随机种子得到确定结果。
- 空候选返回可识别空结果。

`SessionReducerTests`：

- 左滑推进并记录操作。
- 上滑加入待删除并推进。
- 重复事件不会重复加入同一 ID。
- 右滑返回上一索引且保留删除状态。
- 第一项右滑不改变状态。
- 最后一项操作后进入结束状态。
- 删除提交期间忽略滑动事件。

`DeletionCoordinatorTests`：

- 有效 ID 被一次提交。
- 失效 ID 被过滤并报告。
- 系统取消保留队列。
- 失败保留队列且可重试。
- 成功后才写统计。

`PermissionViewModelTests`：覆盖五种权限状态及前台重新检查。

`HistoryStoreTests`：覆盖恢复、完成、失效 ID 清理和 schema 迁移。

### 20.2 界面测试

- 首次启动 → 说明页 → 授权状态路由。
- 首页创建随机会话。
- 左滑、上滑、右滑上一项与按钮替代路径。
- 视频静音、循环和可拖动进度展示，以及 Live Photo 播放。
- 提前结束、复核移除、系统删除取消和成功后的路由。
- 大字体、深色模式和 Reduce Motion 下控件可用。

系统相册确认框无法完全由普通 UI test 稳定控制的部分，通过 adapter 测试与真机清单共同验证。

### 20.3 真机矩阵

至少覆盖：

- iOS 17 最低版本设备或运行时。
- 当前最新 iOS 版本。
- 小屏 iPhone 与 Dynamic Island 尺寸 iPhone。
- 完整、有限、拒绝和受限权限。
- 本地照片、iCloud 照片、本地视频、iCloud 视频、Live Photo。
- 横向、纵向、超宽、超长和 HDR 媒体。
- 低电量模式、离线、后台恢复和内存警告。
- 系统删除确认、取消、外部删除和权限中途变化。

## 21. 验收标准

### AC-01 相册授权

Given 用户尚未授权，When 用户点击“开始浏览”，Then App 请求读写权限，并根据系统返回进入正确页面；App 启动本身不提前请求权限。

### AC-02 随机照片与视频

Given 可访问相册同时包含照片和视频，When 用户创建一轮，Then 队列从全部合格资源中随机产生，能展示两种媒体，且单轮 ID 不重复。

### AC-03 照片浏览

Given 当前项是照片，When 加载完成，Then 照片按比例完整展示，快速预览可被高质量结果替换。

### AC-04 视频浏览

Given 当前项是视频，When 进入该项，Then 视频默认静音播放，用户可拖动进度并切换静音；离开该项后停止播放。

### AC-05 滑动选择

Given 用户处于浏览页，When 左滑超过阈值，Then 进入下一项；When 右滑，Then 返回上一项，且已有待删除选择保持不变。

### AC-06 上滑删除

Given 用户上滑当前项超过阈值，When 动画完成，Then 当前 ID 只加入一次待删除集合并显示下一项，系统相册尚未被修改。

### AC-07 删除复核

Given 待删除集合非空，When 用户结束本轮，Then 复核页展示全部待删除资源，并允许逐项恢复。

### AC-08 系统删除

Given 用户在复核页确认，When 系统删除成功，Then 对应资源不再出现在 App 队列，统计只记录实际成功的删除；When 用户取消或系统失败，Then 队列完整保留并可重试。

### AC-09 会话恢复

Given 一轮尚未结束，When App 被终止后再次启动，Then 用户可从此前位置继续，待删除集合保持一致；已经在外部失效的资源被安全移除。

### AC-10 隐私

Given 用户使用全部首版功能，Then App 不上传媒体、不创建媒体副本、不请求相机或定位权限，删除前始终有复核和系统确认。

### AC-11 可访问性

Given 用户无法执行滑动手势，When 使用 VoiceOver 或底部按钮，Then 可以完成下一项、撤销、加入待删除和结束本轮的完整流程。

### AC-12 空与错误状态

Given 权限不可用、相册为空、iCloud 加载失败或资源被外部删除，When 发生对应状态，Then App 不崩溃、不错误删除资源，并提供明确恢复路径。

## 22. 建议工程结构

```text
Sift/
├── App/
│   ├── SiftApp.swift
│   ├── AppCoordinator.swift
│   └── DependencyContainer.swift
├── Domain/
│   ├── Models/
│   ├── Protocols/
│   ├── RandomSessionEngine.swift
│   └── SessionReducer.swift
├── Data/
│   ├── PhotoKit/
│   │   ├── PhotoLibraryClient.swift
│   │   ├── PhotoLibraryChangeMonitor.swift
│   │   └── MediaContentLoader.swift
│   ├── Persistence/
│   │   ├── HistoryStore.swift
│   │   └── PersistenceModels.swift
│   └── Settings/
├── Features/
│   ├── Permission/
│   ├── Home/
│   ├── ReviewSession/
│   ├── DeletionReview/
│   ├── Completion/
│   └── Settings/
├── Shared/
│   ├── Components/
│   ├── Haptics/
│   ├── Logging/
│   └── Resources/
├── SiftTests/
├── SiftUITests/
└── docs/
```

单个文件聚焦一个职责。界面组件只消费 ViewModel 暴露的可渲染状态和事件，不直接执行 PhotoKit 请求。

## 23. 实施顺序

1. 初始化 Xcode 工程、依赖容器、领域模型和测试 target。
2. 实现权限流程与 PhotoKit 资源获取 adapter。
3. 实现随机算法、会话 reducer 及其完整单元测试。
4. 实现首页、照片加载和随机浏览页。
5. 实现视频播放器生命周期与 iCloud 加载状态。
6. 实现手势、动画、触感、撤销和会话持久化。
7. 实现复核页、DeletionCoordinator 和系统删除流程。
8. 实现完成页、设置、空状态和错误恢复。
9. 完成可访问性、本地化、性能检查和真机验证。

每一步都必须保持工程可编译，并在进入下一步前通过对应测试。

## 24. 风险与取舍

### 系统删除确认不可自定义

PhotoKit 的系统确认属于平台安全机制，App 不能绕过，也不能保证系统弹框在所有系统版本上完全一致。设计只依赖确认结果，不依赖弹框外观。

### iCloud 媒体延迟不可预测

视频和原图可能需要网络下载。首版通过进度、取消、重试和跳过保证流程不阻塞，但不承诺固定加载时长。

### 资源大小可能只能估算

为了避免下载原始资源，完成页的释放空间可能基于可获得元数据估算。准确性不足时宁可不显示数字，也不展示虚假精确值。

### 有限权限并非完整相册

随机性只针对当前可访问集合。界面必须明确这一点，并给用户管理选择范围的入口。

### 浏览返回与删除决定分离

右滑只承担浏览导航，不隐式撤销删除决定，避免用户回看内容时意外改变清理选择。待删除状态必须在界面中可识别，并在复核页提供明确移除入口。

## 25. 完成定义

只有同时满足以下条件，首版才视为完成：

- AC-01 至 AC-12 全部通过，有对应自动测试或真机证据。
- Debug 与 Release 配置均能编译。
- Swift 单元测试和 UI 测试无失败。
- 在最低 iOS 17 和当前 iOS 真机完成权限、照片、视频、撤销、复核与删除闭环。
- Instruments 或等效诊断未发现连续浏览导致的明显播放器、观察者或图片内存泄漏。
- 用户媒体不离开设备，项目中不存在未经批准的分析、广告或上传依赖。
- 权限说明、隐私说明和实际行为一致。
- README 包含构建、测试、真机相册配置和已知限制说明。

## 26. 参考依据

- Apple PhotoKit 权限与有限照片访问：<https://developer.apple.com/documentation/photokit/delivering-an-enhanced-privacy-experience-in-your-photos-app>
- Apple PhotoKit 图片与缩略图加载：<https://developer.apple.com/documentation/photokit/loading-and-caching-assets-and-thumbnails>
- Apple `PHPhotoLibrary` 权限与变更接口：<https://developer.apple.com/documentation/photos/phphotolibrary>
- Apple `PHImageManager` 视频资源请求：<https://developer.apple.com/documentation/photos/phimagemanager>
- 体验方向参考「去留 - 照片整理与随机回顾」公开 App Store 页面：<https://apps.apple.com/cn/app/id6746814283>

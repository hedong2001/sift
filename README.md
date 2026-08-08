# PhotoClean

一个原生 iPhone 相册回顾与清理 App。它随机展示系统相册中的照片和视频，让用户通过手势快速决定保留或加入待删除列表；所有删除均在本轮复核后交由 iOS 系统确认。

## 功能概览

- 随机回顾照片和视频，优先展示尚未看过的媒体。
- 左滑查看下一项、右滑返回上一项、上滑加入待删除列表。
- 支持照片、视频和 Live Photo 播放；照片和 Live Photo 可双指缩放、拖动查看，视频提供静音和可拖动的播放进度条。
- 通过信息图标查看拍摄时间、文件名、分辨率、媒体特性、地图与可用的 EXIF 拍摄参数。
- 在删除前复核本轮选择，并使用 PhotoKit 的系统确认流程批量删除。
- 展示照片/视频数量、估算媒体空间和累计清理成果。
- 支持完整或有限照片访问权限，以及 iCloud 媒体的异步加载。

## 文档

项目文档的导航、现行规格、视觉规范、开发验证方式和维护约定见 [docs/README.md](docs/README.md)。

## 要求

- macOS 上安装完整 Xcode 16 或更高版本（当前工程使用 iOS 17 SDK）。
- iPhone 或 iOS Simulator；真实相册授权、iCloud 视频和系统删除确认必须在真机验证。

## 运行

1. 使用 Xcode 打开 `PhotoClean.xcodeproj`。
2. 在 `PhotoClean` target 选择你的 Development Team，并把 `com.example.PhotoClean` 改为唯一 Bundle Identifier。
3. 选择 iOS 17 以上的模拟器或已连接 iPhone，运行 `PhotoClean` scheme。
4. 首次进入点击“开始回顾”，按系统提示授予完整或有限照片访问权限。

## 核心操作

- 左滑：查看下一项。
- 右滑：返回上一项，不自动取消已有待删除选择。
- 上滑：加入本轮待删除队列。
- 双指缩放照片或 Live Photo；放大后可单指拖动查看，双击恢复原始大小。
- 轻点底部信息图标：查看当前媒体详情；视频额外显示静音按钮和进度条。
- “结束本轮”：进入复核；只有在复核页点击删除后，PhotoKit 才会调用系统删除确认。

## 测试

在完整 Xcode 环境执行：

```sh
xcodebuild test -project PhotoClean.xcodeproj -scheme PhotoClean -destination 'platform=iOS Simulator,name=iPhone 16'
```

`PhotoCleanTests` 与 `PhotoCleanCoreTests` 覆盖随机队列去重、未看优先、右滑返回、删除状态保持及媒体详情格式化；Xcode UI/真机测试应继续覆盖权限、iCloud 资源、Live Photo、视频进度和系统删除确认。

在仅安装 Command Line Tools 的环境中，可执行不依赖 XCTest 的核心规则验证器：

```sh
swift run PhotoCleanCoreVerifier
```

更多开发与验证说明见 [docs/development.md](docs/development.md)。

## 隐私

媒体仅通过 Apple PhotoKit 在设备本地读取和删除。工程未包含网络上传、账号、广告或分析 SDK。被删除媒体的最终保留期由系统“最近删除”相册控制。

## 当前验证状态

当前环境已安装完整 Xcode，并已在连接的 iPhone 15 Pro Max 上完成构建、个人团队签名、安装和启动。相册权限、iCloud 媒体与系统删除确认仍应在每次相关功能变更后进行真机回归。

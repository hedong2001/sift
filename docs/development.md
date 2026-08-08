# 开发与验证

## 环境

- Xcode 16 或更高版本，iOS 部署目标为 17.0。
- 真机建议用于验证照片权限、有限访问、iCloud 媒体和系统删除确认。
- `Package.swift` 仅用于在 macOS 上验证不依赖 PhotoKit 的核心领域逻辑。

如果命令行仍指向 Command Line Tools，可切换到完整 Xcode：

```sh
sudo xcode-select -s /Applications/Xcode.app/Contents/Developer
```

## Xcode 真机运行

1. 双击 `PhotoClean.xcodeproj`。
2. 在 Xcode 左侧选择蓝色 `PhotoClean` 项目，再选择 `PhotoClean` target。
3. 打开 `Signing & Capabilities`，勾选 `Automatically manage signing`，Team 选择自己的 Personal Team。
4. 用数据线或已配对的无线连接 iPhone，并在顶部运行目标中选择该设备。
5. 点击运行按钮；首次使用个人开发者签名时，按 iPhone 提示信任开发者。

Bundle Identifier 当前为 `com.hedong.PhotoClean`。复制工程给其他开发者时，应换成对方账号下唯一的标识符。

## 常用命令

在完整 Xcode 环境运行 iOS 单元测试：

```sh
xcodebuild test -project PhotoClean.xcodeproj -scheme PhotoClean -destination 'platform=iOS Simulator,name=iPhone 16'
```

在仅有 Command Line Tools 的环境运行核心规则测试：

```sh
swift test
swift run PhotoCleanCoreVerifier
```

构建真机版本但跳过签名：

```sh
xcodebuild -project PhotoClean.xcodeproj -target PhotoClean -configuration Debug -sdk iphoneos CODE_SIGNING_ALLOWED=NO build
```

使用 Xcode 已配置的团队签名构建：

```sh
xcodebuild -project PhotoClean.xcodeproj -target PhotoClean -configuration Debug -sdk iphoneos -allowProvisioningUpdates build
```

已连接设备可通过 `xcrun devicectl list devices` 查看；自动安装时使用设备标识符替换 `<DEVICE_ID>`：

```sh
xcrun devicectl device install app --device <DEVICE_ID> build/Debug-iphoneos/PhotoClean.app
xcrun devicectl device process launch --device <DEVICE_ID> com.hedong.PhotoClean
```

## 提交前检查

1. 运行与改动相匹配的测试；变更领域逻辑时至少执行 `swift test`。
2. 修改界面、PhotoKit 行为、图标或签名配置后，在 Xcode 中构建并尽可能在真机验证。
3. 变更 Live Photo、视频进度、缩放、详情元数据或地图时，应至少在真机检查本地/iCloud 媒体和带/不带位置的照片；缩放需覆盖照片与 Live Photo 的双指缩放、拖动和双击复位。
4. 不要提交 `DerivedData`、`.build`、`build`、用户工作区设置或本地 `.DS_Store` 文件。
5. 若功能、权限、隐私、视觉方向或品牌组件发生变化，同步更新根目录 `README.md` 和 `docs/product.md`。
6. 只记录具有长期复用价值的结论；阶段性计划和排错过程不进入正式文档。

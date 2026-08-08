# 开发与验证

## 环境

- Xcode 16 或更高版本，iOS 部署目标为 17.0。
- 真机建议用于验证照片权限、有限访问、iCloud 媒体和系统删除确认。
- `Package.swift` 仅用于在 macOS 上验证不依赖 PhotoKit 的核心领域逻辑。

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

## 提交前检查

1. 运行与改动相匹配的测试；变更领域逻辑时至少执行 `swift test`。
2. 修改界面、PhotoKit 行为或签名配置后，在 Xcode 中构建并尽可能在真机验证。
3. 不要提交 `DerivedData`、`.build`、`build`、用户工作区设置或本地 `.DS_Store` 文件。
4. 若功能、权限需求或隐私行为发生变化，同步更新根目录 `README.md` 和相关设计文档。

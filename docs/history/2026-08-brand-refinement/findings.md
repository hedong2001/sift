# 发现与决策

## 用户要求

- Apple 只作为美学参考，不应把界面改得与 Apple 系统页面几乎一致。
- 大卡片可以保留，界面需要有 PhotoClean 自己的品牌辨识度。
- 文档必须保留在正确目录，并更新已经存在的规范和说明。

## 审查发现

- 当前首页使用 `List`、`Section`、`LabeledContent` 组成，信息清楚但品牌表达不足，视觉上接近系统设置页。
- 上一版纯系统蓝白图标与 SF Symbols 接近，缺少独立图形母题。
- `docs/README.md` 已明确：设计规范放 `docs/design/`，实施记录放 `docs/history/YYYY-MM-<topic>/`，根目录不放临时 Markdown。
- 原 `docs/design/product-design.md`、根 `README.md` 和 `docs/plans/initial-implementation.md` 曾把右滑描述为“撤销决定”，与当前“返回上一项但保留删除选择”的实现不一致。
- 根 `README.md` 仍写“没有完整 Xcode”，但当前已经完成 Xcode 真机构建、签名、安装与启动。
- 当前右滑 reducer、单元测试、触感发生器和真机签名流程已经可用，本轮不应回退这些功能。

## 视觉方向

- 概念：相册编辑台（Gallery Desk）。
- 核心记忆点：一张深色“相册概览”大卡片，搭配抽象的叠放相片图形。
- 基础层：暖灰背景和白色内容卡；品牌层：深海军蓝、湖蓝、柔和薄荷绿；危险操作继续使用系统红。
- Apple 影响限定为：系统字体尺度、克制动效、足够留白、清晰触控目标、触感和可访问性；不复制设置页信息架构或系统 App 的专有布局。

## 文档信息架构

- `specification/`：当前有效的完整程序规格与验收基线。
- `design/`：独立视觉语言、品牌组件和界面细节，可高频迭代。
- `development/`：本地开发、构建、测试、签名和提交检查。
- `plans/`：尚有长期参考价值的实施计划；增加索引并明确状态。
- `plans/active/`：正在执行的 `task-plan / findings / progress` 工作包。
- `history/`：已完成工作包的归档证据，不作为当前规范来源。
- 根 `docs/README.md` 只做导航和维护规则，不承载具体功能说明。

## 相关文件

- `PhotoClean/Features/Views.swift`
- `PhotoClean/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png`
- `docs/specification/program-design.md`
- `docs/design/visual-language.md`
- `README.md`
- `docs/development/README.md`
- `docs/plans/README.md`
- `docs/history/README.md`

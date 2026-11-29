# AGENTS

MakeBar 是一个 macOS 菜单栏应用，用于导入 Makefile、运行 target 并查看日志。项目面向 macOS 14 及以上，使用 SwiftUI 和 AppKit。

## 协作

- 修改代码前先说明实现方案和验收方法，等维护者明确确认后开始。
- 只改动本次任务涉及的文件。注释沿用现有风格，说明关键约束或实现原因。
- 修改界面前读 [LESSONS.md](LESSONS.md) 的相关条目。可复用的交互反馈和踩坑经验记在那里。

## 代码位置

- [Sources/MakeBar](Sources/MakeBar) 管理应用生命周期、面板状态、菜单栏弹层、固定窗口和界面。
- [Sources/MakeBarCore](Sources/MakeBarCore) 包含项目与 target 模型、目录扫描、Makefile 解析和任务运行。
- [Resources/MakeBar](Resources/MakeBar) 存放图标等应用资源。[Tests/MakeBarCoreTests](Tests/MakeBarCoreTests) 覆盖解析与导入。
- [docs/architecture.md](docs/architecture.md) 记录模块边界。[project.yml](project.yml) 是 XcodeGen 的工程配置。

## 构建与验证

- 使用 Xcode 26 或更高版本及 XcodeGen。`make build` 生成工程并构建 Debug 应用，`make run` 构建后启动，`make test` 运行 Core 测试，`make project` 只生成工程。修改工程配置时编辑 `project.yml`。
- 改项目树、工具栏、搜索或日志区时，分别检查菜单栏弹层和固定窗口。涉及布局时检查窄宽度、长列表和浅色、深色外观。涉及点击区时点实际图标和留白区域。
- 验证 target 执行或日志时，使用只输出文本的临时 Makefile。提交前运行 `make build` 和 `make test`。查看 [CONTRIBUTING.md](CONTRIBUTING.md) 了解本地开发和复现样例的要求。
- 报告中区分编译、交互验证、提交和推送。遇到实机验证受限时，注明已执行的检查和待验证的操作。

## 提交

- 提交前检查 `git status` 和暂存差异，保留已有的无关改动，按功能和文档拆分提交。
- `.build/` 和 XcodeGen 生成的 `MakeBar.xcodeproj/` 属于本地产物。需要推送、打标签或发布时，按本次任务的明确授权执行。

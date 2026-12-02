# MakeBar

<p align="center">
  <img src="Resources/MakeBar/Assets.xcassets/AppIcon.appiconset/icon-128.png" width="96" alt="MakeBar 应用图标">
</p>

[English](README.md) · **简体中文**

MakeBar 是一个原生 macOS 菜单栏应用，用来集中运行多个项目的 Makefile target，并实时查看输出。

## 应用截图

**菜单栏弹层**展示项目树、Git worktree 和正在运行的 target。

<img src="docs/screenshots/menu-bar-panel.png" width="800" alt="MakeBar 菜单栏弹层，显示项目树、Git worktree 和正在运行的 run-direct">

**固定窗口**展示跨项目的星标 target 和展开的日志区。

<img src="docs/screenshots/pinned-window.png" width="800" alt="MakeBar 固定窗口，显示四个星标 target 和展开的日志区">

## 功能

- **项目树。** 单独添加 Makefile，或递归导入目录。扫描会跳过隐藏目录、依赖和构建目录，已导入的项目重启后仍会保留。可以在侧栏展开、收起目录，或点击项目行末尾的准星在 Finder 中打开所在目录。
- **Git worktree。** 按目录导入 Git 仓库的主工作树后，**Worktrees** 分组会跟随关联工作树及其 Makefile 的变化自动更新，收起面板后也会继续监控。可从分组的右键菜单或项目选项中停止监控。
- **GitHub 标识。** 有 GitHub `origin` 的项目会显示仓库所属用户或组织的头像。头像不可用时显示 GNU Make 图标。固定窗口的项目标题还可直接打开 GitHub 仓库。
- **搜索与星标。** 卡片显示 target 和 Makefile 中的 `##` 说明。按 `⌘F` 搜索名称和说明，或在菜单栏弹层筛选已加星标、正在运行的 target。「星标」汇总所有项目的收藏，重启后仍会保留。
- **并发运行与实时日志。** 多个项目的 target 可以独立启动和停止。日志区默认折叠，并记住展开状态。展开后可查看当前 target 的 stdout 和 stderr，并复制或跟随输出。应用会话内保留每个 target 最近一次运行的记录，最多保留最新的 256 KiB 日志。
- **可选运行音效。** 在「··· → 设置… → 运行音效」中分别开启或试听开始运行、运行成功和运行失败的提示音。三项默认关闭，手动停止任务时不播放提示音。
- **固定窗口与外观。** 可把面板固定为可调整大小的置顶浮窗，拖动分隔线改变侧栏宽度，并切换到项目概览。收起面板或解除固定后任务继续运行。外观默认跟随系统，也可在工具栏手动切换浅色和深色。

## 快速上手

1. 在 macOS 14 或更高版本上，从仓库根目录运行 `make run` 构建并启动应用。构建需要 Xcode 26 或更高版本及 XcodeGen。
2. 点击菜单栏里的 **M ▶**，再点击 **+** 添加 Makefile 或导入目录。
3. 选中项目，点击 target 右侧的 **▶** 运行。点击 **★** 加入「星标」，或展开底部「日志」查看输出。
4. 点击图钉打开浮窗。选中项目时，「概览」会显示当前 Makefile、工作目录和 target 数量。

## 为什么做它

我的很多项目都用 Makefile 作为统一入口，包括 Starcat、Hexo 和 Lane。以前为了运行 `build`、`run`、`project` 这类常用命令，我得为每个项目保留一个 VS Code 窗口。MakeBar 把这些入口集中到菜单栏，选中项目就能运行，也能随时查看日志。

## 工作方式

- MakeBar 静态扫描选中文件里直接书写的规则和 `.PHONY` 声明。带续行的声明和 `##` 描述会直接显示。
- 由变量展开、模式规则或 `include` 生成的 target 暂时不在扫描范围内。
- 选中的 target 使用登录 `zsh` 在 Makefile 所在目录执行。命令的标准输入是 `/dev/null`，适合构建、启动等无需交互的任务。
- 停止操作会向该任务的进程组发送终止信号。主动脱离进程组的服务仍由自身管理。

## 本地开发

需要 macOS 14 或更高版本、Xcode 26 或更高版本，以及 [XcodeGen](https://github.com/yonaskolb/XcodeGen)。

```sh
make project  # 生成 MakeBar.xcodeproj，可用 Xcode 打开
make build    # 构建 .build/xcode/Build/Products/Debug/MakeBar.app
make test     # 运行 Core 的解析和目录导入测试
make run      # 构建并启动菜单栏应用
```

### 项目结构

| 路径 | 用途 |
| --- | --- |
| `Sources/MakeBar/` | 应用生命周期、应用模型、菜单栏窗口和面板界面 |
| `Sources/MakeBarCore/` | Makefile 解析、项目模型、目录扫描、target 执行和运行状态 |
| `Resources/MakeBar/` | 应用图标和菜单栏模板图 |
| `Tests/MakeBarCoreTests/` | Core 解析和目录导入测试 |

## 参与贡献

欢迎提交问题、改进文档或发起小而聚焦的 Pull Request。本地检查和 Issue 信息请参阅 [CONTRIBUTING.md](CONTRIBUTING.md)。

MakeBar 基于 [MIT 许可](LICENSE) 发布。

独立 Makefile 使用的 GNU 头像见[图标授权说明](Resources/MakeBar/GNUHead-LICENSE.txt)。

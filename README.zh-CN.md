# MakeBar

<p align="center">
  <img src="Resources/MakeBar/Assets.xcassets/AppIcon.appiconset/icon-128.png" width="96" alt="MakeBar 应用图标">
</p>

[English](README.md) · **简体中文**

MakeBar 是一个原生 macOS 菜单栏应用，用来集中运行不同个人项目里的 Makefile target，并在同一个地方查看输出。

## 为什么做它

我的很多项目都用 Makefile 作为统一入口——Starcat、Hexo、Lane，以及一些小实验。每个项目都会暴露 `build`、`run`、`project` 这样的快捷目标，所以我不用记住长命令。问题在于这些入口分散在编辑器里：为了用 VS Code 的 Makefile 插件点击运行，我必须给每个项目保留一个独立的 VS Code 窗口。能用，但内存占用高，简单的启动动作也被拆散在多个窗口之间。

MakeBar 就是为了解决这个摩擦而做的：点一下菜单栏图标，选项目，按播放图标，日志就在旁边。它不打算替代编辑器或完整任务系统，只想给 Makefile 工作流一个很小的原生 macOS 入口。

## 功能

- 从菜单栏单独添加 Makefile 或按目录导入。扫描会跳过依赖和构建目录，已导入的项目重启后仍会保留。
- 按目录导入 Git 仓库的主工作树后，项目下的 **Worktrees** 分组会跟随工作树及其 Makefile 的变化自动更新，收起面板也会继续监控。右键该分组或在项目选项中可以停止监控。
- GitHub 项目根据 Git `origin` 显示仓库所属用户或组织的头像。没有 GitHub 远端或头像不可用时，显示 GNU Make 图标。
- 每张卡片显示 target 和 Makefile 里的 `##` 说明。按 `⌘F` 搜索，还可以在菜单栏弹层里筛选已加星标或正在运行的 target。
- 给常用 target 加星标，在一个列表里跨项目访问，重启后仍会保留。
- 多个 target 可同时运行，每个项目的运行状态相互独立。
- 实时显示 stdout 和 stderr，支持复制、跟随输出和停止。
- 可把面板固定为可调整大小的置顶浮窗；解除固定后任务继续运行。
- 直接在窗口内切换浅色和深色主题。
- 日志默认折叠；展开和收起只影响底部日志区。

<p align="center">
  <img src="Resources/MakeBar/Assets.xcassets/AppIcon.appiconset/icon-512.png" width="240" alt="MakeBar 图标：折角 Makefile 文档和字母 M">
</p>

## 使用

1. 启动 MakeBar，点击菜单栏里的 **M** 图标。
2. 点击 **+** 选择文件或目录。点击目录行任意位置可展开或折叠这一层。每个 Makefile 行尾都有一个准星，点击即可在 Finder 中打开所在目录，同时保留当前项目选择。
3. 用 target 右侧的播放和停止图标控制任务。点击星形图标后，可以在项目列表上方的「星标」里找到该任务。
4. 展开底部日志栏查看最近的 stdout 和 stderr。
5. 点击图钉打开桌面浮窗。可在「Target」和「概览」之间切换，查看 Makefile、工作目录和任务数量。拖动标题栏移动窗口，拖动边缘调整大小，拖动两栏之间的分隔线调整侧栏宽度。点击实心图钉或关闭按钮解除固定。
6. 使用太阳或月亮按钮切换浅色和深色。手动选择主题前，MakeBar 跟随系统外观。

MakeBar 在当前应用会话中保留每个 target 最近一次运行。日志最多保留 256 KiB，超出时保留最新部分。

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

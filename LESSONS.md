# LESSONS

> 2026-11-29 建立。记录 MakeBar 反复遇到的界面问题、取舍和验收方法。

## 维护方式

每条经验记录 **Rule / Reason / Evidence / Seen / Status**。`Evidence` 指向仓库里的实现或提交，`Seen` 记录已知日期或触发场景。经验被替代时，保留原条目并注明后续规则。

## 界面与交互

### L-UI-001 整行可展开和折叠

- **Rule** 目录和日志的折叠标题使用整行按钮。箭头、标题和行内留白都能点击。复制和跟随输出各自保留独立的点击区。
- **Reason** 用户会点击标题或行尾空白。只有小箭头能点时，整行看起来可操作，实际却很容易点空。
- **Evidence** [ProjectSidebar.swift](Sources/MakeBar/Views/Panel/ProjectSidebar.swift) 的 `directoryRow` 和 [RunLogView.swift](Sources/MakeBar/Views/Panel/RunLogView.swift) 的 `header`。
- **Seen** 日志区和目录分组的两轮交互反馈。
- **Status** active

### L-UI-002 滚动条避开文字和行尾按钮

- **Rule** 给覆盖式滚动条留出独立空间。用长项目列表、最窄侧栏和 macOS「始终显示滚动条」检查行尾定位按钮，确认图标可见且能点到。
- **Reason** 侧栏滚动时，滚动条会压住贴边的定位图标。只看短列表或滚动条隐藏时的截图容易漏掉问题。
- **Evidence** [ProjectSidebar.swift](Sources/MakeBar/Views/Panel/ProjectSidebar.swift) 按系统滚动条样式预留行尾空间，见提交 `0c1204c`。
- **Seen** 2026-11-29，滚动条与侧栏定位图标重叠。
- **Status** active

### L-UI-003 固定窗标题和原生按钮对齐

- **Rule** 固定窗将关闭、最小化、缩放系统按钮的垂直中心作为对齐基准。应用图标、标题和右侧操作与它们共用一条水平中线。菜单栏弹层按自己的工具栏高度布局。
- **Reason** AppKit 标题栏和 SwiftUI 工具栏各自居中时，左上角三个按钮仍可能比图标和标题高一截。
- **Evidence** [PanelController.swift](Sources/MakeBar/App/PanelController.swift) 的 `togglePin` 和 [MenuPanel.swift](Sources/MakeBar/Views/Panel/MenuPanel.swift) 的 `toolbar`，见提交 `43a36ef`。
- **Seen** 2026-11-29，固定窗左上角三个系统按钮偏高。
- **Status** active

### L-UI-004 紧凑尺寸也要保证可读

- **Rule** 常用标签和项目名使用 macOS 的语义字号，次要信息再降一级。目录图标和应用、Makefile 图标使用相近的视觉尺寸。面板采用不透底的配色。添加 Makefile、星标、运行和停止只显示图标，悬停提示和辅助功能名称说明其操作。
- **Reason** 面板太宽会吃掉桌面空间，字号和图标缩得过小也会妨碍阅读。模糊背景叠在复杂桌面上时，文字和控件更难辨认。
- **Evidence** [PanelPalette.swift](Sources/MakeBar/Views/Panel/PanelPalette.swift)、[ProjectSidebar.swift](Sources/MakeBar/Views/Panel/ProjectSidebar.swift)、[TargetCard.swift](Sources/MakeBar/Views/Panel/TargetCard.swift) 和界面改版提交 `eaaa21b`。
- **Seen** 面板宽度、背景、字号和目录图标的多轮反馈。
- **Status** active

### L-UI-005 项目树要看得出父子关系

- **Rule** 按实际目录树显示项目，用缩进和层级线表达深度。项目优先使用自己的应用图标，普通 Makefile 用 GNU Make 图标。每个项目行常显 Finder 定位按钮，打开该 Makefile 的父目录。
- **Reason** 根目录、子目录和 Makefile 名称有时相同。层级不清时，用户即使能找到同名项目，也难以确认文件位置。
- **Evidence** [MakeProjectNode.swift](Sources/MakeBarCore/MakeProjectNode.swift)、[ProjectSidebar.swift](Sources/MakeBar/Views/Panel/ProjectSidebar.swift)、[MakeProjectIcon.swift](Sources/MakeBar/Views/Panel/MakeProjectIcon.swift) 和目录导入提交 `2e6d3e3`。
- **Seen** Starcat 及其 `supports` 子目录的层级和定位入口反馈。
- **Status** active

GitHub 项目的图标规则已更新。根据 Git `origin` 显示仓库所属用户或组织的头像，无 GitHub 远端或头像加载失败时使用 GNU Make 图标。

### L-UI-006 搜索焦点由用户触发

- **Rule** 点击搜索框或按 `⌘F` 时聚焦搜索。打开弹层、固定窗口或从菜单栏唤回窗口时，项目仍可直接浏览。
- **Reason** 自动聚焦会让焦点环一直占据注意力，也会在用户决定搜索前接收键盘输入。
- **Evidence** [TargetListView.swift](Sources/MakeBar/Views/Panel/TargetListView.swift) 的搜索快捷键和 [PanelController.swift](Sources/MakeBar/App/PanelController.swift) 的首响应者处理。
- **Seen** 搜索样式及默认焦点的两轮反馈。
- **Status** active

### L-UI-007 日志展开只改变底部区域

- **Rule** 新用户的日志区默认折叠，后续记住用户选择。展开和折叠时保持窗口上沿和上方项目、target 区域的位置。日志正文继续显示原始命令输出，保留复制和跟随。
- **Reason** 用户展开日志是为了看当前任务的输出。上半部分跳动会打断定位，重排正文会增加核对和复制命令输出的难度。
- **Evidence** [MakeBarModel.swift](Sources/MakeBar/Models/MakeBarModel.swift) 的 `isLogExpanded`、[PanelController.swift](Sources/MakeBar/App/PanelController.swift) 的 `resizeLogArea` 和 [RunLogView.swift](Sources/MakeBar/Views/Panel/RunLogView.swift) 的 `logConsole`。
- **Seen** 日志默认状态、展开时布局跳动和改版后保留原始输出的反馈。
- **Status** active

## 验证

### L-VERIFY-001 分别验证菜单栏弹层和固定窗口

- **Rule** 共享面板改动要分别核对弹层和固定窗口，覆盖实际涉及的点击、滚动、窗口缩放、侧栏拖拽和浅色、深色状态。记录构建结果与实际窗口验证结果。
- **Reason** 两种窗口共用视图，但标题栏、尺寸和焦点由不同宿主管理。同一处改动在弹层正常，也可能在固定窗口出现偏差。
- **Evidence** [MenuPanel.swift](Sources/MakeBar/Views/Panel/MenuPanel.swift) 的共用面板、[PinnedProjectSplit.swift](Sources/MakeBar/Views/Panel/PinnedProjectSplit.swift) 的固定窗分隔线和界面改版提交 `eaaa21b`。
- **Seen** 固定窗的标题栏对齐、侧栏缩放和日志折叠反馈。
- **Status** active

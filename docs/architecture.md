# 架构

MakeBar 分成两个源码层。`Sources/MakeBarCore` 描述 Makefile、项目树、Git worktree 监控和 target 执行，可以脱离界面测试。`Sources/MakeBar` 负责应用生命周期、菜单栏窗口、面板视图和用户偏好。界面层通过 `MakeBarModel` 编排 Core，反向不依赖 UI。

导入 Git 主工作树后，`GitWorktreeMonitor` 通过 `git worktree list` 读取登记，并用 FSEvents 跟踪共享 Git 目录和各工作树。应用运行期间持续更新 Makefile；菜单栏弹层和固定窗口只负责展示同一份模型。

`Resources/MakeBar` 存放应用图标、菜单栏模板和第三方图标授权；`Tests/MakeBarCoreTests` 覆盖解析和导入规则。构建配置由 [project.yml](../project.yml) 生成，入口见根目录 [Makefile](../Makefile)。

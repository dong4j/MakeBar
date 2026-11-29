# 参与 MakeBar 开发

[English](README.md) · [简体中文](README.zh-CN.md)

本地开发需要 macOS、Xcode 26 或更高版本以及 XcodeGen。运行 `make run` 可生成 Xcode 工程、构建并启动应用。提交解析或导入改动前运行 `make test`。使用 Xcode 调试时，先执行 `make project`。

提交问题时，请提供 macOS 版本、复现步骤和预期行为。若问题涉及 target 解析或执行，请附上能复现问题的最小 Makefile，并移除路径、令牌等个人信息。

提交改动前，请运行 `make build`。涉及面板交互时，从菜单栏打开 MakeBar，核对相关操作。涉及命令执行时，可用只输出一行文本的 Makefile 验证运行和日志。

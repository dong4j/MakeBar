import AppKit

/// 启动没有 Dock 图标的应用，由代理维护菜单栏入口和运行任务。
@main
struct MakeBarApp {
    static func main() {
        let application = NSApplication.shared
        let delegate = MakeBarAppDelegate()
        application.delegate = delegate
        withExtendedLifetime(delegate) {
            application.run()
        }
    }
}

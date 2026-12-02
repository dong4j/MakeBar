import AppKit

/// 在整个应用会话中持有面板和任务，关闭窗口时仍可继续运行。
@MainActor
final class MakeBarAppDelegate: NSObject, NSApplicationDelegate {
    private let model = MakeBarModel()
    private var panelController: PanelController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        panelController = PanelController(model: model)
        model.startWorktreeMonitoring()
    }

    func applicationWillTerminate(_ notification: Notification) {
        model.stopAll()
    }
}

import AppKit
import SwiftUI

/// 管理同一面板的两种窗口形态，保留应用级任务和日志状态。
@MainActor
final class PanelController: NSObject, NSWindowDelegate {
    private let model: MakeBarModel
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let popover = NSPopover()
    private var pinnedPanel: NSPanel?
    private var settingsWindow: NSWindow?

    init(model: MakeBarModel) {
        self.model = model
        super.init()

        popover.behavior = .transient
        popover.appearance = preferredAppearance
        popover.contentViewController = makeContent(isPinned: false)
        popover.contentSize = MenuPanel.contentSize(for: model)

        if let button = statusItem.button {
            button.image = NSImage(named: "MenuBarIcon")
            button.image?.isTemplate = true
            button.setAccessibilityLabel("MakeBar")
            button.toolTip = "MakeBar"
            button.target = self
            button.action = #selector(togglePopover)
        }
    }

    /// 固定期间，菜单栏图标用于唤回已有浮窗。
    @objc private func togglePopover() {
        if let pinnedPanel {
            pinnedPanel.makeKeyAndOrderFront(nil)
            pinnedPanel.makeFirstResponder(nil)
        } else if popover.isShown {
            popover.performClose(nil)
        } else if let button = statusItem.button {
            popover.contentSize = MenuPanel.contentSize(for: model)
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            // 让输入框由点击或 ⌘F 获得焦点，避免 AppKit 自动选中第一个文本框。
            popover.contentViewController?.view.window?.makeFirstResponder(nil)
        }
    }

    /// 固定时沿用弹层的位置，并在浮窗出现前收起弹层，避免两个窗口重叠。
    private func togglePin() {
        if let pinnedPanel {
            pinnedPanel.close()
            return
        }

        let sourceFrame = popover.contentViewController?.view.window?.frame
        let size = MenuPanel.contentSize(for: model, isPinned: true)
        let panel = NSPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        panel.title = "MakeBar"
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isMovableByWindowBackground = true
        panel.isReleasedWhenClosed = false
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.appearance = preferredAppearance
        panel.delegate = self
        panel.layoutIfNeeded()
        // 全尺寸内容延伸到标题栏顶部，让 SwiftUI 工具栏中心与系统窗口按钮对齐。
        let toolbarHeight = panel.standardWindowButton(.closeButton).map { button in
            let buttonCenter = button.convert(button.bounds, to: nil).midY
            return (panel.frame.height - buttonCenter) * 2
        } ?? MenuPanel.defaultToolbarHeight
        panel.contentViewController = makeContent(isPinned: true, toolbarHeight: toolbarHeight)
        panel.setContentSize(size)

        if let sourceFrame, let screen = statusItem.button?.window?.screen {
            var frame = panel.frame
            frame.origin = NSPoint(x: sourceFrame.minX, y: sourceFrame.maxY - frame.height)
            panel.setFrame(panel.constrainFrameRect(frame, to: screen), display: false)
        } else {
            panel.center()
        }

        pinnedPanel = panel
        withoutPopoverAnimation { popover.close() }
        panel.makeKeyAndOrderFront(nil)
        panel.makeFirstResponder(nil)
    }

    func windowWillClose(_ notification: Notification) {
        pinnedPanel = nil
    }

    /// 两个面板都打开同一个设置窗口，保持应用偏好与当前面板的外观一致。
    private func showSettings() {
        if settingsWindow == nil {
            let content = NSHostingController(rootView: RunSoundSettings(sounds: model.runSounds))
            let window = NSWindow(contentViewController: content)
            window.title = "MakeBar 设置"
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            window.level = .floating
            window.appearance = preferredAppearance
            window.center()
            settingsWindow = window
        }
        popover.performClose(nil)
        NSApp.activate()
        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    /// 在原生拖拽时约束尺寸，给项目列表和当前日志区保留可用空间。
    func windowWillResize(_ sender: NSWindow, to frameSize: NSSize) -> NSSize {
        let minimum = sender.frameRect(
            forContentRect: NSRect(origin: .zero, size: MenuPanel.minimumContentSize(for: model))
        ).size
        return NSSize(width: max(frameSize.width, minimum.width), height: max(frameSize.height, minimum.height))
    }

    private func makeContent(
        isPinned: Bool,
        toolbarHeight: CGFloat = MenuPanel.defaultToolbarHeight
    ) -> NSHostingController<MenuPanel> {
        let content = NSHostingController(
            rootView: MenuPanel(
                model: model,
                isPinned: isPinned,
                toolbarHeight: toolbarHeight,
                onTogglePin: { [weak self] in self?.togglePin() },
                onSetDarkAppearance: { [weak self] prefersDark in self?.setDarkAppearance(prefersDark) },
                onToggleLog: { [weak self] in self?.toggleLog(isPinned: isPinned) },
                onShowSettings: { [weak self] in self?.showSettings() },
                onLogAvailabilityChange: { [weak self] hasProject in
                    self?.updateLogAvailability(hasProject, isPinned: isPinned)
                }
            )
        )
        content.sizingOptions = []
        return content
    }

    private var preferredAppearance: NSAppearance? {
        model.prefersDarkAppearance.flatMap { NSAppearance(named: $0 ? .darkAqua : .aqua) }
    }

    /// 跟随系统的菜单栏由系统着色，面板偏好只应用到对应窗口。
    private func setDarkAppearance(_ prefersDark: Bool) {
        model.prefersDarkAppearance = prefersDark
        let appearance = preferredAppearance
        popover.appearance = appearance
        pinnedPanel?.appearance = appearance
        settingsWindow?.appearance = appearance
    }

    private func toggleLog(isPinned: Bool) {
        let previousHeight = RunLogView.height(isExpanded: model.isLogExpanded)
        model.isLogExpanded.toggle()
        let newHeight = RunLogView.height(isExpanded: model.isLogExpanded)
        resizeLogArea(by: newHeight - previousHeight, isPinned: isPinned)
    }

    private func updateLogAvailability(_ hasProject: Bool, isPinned: Bool) {
        let height = RunLogView.height(isExpanded: model.isLogExpanded)
        resizeLogArea(by: hasProject ? height : -height, isPinned: isPinned)
    }

    /// 只改变窗口底边，保留手动设定的宽度、上沿和项目区域高度。
    private func resizeLogArea(by heightChange: CGFloat, isPinned: Bool) {
        guard isPinned else {
            withoutPopoverAnimation { popover.contentSize = MenuPanel.contentSize(for: model) }
            return
        }
        guard let panel = pinnedPanel else { return }
        var frame = panel.frame
        frame.origin.y -= heightChange
        frame.size.height += heightChange
        panel.setFrame(frame, display: true)
    }

    private func withoutPopoverAnimation(_ action: () -> Void) {
        let animates = popover.animates
        popover.animates = false
        defer { popover.animates = animates }
        action()
    }
}

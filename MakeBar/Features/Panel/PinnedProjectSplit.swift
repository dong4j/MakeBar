import AppKit
import SwiftUI

/// 固定窗用原生分隔线调整侧栏。首次按设计宽度布局，之后以用户拖拽的位置为准。
struct PinnedProjectSplit: NSViewControllerRepresentable {
    let model: MakeBarModel
    let initialSidebarWidth: CGFloat

    func makeNSViewController(context: Context) -> Controller {
        let sidebar = NSHostingController(rootView: ProjectSidebar(model: model, isPinned: true))
        let detail = NSHostingController(rootView: TargetListView(model: model, isPinned: true))
        return Controller(sidebar: sidebar, detail: detail, initialSidebarWidth: initialSidebarWidth)
    }

    // 两个子视图直接观察应用级模型，更新内容时无需重建承载控制器。
    func updateNSViewController(_ controller: Controller, context: Context) {}

    final class Controller: NSViewController, NSSplitViewDelegate {
        private let sidebar: NSViewController
        private let detail: NSViewController
        private let initialSidebarWidth: CGFloat
        private var didSetInitialWidth = false

        init(sidebar: NSViewController, detail: NSViewController, initialSidebarWidth: CGFloat) {
            self.sidebar = sidebar
            self.detail = detail
            self.initialSidebarWidth = initialSidebarWidth
            super.init(nibName: nil, bundle: nil)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("Use init(sidebar:detail:initialSidebarWidth:)") }

        override func loadView() {
            let splitView = NSSplitView()
            splitView.isVertical = true
            splitView.dividerStyle = .thin
            splitView.delegate = self
            addChild(sidebar)
            addChild(detail)
            splitView.addSubview(sidebar.view)
            splitView.addSubview(detail.view)
            view = splitView
        }

        func splitView(_ splitView: NSSplitView, constrainMinCoordinate proposedMinimumPosition: CGFloat, ofSubviewAt dividerIndex: Int) -> CGFloat {
            155
        }

        func splitView(_ splitView: NSSplitView, constrainMaxCoordinate proposedMaximumPosition: CGFloat, ofSubviewAt dividerIndex: Int) -> CGFloat {
            splitView.bounds.width - splitView.dividerThickness - 288
        }

        /// 首次摆好侧栏，后续窗口缩放尽量保留用户调整后的宽度。
        func splitView(_ splitView: NSSplitView, resizeSubviewsWithOldSize oldSize: NSSize) {
            let bounds = splitView.bounds
            let divider = splitView.dividerThickness
            let preferred = didSetInitialWidth ? sidebar.view.frame.width : initialSidebarWidth
            let width = min(preferred, max(155, bounds.width - divider - 288))
            sidebar.view.frame = NSRect(x: 0, y: 0, width: width, height: bounds.height)
            detail.view.frame = NSRect(x: width + divider, y: 0, width: max(0, bounds.width - width - divider), height: bounds.height)
            if bounds.width >= initialSidebarWidth + divider + 288 {
                didSetInitialWidth = true
            }
        }
    }
}

import AppKit
import SwiftUI

/// 菜单栏弹层与固定浮窗共用的项目、target 和日志界面。
struct MenuPanel: View {
    let model: MakeBarModel
    let isPinned: Bool
    let onTogglePin: () -> Void
    let onSetDarkAppearance: (Bool) -> Void
    let onToggleLog: () -> Void
    let onLogAvailabilityChange: (Bool) -> Void

    @Environment(\.colorScheme) private var colorScheme
    @State private var isImporting = false

    private static let sidebarWidth: CGFloat = 112

    var body: some View {
        VStack(spacing: 0) {
            toolbar
            Divider()
            if !model.projects.isEmpty {
                projectAndTargetLists
                    .frame(maxHeight: .infinity)
                Divider()
                RunLogView(
                    run: model.selectedRun,
                    targetName: model.selectedTargetID?.name,
                    isExpanded: model.isLogExpanded,
                    onToggle: onToggleLog
                )
            } else {
                ContentUnavailableView(
                    "还没有项目",
                    systemImage: "doc.text",
                    description: Text("添加 Makefile 或目录后，就可以在这里运行 target。")
                )
                .frame(maxHeight: .infinity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(PanelPalette.background(for: colorScheme))
        .onChange(of: model.projects.isEmpty) { _, isEmpty in
            onLogAvailabilityChange(!isEmpty)
        }
    }

    /// 固定窗口使用系统分隔线，给右侧搜索框和操作按钮留出空间。
    @ViewBuilder
    private var projectAndTargetLists: some View {
        if isPinned {
            HSplitView {
                ProjectSidebar(model: model).frame(minWidth: 96, idealWidth: Self.sidebarWidth)
                TargetListView(model: model)
                    .frame(minWidth: 244)
                    .layoutPriority(1)
            }
        } else {
            HStack(spacing: 0) {
                ProjectSidebar(model: model).frame(width: Self.sidebarWidth)
                Divider()
                TargetListView(model: model)
            }
        }
    }

    static func contentSize(for model: MakeBarModel) -> CGSize {
        let upperHeight: CGFloat = model.projects.isEmpty ? 260 : 240
        return CGSize(width: 420, height: upperHeight + visibleLogHeight(for: model))
    }

    static func minimumContentSize(for model: MakeBarModel) -> CGSize {
        CGSize(width: 380, height: 186 + visibleLogHeight(for: model))
    }

    private static func visibleLogHeight(for model: MakeBarModel) -> CGFloat {
        guard !model.projects.isEmpty else { return 0 }
        return RunLogView.height(isExpanded: model.isLogExpanded)
    }

    private var toolbar: some View {
        HStack(spacing: 8) {
            Label {
                Text("MakeBar")
            } icon: {
                Image(decorative: "MenuBarIcon")
            }
            .font(.headline)
            .accessibilityAddTraits(.isHeader)
            Spacer()
            Button("添加 Makefile 或目录", systemImage: "plus", action: showMakefilePicker)
                .labelStyle(.iconOnly)
                .help("添加 Makefile 或目录")
                .disabled(isImporting)
            Button(
                isPinned ? "取消固定" : "固定到桌面",
                systemImage: isPinned ? "pin.fill" : "pin",
                action: onTogglePin
            )
            .labelStyle(.iconOnly)
            .help(isPinned ? "取消固定" : "固定到桌面")
            themeButton
            Menu {
                Button("刷新 Target", systemImage: "arrow.clockwise", action: model.reloadTargets)
                    .disabled(model.selection == nil)
                Button("移除项目", systemImage: "minus.circle", action: model.removeSelectedProject)
                    .disabled(!model.canRemoveSelectedProject)
                Divider()
                Button("退出 MakeBar", systemImage: "power") {
                    NSApp.terminate(nil)
                }
            } label: {
                Label("项目选项", systemImage: "ellipsis.circle")
                    .labelStyle(.iconOnly)
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
        }
        .controlSize(.small)
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(PanelPalette.toolbar(for: colorScheme))
    }

    private var themeButton: some View {
        let isDark = model.prefersDarkAppearance ?? (colorScheme == .dark)
        let title = isDark ? "切换到浅色" : "切换到深色"
        return Button(title, systemImage: isDark ? "sun.max" : "moon") {
            onSetDarkAppearance(!isDark)
        }
        .labelStyle(.iconOnly)
        .help(title)
    }

    /// 同一个选取器接受自定义 Makefile 和可扫描的项目目录。
    private func showMakefilePicker() {
        let panel = NSOpenPanel()
        panel.title = "添加 Makefile 或目录"
        panel.prompt = "添加"
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        NSApp.activate()
        panel.begin { response in
            guard response == .OK else { return }
            let locations = panel.urls
            isImporting = true
            Task {
                let hasMakefiles = await model.importLocations(locations)
                isImporting = false
                if !hasMakefiles {
                    let alert = NSAlert()
                    alert.messageText = "没有找到 Makefile"
                    alert.informativeText = "请选择包含 Makefile 的目录，或直接添加文件。"
                    alert.addButton(withTitle: "好")
                    alert.runModal()
                }
            }
        }
    }
}

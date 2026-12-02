import AppKit
import SwiftUI

/// 菜单栏弹层与固定浮窗共用的项目、target 和日志界面。
struct MenuPanel: View {
    let model: MakeBarModel
    let isPinned: Bool
    let toolbarHeight: CGFloat
    let onTogglePin: () -> Void
    let onSetDarkAppearance: (Bool) -> Void
    let onToggleLog: () -> Void
    let onLogAvailabilityChange: (Bool) -> Void

    @Environment(\.colorScheme) private var colorScheme
    @State private var isImporting = false

    private static let sidebarWidth: CGFloat = 232
    static let defaultToolbarHeight: CGFloat = 43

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
                    model.isMonitoringWorktrees ? "正在监控工作树" : "还没有项目",
                    systemImage: model.isMonitoringWorktrees ? "folder" : "doc.text",
                    description: model.isMonitoringWorktrees
                        ? Text("工作树中出现 Makefile 后，会自动显示在这里。")
                        : Text("添加 Makefile 或目录后，就可以在这里运行 target。")
                )
                .frame(maxHeight: .infinity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(PanelPalette.background(for: colorScheme))
        .ignoresSafeArea(.container, edges: isPinned ? .top : [])
        .tint(PanelPalette.accent(for: colorScheme))
        .onChange(of: model.projects.isEmpty) { _, isEmpty in
            onLogAvailabilityChange(!isEmpty)
        }
    }

    /// 固定窗口使用系统分隔线，给右侧搜索框和操作按钮留出空间。
    @ViewBuilder
    private var projectAndTargetLists: some View {
        if isPinned {
            PinnedProjectSplit(model: model, initialSidebarWidth: Self.sidebarWidth)
        } else {
            HStack(spacing: 0) {
                ProjectSidebar(model: model, isPinned: false).frame(width: Self.sidebarWidth)
                Divider()
                TargetListView(model: model, isPinned: false)
            }
        }
    }

    static func contentSize(for model: MakeBarModel, isPinned: Bool = false) -> CGSize {
        let upperHeight: CGFloat = 360
        return CGSize(width: isPinned ? 690 : 652, height: upperHeight + visibleLogHeight(for: model))
    }

    static func minimumContentSize(for model: MakeBarModel) -> CGSize {
        CGSize(width: 450, height: 224 + visibleLogHeight(for: model))
    }

    private static func visibleLogHeight(for model: MakeBarModel) -> CGFloat {
        guard !model.projects.isEmpty else { return 0 }
        return RunLogView.height(isExpanded: model.isLogExpanded)
    }

    private var toolbar: some View {
        HStack(spacing: 7) {
            Label {
                Text("MakeBar").font(.title3.weight(.bold))
            } icon: {
                Text(verbatim: "M")
                    .font(.system(size: 14, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(width: 22, height: 22)
                    .background(Color(white: 0.13), in: RoundedRectangle(cornerRadius: 5))
            }
            .accessibilityAddTraits(.isHeader)
            if !isPinned {
                Text("构建 · 运行 · 管理 Makefile")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            toolbarButton("添加 Makefile 或目录", symbol: "plus", action: showMakefilePicker)
                .disabled(isImporting)
            toolbarButton(
                isPinned ? "取消固定" : "固定到桌面",
                symbol: isPinned ? "pin.fill" : "pin",
                emphasized: isPinned,
                action: onTogglePin
            )
            themeButton
            Menu {
                Button("刷新 Target", systemImage: "arrow.clockwise", action: model.reloadTargets)
                    .disabled(model.selection == nil)
                if let repository = model.selectedProject.flatMap(model.monitoredRepository) {
                    Button("停止监控工作树", systemImage: "eye.slash") {
                        model.stopMonitoringWorktrees(in: repository)
                    }
                }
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
        .padding(.leading, isPinned ? 76 : 16)
        .padding(.trailing, 13)
        .frame(height: toolbarHeight)
        .background(PanelPalette.toolbar(for: colorScheme))
    }

    private var themeButton: some View {
        let isDark = model.prefersDarkAppearance ?? (colorScheme == .dark)
        let title = isDark ? "切换到浅色" : "切换到深色"
        return toolbarButton(title, symbol: isDark ? "sun.max" : "moon") {
            onSetDarkAppearance(!isDark)
        }
    }

    private func toolbarButton(_ title: String, symbol: String, emphasized: Bool = false, action: @escaping () -> Void) -> some View {
        let accent = PanelPalette.accent(for: colorScheme)
        return Button(action: action) {
            Label(title, systemImage: symbol)
                .labelStyle(.iconOnly)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(emphasized ? accent : Color.primary)
                .frame(width: 33, height: 25)
                .background(emphasized ? accent.opacity(0.17) : .primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 7))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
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

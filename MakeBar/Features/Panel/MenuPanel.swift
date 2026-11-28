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

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(spacing: 0) {
            toolbar
            Divider()
            if let project = model.selectedProject {
                HStack(spacing: 0) {
                    projectList
                        .frame(minWidth: 120, idealWidth: 144, maxWidth: isPinned ? 180 : 144)
                    Divider()
                    TargetListView(project: project, model: model)
                }
                .frame(maxHeight: .infinity)
                Divider()
                RunLogView(
                    run: model.selectedRun,
                    targetName: model.selectedTargetName,
                    isExpanded: model.isLogExpanded,
                    onToggle: onToggleLog
                )
            } else {
                ContentUnavailableView(
                    "还没有项目",
                    systemImage: "doc.text",
                    description: Text("添加 Makefile 后，就可以在这里运行 target。")
                )
                .frame(maxHeight: .infinity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(PanelPalette.background(for: colorScheme))
        .onChange(of: model.selectedProject != nil) { _, hasProject in
            onLogAvailabilityChange(hasProject)
        }
    }

    static func contentSize(for model: MakeBarModel) -> CGSize {
        let upperHeight: CGFloat = model.selectedProject == nil ? 280 : 300
        return CGSize(width: 480, height: upperHeight + visibleLogHeight(for: model))
    }

    static func minimumContentSize(for model: MakeBarModel) -> CGSize {
        CGSize(width: 420, height: 230 + visibleLogHeight(for: model))
    }

    private static func visibleLogHeight(for model: MakeBarModel) -> CGFloat {
        guard model.selectedProject != nil else { return 0 }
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
            Button("添加 Makefile", systemImage: "plus", action: showMakefilePicker)
            Button(
                isPinned ? "取消固定" : "固定到桌面",
                systemImage: isPinned ? "pin.fill" : "pin",
                action: onTogglePin
            )
            .labelStyle(.iconOnly)
            .foregroundStyle(isPinned ? Color.accentColor : Color.primary)
            .help(isPinned ? "取消固定" : "固定到桌面")
            themeButton
            Menu {
                Button("刷新 Target", systemImage: "arrow.clockwise", action: model.reloadTargets)
                    .disabled(model.selectedProject == nil)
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
        .padding(.vertical, 10)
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

    private var projectList: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("项目")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.leading, 9)
                .accessibilityAddTraits(.isHeader)

            ScrollView {
                VStack(spacing: 3) {
                    ForEach(model.projects) { project in
                        projectRow(project)
                    }
                }
            }
        }
        .padding(8)
        .background(PanelPalette.sidebar(for: colorScheme))
    }

    private func projectRow(_ project: MakeProject) -> some View {
        let selected = project.id == model.selectedProjectID
        let runningCount = model.activeRunCount(in: project)
        return Button {
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.15)) {
                model.selectProject(project)
            }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "folder")
                    .foregroundStyle(selected ? Color.accentColor : .secondary)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: project.name)
                        .font(.subheadline.weight(selected ? .semibold : .regular))
                        .lineLimit(1)
                    Text(verbatim: project.fileURL.lastPathComponent)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                if runningCount > 0 {
                    Label("\(runningCount)", systemImage: "play.circle.fill")
                        .labelStyle(.titleAndIcon)
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(PanelPalette.activity(for: colorScheme))
                        .accessibilityLabel("\(runningCount) 个运行中的任务")
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 8)
            .background(
                selected ? PanelPalette.selection(for: colorScheme) : .clear,
                in: RoundedRectangle(cornerRadius: 7)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .help(project.displayPath)
    }

    /// 系统选取器接受无扩展名的 Makefile 和自定义文件名。
    private func showMakefilePicker() {
        let panel = NSOpenPanel()
        panel.title = "添加 Makefile"
        panel.prompt = "添加"
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        NSApp.activate()
        panel.begin { response in
            guard response == .OK else { return }
            model.addMakefiles(panel.urls)
        }
    }
}

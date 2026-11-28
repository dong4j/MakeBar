import AppKit
import SwiftUI

/// 在同一侧栏展示星标入口、导入的目录树和独立 Makefile。
struct ProjectSidebar: View {
    let model: MakeBarModel

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @State private var hoveredProjectID: MakeProject.ID?

    private static let iconWidth: CGFloat = 16
    private static let rowInset: CGFloat = 8

    var body: some View {
        let projectsPerDirectory = Dictionary(model.projects.map { ($0.directoryURL, 1) }, uniquingKeysWith: +)
        VStack(alignment: .leading, spacing: 6) {
            starredRow
            HStack(spacing: 8) {
                sidebarIcon("folder")
                Text("项目")
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, Self.rowInset)
            .accessibilityAddTraits(.isHeader)

            ScrollView {
                VStack(alignment: .leading, spacing: 3) {
                    OutlineGroup(model.projectTree, children: \.children) { node in
                        switch node {
                        case let .directory(url, _):
                            directoryLabel(url)
                        case let .project(project):
                            projectRow(project, usesFilename: projectsPerDirectory[project.directoryURL, default: 1] > 1)
                        }
                    }
                }
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(PanelPalette.sidebar(for: colorScheme))
    }

    private var starredRow: some View {
        let selected = model.selection == .starred
        return sidebarRow(selected: selected, action: model.selectStarredTargets) {
            HStack(spacing: 8) {
                sidebarIcon(selected ? "star.fill" : "star")
                    .foregroundStyle(selected ? Color.accentColor : .secondary)
                Text("星标")
                    .font(.subheadline.weight(selected ? .semibold : .regular))
            }
        }
    }

    private func directoryLabel(_ directory: URL) -> some View {
        Label {
            Text(verbatim: directory.lastPathComponent)
                .lineLimit(1)
        } icon: {
            Image(systemName: "folder")
                .accessibilityHidden(true)
        }
        .font(.caption.weight(.medium))
        .foregroundStyle(.secondary)
        .help((directory.path as NSString).abbreviatingWithTildeInPath)
    }

    private func projectRow(_ project: MakeProject, usesFilename: Bool) -> some View {
        let selected = model.selection == .project(project.id)
        let runningCount = model.activeRunCount(in: project)
        let fileName = project.fileURL.lastPathComponent
        let title = !usesFilename && MakefileDirectoryScanner.isStandardName(fileName) ? project.name : fileName

        return sidebarRow(selected: selected, action: { model.selectProject(project) }) {
            HStack(spacing: 4) {
                MakeProjectIcon(project: project)
                    .frame(width: Self.iconWidth, height: Self.iconWidth)
                Text(verbatim: title)
                    .font(.subheadline.weight(selected ? .semibold : .regular))
                    .lineLimit(1)
                    .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
                if runningCount > 0 {
                    Label("\(runningCount)", systemImage: "play.circle.fill")
                        .labelStyle(.titleAndIcon)
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .fixedSize()
                        .accessibilityLabel("\(runningCount) 个运行中的任务")
                }
            }
            .help(project.displayPath)
        } accessory: {
            if selected || hoveredProjectID == project.id {
                Button {
                    NSWorkspace.shared.open(project.directoryURL)
                } label: {
                    Label("在 Finder 中打开 \(title) 所在目录", systemImage: "folder")
                        .labelStyle(.iconOnly)
                        .frame(width: 20, height: 22)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("在 Finder 中打开所在目录")
                .padding(.trailing, 2)
            }
        }
        .contentShape(Rectangle())
        .onHover { hovering in
            if hovering {
                hoveredProjectID = project.id
            } else if hoveredProjectID == project.id {
                hoveredProjectID = nil
            }
        }
    }

    private func sidebarIcon(_ name: String) -> some View {
        Image(systemName: name)
            .frame(width: Self.iconWidth)
            .accessibilityHidden(true)
    }

    /// 同一高亮背景里的两个按钮各自响应点击，打开目录时保留当前项目选择。
    private func sidebarRow<Content: View, Accessory: View>(
        selected: Bool,
        action: @escaping () -> Void,
        @ViewBuilder content: () -> Content,
        @ViewBuilder accessory: () -> Accessory = { EmptyView() }
    ) -> some View {
        HStack(spacing: 0) {
            Button {
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.15), action)
            } label: {
                content()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, Self.rowInset)
                    .padding(.trailing, 2)
                    .padding(.vertical, 6)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(selected ? .isSelected : [])
            accessory()
        }
        .background(
            selected ? Color.accentColor.opacity(0.14) : .clear,
            in: RoundedRectangle(cornerRadius: 7)
        )
    }
}

import AppKit
import SwiftUI
import MakeBarCore

/// 弹层和固定窗口使用同一棵目录树，行首表示深度，行尾定位到对应的 Makefile。
struct ProjectSidebar: View {
    let model: MakeBarModel
    let isPinned: Bool
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var scrollerStyle = NSScroller.preferredScrollerStyle

    private let iconSize: CGFloat = 19
    private let indent: CGFloat = 13

    var body: some View {
        let counts = model.filesPerDirectory
        VStack(alignment: .leading, spacing: 2) {
            Button(action: model.selectStarredTargets) {
                sectionLabel("星标", symbol: model.selection == .starred ? "star.fill" : "star", count: model.starredTargetCount)
            }
            .background(selectionColor(model.selection == .starred), in: RoundedRectangle(cornerRadius: 7))
            .accessibilityAddTraits(model.selection == .starred ? .isSelected : [])

            sectionLabel("项目", symbol: "square.3.layers.3d", count: model.projects.count)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 1) {
                    ForEach(MakeProjectNode.visibleRows(in: model.projectTree, collapsed: model.collapsedDirectories)) { row in
                        switch row.node {
                        case let .directory(url, _):
                            directoryRow(row.id, title: url.lastPathComponent, location: url, depth: row.depth)
                        case let .worktrees(url, _):
                            directoryRow(row.id, title: "Worktrees", location: url, depth: row.depth)
                                .contextMenu {
                                    Button("停止监控工作树") { model.stopMonitoringWorktrees(in: url) }
                                }
                        case let .project(project):
                            let title = project.title(filesInDirectory: counts[project.directoryURL, default: 1])
                            projectRow(project, title: title, depth: row.depth)
                        }
                    }
                }
                .padding(.vertical, 3)
                // 常显滚动条由 AppKit 占位，只有覆盖式滚动条需要在内容里留出整条点击区。
                .padding(.trailing, scrollerStyle == .overlay ? NSScroller.scrollerWidth(for: .regular, scrollerStyle: .overlay) : 0)
            }
            .onReceive(NotificationCenter.default.publisher(for: NSScroller.preferredScrollerStyleDidChangeNotification)) { _ in
                scrollerStyle = NSScroller.preferredScrollerStyle
            }
        }
        .buttonStyle(.plain)
        .padding(8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(PanelPalette.sidebar(for: scheme))
    }

    private var animation: Animation? { reduceMotion ? nil : .easeInOut(duration: 0.15) }

    private func sectionLabel(_ title: LocalizedStringKey, symbol: String, count: Int) -> some View {
        HStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .medium))
                .frame(width: iconSize)
                .accessibilityHidden(true)
            Text(title).font(.body.weight(.semibold))
            Spacer(minLength: 2)
            Text(verbatim: "\(count)")
                .font(.callout.monospacedDigit().weight(.medium))
                .padding(.horizontal, 6)
                .background(.primary.opacity(0.07), in: Capsule())
        }
        .padding(.horizontal, 8)
        .frame(height: 29)
        .contentShape(Rectangle())
    }

    /// 缩进也在点击区域内，整行共同控制目录的展开状态。
    private func directoryRow(_ id: MakeProjectNode.ID, title: String, location: URL, depth: Int) -> some View {
        let collapsed = model.collapsedDirectories.contains(id)
        return Button {
            withAnimation(animation) {
                if collapsed { model.collapsedDirectories.remove(id) } else { model.collapsedDirectories.insert(id) }
            }
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .rotationEffect(.degrees(collapsed ? 0 : 90))
                    .frame(width: 10)
                Image(systemName: "folder")
                    .resizable().scaledToFit()
                    .frame(width: iconSize, height: iconSize)
                Text(verbatim: title)
                    .font(.body.weight(.medium))
                    .lineLimit(1)
                    .padding(.leading, 2)
            }
            .foregroundStyle(.secondary)
            .padding(.leading, 4 + CGFloat(depth) * indent)
            .frame(maxWidth: .infinity, minHeight: 28, alignment: .leading)
            .contentShape(Rectangle())
        }
        .background { guides(depth) }
        .accessibilityLabel(Text(verbatim: title))
        .accessibilityValue(collapsed ? "已收起" : "已展开")
        .help((location.path as NSString).abbreviatingWithTildeInPath)
    }

    /// 选择和 Finder 定位各有独立的点击区域，运行数跟随所属项目。
    private func projectRow(_ project: MakeProject, title: String, depth: Int) -> some View {
        let selected = model.selection == .project(project.id)
        let active = model.activeRunCount(in: project)
        return HStack(spacing: 0) {
            Button {
                model.selectProject(project)
            } label: {
                HStack(spacing: 6) {
                    MakeProjectIcon(project: project)
                        .frame(width: iconSize, height: iconSize)
                    Text(verbatim: title)
                        .font(.body.weight(selected ? .semibold : .regular))
                        .lineLimit(1)
                        .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
                    if active > 0 {
                        Label("\(active)", systemImage: "play.fill")
                            .font(.caption.monospacedDigit())
                            .fixedSize()
                            .accessibilityLabel("\(active) 个运行中的任务")
                    }
                }
                .padding(.leading, 18 + CGFloat(depth) * indent)
                .frame(maxWidth: .infinity, minHeight: 28, alignment: .leading)
                .contentShape(Rectangle())
            }
            .help(project.displayPath)
            .accessibilityAddTraits(selected ? .isSelected : [])
            Button {
                NSWorkspace.shared.open(project.directoryURL)
            } label: {
                Label("在 Finder 中打开 \(title) 所在目录", systemImage: "scope")
                    .labelStyle(.iconOnly)
                    .font(.body.weight(.medium))
                    .frame(width: 25, height: 28)
                    .contentShape(Rectangle())
            }
            .foregroundStyle(selected && isPinned ? Color.white : .secondary)
            .help("在 Finder 中打开所在目录")
        }
        .foregroundStyle(selected && isPinned ? Color.white : .primary)
        .background { guides(depth) }
        .background(
            selected && isPinned ? Color(red: 0.41, green: 0.34, blue: 0.79) : selectionColor(selected),
            in: RoundedRectangle(cornerRadius: 7)
        )
    }

    private func selectionColor(_ selected: Bool) -> Color {
        selected ? PanelPalette.accent(for: scheme).opacity(0.17) : .clear
    }

    /// 层级线连接同一父目录下的行，辅助辨认被截断的长项目名。
    private func guides(_ depth: Int) -> some View {
        Canvas { context, size in
            for level in 0..<depth {
                let offset = 9 + CGFloat(level) * indent
                var path = Path()
                path.move(to: CGPoint(x: offset, y: 0))
                path.addLine(to: CGPoint(x: offset, y: size.height))
                context.stroke(path, with: .color(.secondary.opacity(0.21)), lineWidth: 1)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

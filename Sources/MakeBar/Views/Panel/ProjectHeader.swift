import SwiftUI
import MakeBarCore

/// 用项目的实际图标和导入路径标识当前列表，星标分组沿用相同的标题布局。
struct ProjectHeader: View {
    let model: MakeBarModel
    let count: Int
    let isPinned: Bool
    @Environment(\.colorScheme) private var scheme
    @State private var repositoryURL: URL?

    var body: some View {
        let project = model.selectedProject
        let accent = PanelPalette.accent(for: scheme)
        HStack(spacing: 10) {
            Group {
                if let project {
                    MakeProjectIcon(project: project)
                } else {
                    Image(systemName: "star.fill").resizable().scaledToFit().foregroundStyle(accent)
                }
            }
            .padding(5)
            .frame(width: 39, height: 39)
            .background(PanelPalette.card(for: scheme), in: RoundedRectangle(cornerRadius: 10))
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 7) {
                    Text(verbatim: project.map { $0.title(filesInDirectory: model.filesPerDirectory[$0.directoryURL, default: 1]) } ?? "星标")
                        .font(.title3.weight(.bold))
                        .lineLimit(1)
                        .accessibilityAddTraits(.isHeader)
                    if isPinned, let repositoryURL {
                        Link(destination: repositoryURL) {
                            Label("打开 GitHub 仓库", systemImage: "arrow.up.right.square")
                                .labelStyle(.iconOnly)
                        }
                        .foregroundStyle(.secondary)
                        .help(repositoryURL.absoluteString)
                    }
                    Spacer(minLength: 2)
                    if !isPinned {
                        Text("\(count) 个目标")
                            .font(.callout.weight(.medium))
                            .foregroundStyle(accent)
                            .padding(.horizontal, 7).padding(.vertical, 3)
                            .background(accent.opacity(0.10), in: Capsule())
                            .fixedSize()
                    }
                }
                Label {
                    Text(verbatim: project.map(model.directoryTrail) ?? "所有项目的星标 target")
                        .lineLimit(1).truncationMode(.middle)
                } icon: {
                    Image(systemName: project == nil ? "star" : "folder")
                }
                .font(.callout)
                .foregroundStyle(.secondary)
            }
            .help(project?.displayPath ?? "所有项目的星标 target")
        }
        .padding(.horizontal, 13)
        .frame(maxWidth: .infinity, minHeight: 66, alignment: .leading)
        .background {
            LinearGradient(colors: [PanelPalette.card(for: scheme), PanelPalette.sidebar(for: scheme)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
                .overlay {
                    Canvas { context, size in
                        let width = size.width, height = size.height
                        var wave = Path()
                        wave.move(to: CGPoint(x: width * 0.46, y: height))
                        wave.addCurve(to: CGPoint(x: width, y: 0),
                                      control1: CGPoint(x: width * 0.72, y: height * 0.2),
                                      control2: CGPoint(x: width * 0.82, y: height * 1.15))
                        wave.addLine(to: CGPoint(x: width, y: height))
                        wave.closeSubpath()
                        context.fill(wave, with: .color(accent.opacity(0.12)))
                    }
                }
        }
        .clipShape(RoundedRectangle(cornerRadius: isPinned ? 0 : 11))
        .padding(isPinned ? 0 : 8)
        .task(id: project?.id) {
            repositoryURL = nil
            guard isPinned, let project else { return }
            let url = await project.gitHubURL()
            if !Task.isCancelled { repositoryURL = url }
        }
    }
}

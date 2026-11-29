import SwiftUI
import MakeBarCore

/// 把选择、星标和运行放在独立点击区。描述优先取自 Makefile 的注释。
struct TargetCard: View {
    let model: MakeBarModel
    let entry: ProjectTarget
    let isPinned: Bool
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let name = entry.target.name
        let selected = model.selectedTargetID == entry.id
        let phase = model.recentRun(for: entry)?.phase
        let active = phase?.isActive == true
        let starred = model.isStarred(entry)
        let inStarred = model.selection == .starred
        let actionLabel = inStarred ? "\(entry.project.name) 的 \(name)" : name
        let accent = PanelPalette.accent(for: scheme)
        let badge = symbol(for: name)
        let note = entry.target.note
        let detail = inStarred ? [entry.project.name, note].compactMap { $0 }.joined(separator: " · ") : note

        HStack(spacing: 6) {
            Button {
                model.selectTarget(entry)
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: badge.name)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(badge.color)
                        .frame(width: 31, height: 31)
                        .background(badge.color.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(verbatim: name).font(.body.weight(.semibold)).lineLimit(1)
                        if let detail {
                            Text(verbatim: detail).font(.callout).foregroundStyle(.secondary).lineLimit(1)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .accessibilityAddTraits(selected ? .isSelected : [])
            .help(inStarred ? entry.project.displayPath : detail ?? name)
            if let phase {
                Text(verbatim: phase.label).font(.callout).foregroundStyle(.secondary).lineLimit(1)
            }
            Button {
                model.toggleStar(entry)
            } label: {
                Label("\(starred ? "取消星标" : "添加星标") \(actionLabel)", systemImage: starred ? "star.fill" : "star")
                    .labelStyle(.iconOnly)
                    .frame(width: 23, height: 27)
                    .contentShape(Rectangle())
            }
            .foregroundStyle(starred ? accent : .secondary)
            .help(starred ? "取消星标" : "添加星标")
            Button {
                if active { model.stop(entry) } else { model.run(entry) }
            } label: {
                Label("\(active ? "停止" : "运行") \(actionLabel)", systemImage: active ? "stop.fill" : "play.fill")
                    .labelStyle(.iconOnly)
                    .frame(width: 35, height: 26)
                    .background(accent.opacity(0.11), in: RoundedRectangle(cornerRadius: 7))
                    .contentShape(Rectangle())
            }
            .disabled(active ? phase == .stopping : !model.canRun(entry))
            .help(active ? "停止" : model.canRun(entry) ? "运行" : "在 Makefile 中找不到此 target")
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background(PanelPalette.card(for: scheme), in: RoundedRectangle(cornerRadius: 11))
        .overlay {
            RoundedRectangle(cornerRadius: 11)
                .fill(selected ? accent.opacity(0.07) : .clear)
                .strokeBorder(selected ? accent.opacity(0.38) : Color.secondary.opacity(0.16))
                .allowsHitTesting(false)
        }
    }

    /// 常见 target 用易扫读的图形区分，自定义名称保留通用的命令图标。
    private func symbol(for name: String) -> (name: String, color: Color) {
        switch name.lowercased().split(whereSeparator: { "-_/.".contains($0) }).first {
        case "test", "lint", "check", "verify":
            isPinned ? ("checkmark.square.fill", .green) : ("chevron.left.forwardslash.chevron.right", .blue)
        case "bench", "benchmark", "profile":
            isPinned ? ("speedometer", .orange) : ("flask", .purple)
        case "run", "serve", "start", "dev":
            isPinned ? ("play.rectangle", .blue) : ("play", .green)
        case "build", "compile", "package":
            ("hammer", .orange)
        default:
            ("terminal", .indigo)
        }
    }
}

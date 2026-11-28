import SwiftUI

/// 当前项目的 target 列表。选中一行查看日志，右侧按钮控制运行。
struct TargetListView: View {
    let project: MakeProject
    let model: MakeBarModel

    @Environment(\.colorScheme) private var colorScheme
    @State private var query = ""

    var body: some View {
        let targets = model.targets
        let matchingTargets = filteredTargets(targets)
        VStack(spacing: 0) {
            header(targetCount: targets.count)

            if let error = model.loadError {
                Label(error, systemImage: "exclamationmark.triangle")
                    .font(.caption)
                    .foregroundStyle(PanelPalette.warning(for: colorScheme))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 6)
            }

            if matchingTargets.isEmpty {
                Text(model.loadError == nil && targets.isEmpty ? "没有可显示的 target" : emptySearchMessage)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 3) {
                        ForEach(matchingTargets) { target in
                            targetRow(target)
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.bottom, 8)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onChange(of: project.id) {
            query = ""
        }
    }

    private var emptySearchMessage: String {
        model.loadError == nil ? "没有符合搜索条件的 target" : "请检查文件路径后刷新"
    }

    private func header(targetCount: Int) -> some View {
        HStack(spacing: 6) {
            Text(verbatim: project.name)
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
                .accessibilityAddTraits(.isHeader)
                .help(project.displayPath)
            Text("\(targetCount) 个")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize()
            Spacer(minLength: 0)
            TextField("搜索 target", text: $query)
                .controlSize(.small)
                .frame(minWidth: 84, idealWidth: 112, maxWidth: 150)
                .disabled(targetCount == 0)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
    }

    private func filteredTargets(_ targets: [MakeTarget]) -> [MakeTarget] {
        guard !query.isEmpty else { return targets }
        return targets.filter {
            $0.name.localizedCaseInsensitiveContains(query)
                || $0.note?.localizedCaseInsensitiveContains(query) == true
        }
    }

    private func targetRow(_ target: MakeTarget) -> some View {
        let phase = model.recentRun(for: target)?.phase
        let selected = model.selectedTargetName == target.name

        return HStack(spacing: 8) {
            Button {
                model.selectTarget(target)
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: target.name)
                        .font(.system(.subheadline, design: .monospaced).weight(.medium))
                        .lineLimit(1)
                    if let note = target.note {
                        Text(verbatim: note)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(target.note ?? target.name)
            .accessibilityAddTraits(selected ? .isSelected : [])

            if let phase {
                Text(verbatim: phase.label)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(phase == .stopping ? PanelPalette.warning(for: colorScheme) : phase.isActive ? PanelPalette.activity(for: colorScheme) : Color.secondary)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 3)
                    .background(PanelPalette.surface(for: colorScheme), in: Capsule())
            }

            if phase?.isActive == true {
                Button("停止", systemImage: "stop.fill") {
                    model.stop(target)
                }
                .disabled(phase == .stopping)
                .tint(PanelPalette.warning(for: colorScheme))
                .accessibilityLabel("停止 \(target.name)")
            } else {
                Button("运行", systemImage: "play.fill") {
                    model.run(target)
                }
                .tint(PanelPalette.activity(for: colorScheme))
                .accessibilityLabel("运行 \(target.name)")
            }
        }
        .controlSize(.small)
        .padding(.horizontal, 7)
        .padding(.vertical, 7)
        .background(
            selected ? PanelPalette.selection(for: colorScheme) : PanelPalette.surface(for: colorScheme),
            in: RoundedRectangle(cornerRadius: 6)
        )
    }
}

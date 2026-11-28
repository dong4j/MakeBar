import SwiftUI

/// 项目和星标分组共用的 target 列表，选中一行即可查看日志。
struct TargetListView: View {
    let model: MakeBarModel

    @State private var query = ""
    @FocusState private var isSearchFocused: Bool

    var body: some View {
        let targets = model.targets
        let matchingTargets = filteredTargets(targets)
        VStack(spacing: 0) {
            header(targetCount: targets.count)

            if let error = model.loadError {
                Label(error, systemImage: "exclamationmark.triangle")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 6)
            }

            if matchingTargets.isEmpty {
                Text(emptyMessage(hasTargets: !targets.isEmpty))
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
        .onChange(of: model.selection) {
            query = ""
        }
    }

    private var isStarredList: Bool {
        model.selection == .starred
    }

    private func emptyMessage(hasTargets: Bool) -> String {
        if model.loadError != nil { return "请检查文件路径后刷新" }
        if hasTargets { return "没有符合搜索条件的 target" }
        return isStarredList ? "还没有星标 target" : "没有可显示的 target"
    }

    private func header(targetCount: Int) -> some View {
        let project = model.selectedProject
        return HStack(spacing: 6) {
            Text(verbatim: project?.name ?? "星标")
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
                .accessibilityAddTraits(.isHeader)
                .help(project?.displayPath ?? "所有项目的星标 target")
            Text("\(targetCount) 个")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize()
            Spacer(minLength: 0)
            searchField
                .disabled(targetCount == 0)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
    }

    /// 快捷键和提示徽标聚焦同一个输入框，保留已输入的搜索词。
    private var searchField: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            TextField("搜索 target", text: $query)
                .textFieldStyle(.plain)
                .focused($isSearchFocused)
            Button {
                isSearchFocused = true
            } label: {
                Text("⌘F")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 4)
                    .padding(.vertical, 2)
                    .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 3))
            }
            .buttonStyle(.plain)
            .keyboardShortcut("f", modifiers: .command)
            .accessibilityLabel("聚焦 target 搜索")
            .help("搜索 target (⌘F)")
        }
        .font(.caption)
        .padding(.horizontal, 7)
        .padding(.vertical, 4)
        .frame(width: 140)
        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 6))
        .overlay {
            RoundedRectangle(cornerRadius: 6)
                .strokeBorder(isSearchFocused ? Color.accentColor : .clear)
                .allowsHitTesting(false)
        }
    }

    private func filteredTargets(_ targets: [ProjectTarget]) -> [ProjectTarget] {
        guard !query.isEmpty else { return targets }
        return targets.filter {
            $0.target.name.localizedCaseInsensitiveContains(query)
                || $0.target.note?.localizedCaseInsensitiveContains(query) == true
                || (isStarredList && $0.project.name.localizedCaseInsensitiveContains(query))
        }
    }

    private func targetRow(_ entry: ProjectTarget) -> some View {
        let target = entry.target
        let phase = model.recentRun(for: entry)?.phase
        let selected = model.selectedTargetID == entry.id
        let subtitle = isStarredList
            ? [entry.project.name, target.note].compactMap { $0 }.joined(separator: " · ")
            : target.note
        let targetLabel = isStarredList ? "\(entry.project.name) 的 \(target.name)" : target.name

        return HStack(spacing: 8) {
            Button {
                model.selectTarget(entry)
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: target.name)
                        .font(.system(.subheadline, design: .monospaced).weight(.medium))
                        .lineLimit(1)
                    if let subtitle {
                        Text(verbatim: subtitle)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(isStarredList ? entry.project.displayPath : target.note ?? target.name)
            .accessibilityAddTraits(selected ? .isSelected : [])

            if let phase {
                Text(verbatim: phase.label)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            starButton(for: entry, targetLabel: targetLabel)
            runButton(for: entry, phase: phase, targetLabel: targetLabel)
        }
        .controlSize(.small)
        .padding(.horizontal, 7)
        .padding(.vertical, 5)
        .background(
            selected ? Color.accentColor.opacity(0.14) : .clear,
            in: RoundedRectangle(cornerRadius: 6)
        )
    }

    private func starButton(for entry: ProjectTarget, targetLabel: String) -> some View {
        let starred = model.isStarred(entry)
        let action = starred ? "取消星标" : "添加星标"
        return Button(action, systemImage: starred ? "star.fill" : "star") {
            model.toggleStar(entry)
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
        .foregroundStyle(starred ? Color.accentColor : .secondary)
        .accessibilityLabel("\(action) \(targetLabel)")
        .help(action)
    }

    private func runButton(for entry: ProjectTarget, phase: MakeRun.Phase?, targetLabel: String) -> some View {
        let isActive = phase?.isActive == true
        let isAvailable = model.canRun(entry)
        let action = isActive ? "停止" : "运行"
        return Button(action, systemImage: isActive ? "stop.fill" : "play.fill") {
            if isActive {
                model.stop(entry)
            } else {
                model.run(entry)
            }
        }
        .labelStyle(.iconOnly)
        .disabled(isActive ? phase == .stopping : !isAvailable)
        .accessibilityLabel("\(action) \(targetLabel)")
        .help(isActive || isAvailable ? action : "在 Makefile 中找不到此 target")
    }
}

import SwiftUI
import MakeBarCore

/// 固定窗口在标题下切换列表和概览，菜单栏弹层将同一份列表直接放在搜索框下。
struct TargetListView: View {
    let model: MakeBarModel
    let isPinned: Bool
    @State private var query = ""
    @State private var filter = Filter.all
    @State private var showsOverview = false
    @FocusState private var isSearchFocused: Bool
    @Environment(\.colorScheme) private var scheme

    private enum Filter: String, CaseIterable {
        case all = "全部 target"
        case starred = "已加星标"
        case running = "运行中"
    }

    var body: some View {
        let targets = model.targets
        VStack(spacing: 0) {
            ProjectHeader(model: model, count: targets.count, isPinned: isPinned)
            HStack(spacing: 7) {
                if isPinned {
                    tab("Target", symbol: "shippingbox", selected: !showsOverview, count: targets.count) {
                        showsOverview = false
                    }
                    tab("概览", symbol: "chart.bar", selected: showsOverview) {
                        showsOverview = true
                        isSearchFocused = false
                    }
                    Spacer(minLength: 0)
                }
                searchField
                    .frame(maxWidth: isPinned ? 155 : .infinity)
                if !isPinned { filterMenu }
            }
            .padding(.horizontal, 12)
            .padding(.top, isPinned ? 9 : 2)
            .padding(.bottom, 9)

            if let error = model.loadError {
                Label(error, systemImage: "exclamationmark.triangle")
                    .font(.callout).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 12).padding(.bottom, 6)
            }
            if isPinned && showsOverview {
                overview(targets)
            } else {
                cards(targets)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onChange(of: model.selection) {
            query = ""
            filter = .all
        }
        .onChange(of: isSearchFocused) {
            if isSearchFocused { showsOverview = false }
        }
    }

    private func tab(_ title: String, symbol: String, selected: Bool, count: Int? = nil, action: @escaping () -> Void) -> some View {
        let accent = PanelPalette.accent(for: scheme)
        return Button(action: action) {
            HStack(spacing: 4) {
                Label(title, systemImage: symbol)
                if let count { Text(verbatim: "\(count)").monospacedDigit() }
            }
            .font(.callout.weight(.semibold))
            .foregroundStyle(selected ? accent : .secondary)
            .padding(.horizontal, 8)
            .frame(height: 25)
            .background(selected ? accent.opacity(0.12) : .primary.opacity(0.04), in: Capsule())
        }
        .buttonStyle(.plain)
        .fixedSize()
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    /// 点击输入框、快捷键提示或按 ⌘F，都聚焦到当前窗口的同一输入框。
    private var searchField: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary).accessibilityHidden(true)
            TextField("搜索 target", text: $query)
                .textFieldStyle(.plain)
                .focused($isSearchFocused)
            Button {
                showsOverview = false
                isSearchFocused = true
            } label: {
                Text("⌘F").font(.callout.weight(.medium))
                    .padding(.horizontal, 4).padding(.vertical, 1)
                    .background(.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 4))
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .keyboardShortcut("f", modifiers: .command)
            .accessibilityLabel("聚焦 target 搜索")
            .help("搜索 target (⌘F)")
        }
        .font(.body)
        .padding(.horizontal, 8)
        .frame(height: 28)
        .background(.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 7))
        .overlay {
            RoundedRectangle(cornerRadius: 7)
                .strokeBorder(isSearchFocused ? PanelPalette.accent(for: scheme) : .clear)
                .allowsHitTesting(false)
        }
    }

    private var filterMenu: some View {
        Menu {
            Picker("筛选 target", selection: $filter) {
                ForEach(Filter.allCases, id: \.self) { option in Text(option.rawValue).tag(option) }
            }
        } label: {
            Label("筛选 target", systemImage: "slider.horizontal.3").labelStyle(.iconOnly)
                .frame(width: 29, height: 27)
                .background(.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 7))
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .foregroundStyle(filter == .all ? Color.secondary : PanelPalette.accent(for: scheme))
        .accessibilityValue(filter.rawValue)
        .help("筛选 target · \(filter.rawValue)")
    }

    @ViewBuilder
    private func cards(_ targets: [ProjectTarget]) -> some View {
        let matches = targets.filter { entry in
            if filter == .starred && !model.isStarred(entry) { return false }
            if filter == .running && model.recentRun(for: entry)?.phase.isActive != true { return false }
            return query.isEmpty || entry.target.name.localizedCaseInsensitiveContains(query)
                || entry.target.note?.localizedCaseInsensitiveContains(query) == true
                || (model.selection == .starred && entry.project.name.localizedCaseInsensitiveContains(query))
        }
        if matches.isEmpty {
            Text(emptyMessage(hasTargets: !targets.isEmpty))
                .font(.body).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView {
                LazyVStack(spacing: 6) {
                    ForEach(matches) { TargetCard(model: model, entry: $0, isPinned: isPinned) }
                }
                .padding(.horizontal, 12).padding(.bottom, 10)
            }
        }
    }

    private func emptyMessage(hasTargets: Bool) -> String {
        if model.loadError != nil { return "请检查文件路径后刷新" }
        if hasTargets { return "没有符合条件的 target" }
        return model.selection == .starred ? "还没有星标 target" : "没有可显示的 target"
    }

    /// 概览来自当前会话的项目和运行记录，能与实时变化的列表对照。
    private func overview(_ targets: [ProjectTarget]) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 9) {
                if let project = model.selectedProject {
                    LabeledContent("Makefile", value: project.fileURL.lastPathComponent)
                    LabeledContent("工作目录", value: (project.directoryURL.path as NSString).abbreviatingWithTildeInPath)
                } else {
                    LabeledContent("涉及项目", value: "\(Set(targets.map(\.project.id)).count)")
                }
                Divider()
                LabeledContent("Target", value: "\(targets.count)")
                LabeledContent("已加星标", value: "\(targets.count(where: model.isStarred))")
                LabeledContent("运行中", value: "\(targets.count { model.recentRun(for: $0)?.phase.isActive == true })")
            }
            .font(.body)
            .textSelection(.enabled)
            .padding(12)
            .background(PanelPalette.card(for: scheme), in: RoundedRectangle(cornerRadius: 10))
            .padding(.horizontal, 12)
            .padding(.bottom, 10)
        }
    }
}

import Foundation

/// 从导入目录和 Git 工作树构造侧栏层级，Makefile 路径仍是项目标识。
public nonisolated enum MakeProjectNode: Identifiable, Sendable {
    public enum ID: Hashable, Sendable {
        case directory(String)
        case worktrees(String)
        case project(String)
    }

    case directory(URL, [MakeProjectNode])
    case worktrees(URL, [MakeProjectNode])
    case project(MakeProject)

    public var id: ID {
        switch self {
        case let .directory(url, _): .directory(url.path)
        case let .worktrees(url, _): .worktrees(url.path)
        case let .project(project): .project(project.id)
        }
    }

    /// 保留实际深度，使目录行和文件行共用同一个缩进基准。
    public struct Row: Identifiable, Sendable {
        public let node: MakeProjectNode
        public let depth: Int
        public var id: ID { node.id }
    }

    public static func visibleRows(in nodes: [Self], collapsed: Set<ID>) -> [Row] {
        var rows: [Row] = []
        func visit(_ siblings: [Self], depth: Int) {
            for node in siblings {
                rows.append(Row(node: node, depth: depth))
                guard !collapsed.contains(node.id) else { continue }
                switch node {
                case let .directory(_, children), let .worktrees(_, children): visit(children, depth: depth + 1)
                case .project: break
                }
            }
        }
        visit(nodes, depth: 0)
        return rows
    }

    /// 重叠的导入目录归到最外层，兼顾子目录层级和跨导入去重。
    public static func tree(
        projects: [MakeProject],
        directories: [URL],
        worktrees: [URL: [URL: [URL]]] = [:]
    ) -> [Self] {
        let roots = directories.sorted { $0.pathComponents.count < $1.pathComponents.count }
        var ungrouped = Dictionary(projects.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var worktreeGroups: [URL: Self] = [:]
        for root in directories {
            guard let checkouts = worktrees[root] else { continue }
            let nodes = checkouts.keys.sorted { $0.path.localizedStandardCompare($1.path) == .orderedAscending }
                .compactMap { directory -> Self? in
                    // 直接导入和自动发现的同一路径只显示一次，并归入对应工作树。
                    let entries = checkouts[directory, default: []].compactMap { ungrouped.removeValue(forKey: $0.path) }
                    guard !entries.isEmpty else { return nil }
                    if entries.count == 1, let entry = entries.first, entry.directoryURL == directory,
                       MakefileDirectoryScanner.isStandardName(entry.fileURL.lastPathComponent) {
                        return .project(entry)
                    }
                    return .directory(directory, contents(of: directory, projects: entries))
                }
            if !nodes.isEmpty { worktreeGroups[root] = .worktrees(root, nodes) }
        }

        var grouped: [String: [MakeProject]] = [:]
        var standalone: [Self] = []

        for project in projects where ungrouped[project.id] != nil {
            let components = project.directoryURL.pathComponents
            if let root = roots.first(where: { components.starts(with: $0.pathComponents) }) {
                grouped[root.path, default: []].append(project)
            } else {
                standalone.append(.project(project))
            }
        }

        let folders = directories.compactMap { directory -> Self? in
            var nodes = contents(of: directory, projects: grouped[directory.path, default: []])
            if let group = worktreeGroups[directory] { nodes.append(group) }
            return nodes.isEmpty ? nil : .directory(directory, nodes)
        }
        return folders + standalone
    }

    /// 只有一个 Makefile 的末级项目目录直接显示项目行，省去同名的嵌套节点。
    private static func contents(of directory: URL, projects: [MakeProject]) -> [Self] {
        let depth = directory.pathComponents.count
        var children: [Self] = []
        var subdirectories: [String: [MakeProject]] = [:]

        for project in projects {
            if let folder = project.directoryURL.pathComponents.dropFirst(depth).first {
                subdirectories[folder, default: []].append(project)
            } else {
                children.append(.project(project))
            }
        }

        let names = subdirectories.keys.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
        for name in names {
            guard let projects = subdirectories[name] else { continue }
            let folder = directory.appendingPathComponent(name, isDirectory: true)
            if projects.count == 1, let project = projects.first, project.directoryURL.path == folder.path {
                children.append(.project(project))
            } else {
                children.append(.directory(folder, contents(of: folder, projects: projects)))
            }
        }
        return children
    }
}

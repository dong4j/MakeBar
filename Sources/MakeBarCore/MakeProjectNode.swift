import Foundation

/// 从导入目录和已保存的 Makefile 构造侧栏层级，Makefile 路径仍是项目标识。
public nonisolated enum MakeProjectNode: Identifiable, Sendable {
    public enum ID: Hashable, Sendable {
        case directory(String)
        case project(String)
    }

    case directory(URL, [MakeProjectNode])
    case project(MakeProject)

    public var id: ID {
        switch self {
        case let .directory(url, _): .directory(url.path)
        case let .project(project): .project(project.id)
        }
    }

    /// 保留实际深度，使目录行和文件行共用同一个缩进基准。
    public struct Row: Identifiable, Sendable {
        public let node: MakeProjectNode
        public let depth: Int
        public var id: ID { node.id }
    }

    public static func visibleRows(in nodes: [Self], collapsed: Set<URL>) -> [Row] {
        var rows: [Row] = []
        func visit(_ siblings: [Self], depth: Int) {
            for node in siblings {
                rows.append(Row(node: node, depth: depth))
                if case let .directory(url, children) = node, !collapsed.contains(url) {
                    visit(children, depth: depth + 1)
                }
            }
        }
        visit(nodes, depth: 0)
        return rows
    }

    /// 重叠的导入目录归到最外层，兼顾子目录层级和跨导入去重。
    public static func tree(projects: [MakeProject], directories: [URL]) -> [Self] {
        let roots = directories.sorted { $0.pathComponents.count < $1.pathComponents.count }
        var grouped: [String: [MakeProject]] = [:]
        var standalone: [Self] = []

        for project in projects {
            let components = project.directoryURL.pathComponents
            if let root = roots.first(where: { components.starts(with: $0.pathComponents) }) {
                grouped[root.path, default: []].append(project)
            } else {
                standalone.append(.project(project))
            }
        }

        let folders = directories.compactMap { directory in
            grouped[directory.path].map { Self.directory(directory, contents(of: directory, projects: $0)) }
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

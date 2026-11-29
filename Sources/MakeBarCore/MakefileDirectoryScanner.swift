import Foundation

/// 查找可导入的 Makefile 入口。扫描只读取目录和文件元数据。
public nonisolated enum MakefileDirectoryScanner {
    public struct Result: Sendable {
        public var directories: [URL] = []
        public var makefiles: [URL] = []
    }

    private static let skippedDirectories: Set<String> = [
        "node_modules", "vendor", "pods", "carthage", "deriveddata",
        "build", "_build", "dist", "out", "target", "cmakefiles",
    ]

    /// 将递归遍历放在通用执行器上，避免大型目录阻塞面板。
    @concurrent
    public static func scan(_ locations: [URL]) async -> Result {
        var result = Result()
        for url in locations.map(\.standardizedFileURL) {
            if (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true {
                let makefiles = makefiles(in: url)
                if !makefiles.isEmpty {
                    result.directories.append(url)
                    result.makefiles.append(contentsOf: makefiles)
                }
            } else {
                result.makefiles.append(url)
            }
        }
        return result
    }

    public static func isStandardName(_ name: String) -> Bool {
        let name = name.lowercased()
        return name == "makefile" || name == "gnumakefile"
    }

    /// 跳过隐藏目录、依赖、构建产物及包内容，限制扫描在所选源码目录内。
    private static func makefiles(in directory: URL) -> [URL] {
        let keys: Set<URLResourceKey> = [
            .isDirectoryKey, .isRegularFileKey, .isSymbolicLinkKey, .isHiddenKey, .isPackageKey,
        ]
        // 用相对路径拼回所选目录，避免 Foundation 将 /var 等路径改写为另一个项目标识。
        guard let enumerator = FileManager.default.enumerator(atPath: directory.path) else { return [] }

        var files: [URL] = []
        for case let path as String in enumerator {
            let url = directory.appending(path: path)
            guard let values = try? url.resourceValues(forKeys: keys) else { continue }
            let name = url.lastPathComponent.lowercased()
            let skipDirectory = values.isDirectory == true && (values.isPackage == true || skippedDirectories.contains(name))
            if values.isHidden == true || name.hasPrefix(".") || values.isSymbolicLink == true || skipDirectory {
                enumerator.skipDescendants()
            } else if values.isRegularFile == true, isStandardName(name) || name.hasPrefix("makefile.") {
                files.append(url)
            }
        }
        return files.sorted { $0.path.localizedStandardCompare($1.path) == .orderedAscending }
    }
}

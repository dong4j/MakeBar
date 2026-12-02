import Foundation

/// 从 Git 获取主检出目录、共享元数据目录和已登记的工作树路径。
public nonisolated struct GitWorktreeRepository: Sendable {
    public let directory: URL
    let commonDirectory: URL

    /// 只有导入仓库的主检出目录时才跟踪其他工作树。子目录和独立导入的工作树沿用普通扫描。
    @concurrent
    public static func discover(in directory: URL) async -> (repository: Self, linkedDirectories: [URL])? {
        guard FileManager.default.fileExists(atPath: directory.appending(path: ".git").path) else { return nil }
        guard let output = gitOutput(["worktree", "list", "--porcelain", "-z"], in: directory) else { return nil }
        let paths = worktreePaths(in: output)
        guard paths.first?.resolvingSymlinksInPath().path == directory.resolvingSymlinksInPath().path,
              let commonPath = gitOutput(["rev-parse", "--path-format=absolute", "--git-common-dir"], in: directory),
              commonPath.hasPrefix("/"), commonPath.hasSuffix("\n") else { return nil }

        let repository = Self(directory: directory, commonDirectory: URL(
            fileURLWithPath: String(commonPath.dropLast()), isDirectory: true
        ))
        return (repository, Array(paths.dropFirst()))
    }

    /// 命令失败时保留上次的登记结果，避免把短暂的读取失败当作全部删除。
    @concurrent
    func linkedDirectories() async -> Set<URL>? {
        guard let output = Self.gitOutput(["worktree", "list", "--porcelain", "-z"], in: directory) else { return nil }
        return Set(Self.worktreePaths(in: output).dropFirst().filter {
            var isDirectory: ObjCBool = false
            return FileManager.default.fileExists(atPath: $0.path, isDirectory: &isDirectory) && isDirectory.boolValue
        })
    }

    private static func worktreePaths(in output: String) -> [URL] {
        output.split(separator: "\0").compactMap { field in
            guard field.hasPrefix("worktree ") else { return nil }
            return URL(fileURLWithPath: String(field.dropFirst("worktree ".count)), isDirectory: true)
                .standardizedFileURL
        }
    }

    private static func gitOutput(_ arguments: [String], in directory: URL) -> String? {
        let process = Process()
        let pipe = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/git")
        process.arguments = ["-C", directory.path] + arguments
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        do { try process.run() } catch { return nil }
        let output = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { return nil }
        return String(decoding: output, as: UTF8.self)
    }
}

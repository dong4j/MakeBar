import Foundation

/// 以 Makefile 路径标识项目，同一目录可添加多个 Makefile。
public nonisolated struct MakeProject: Identifiable, Sendable {
    public let fileURL: URL

    public init(fileURL: URL) {
        self.fileURL = fileURL.standardizedFileURL
    }

    public var id: String { fileURL.path }
    public var directoryURL: URL { fileURL.deletingLastPathComponent() }
    public var name: String { directoryURL.lastPathComponent }
    public var displayPath: String { (id as NSString).abbreviatingWithTildeInPath }

    /// 同目录中有多份 Makefile 时，文件名可以区分各自的 target 列表。
    public func title(filesInDirectory: Int) -> String {
        let filename = fileURL.lastPathComponent
        return filesInDirectory == 1 && MakefileDirectoryScanner.isStandardName(filename) ? name : filename
    }

    /// Git 自行解析 worktree 和子模块。展示链接只取 GitHub 的仓库路径。
    @concurrent
    public func gitHubURL() async -> URL? {
        let git = Process()
        let pipe = Pipe()
        git.executableURL = URL(fileURLWithPath: "/usr/bin/git")
        git.arguments = ["-C", directoryURL.path, "remote", "get-url", "origin"]
        git.standardOutput = pipe
        git.standardError = FileHandle.nullDevice
        do { try git.run() } catch { return nil }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        git.waitUntilExit()
        guard git.terminationStatus == 0 else { return nil }
        let remote = String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        let path: String
        if remote.hasPrefix("git@github.com:") {
            path = String(remote.dropFirst("git@github.com:".count))
        } else if let url = URLComponents(string: remote), url.host?.lowercased() == "github.com" {
            path = url.path
        } else {
            return nil
        }
        let slug = (path.hasSuffix(".git") ? String(path.dropLast(4)) : path).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard slug.wholeMatch(of: #/[\w.-]+/[\w.-]+/#) != nil else { return nil }
        return URL(string: "https://github.com/\(slug)")
    }
}

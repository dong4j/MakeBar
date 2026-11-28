import Foundation

/// 以 Makefile 路径标识项目，同一目录可添加多个 Makefile。
nonisolated struct MakeProject: Identifiable {
    let fileURL: URL

    init(fileURL: URL) {
        self.fileURL = fileURL.standardizedFileURL
    }

    var id: String { fileURL.path }
    var directoryURL: URL { fileURL.deletingLastPathComponent() }
    var name: String { directoryURL.lastPathComponent }
    var displayPath: String { (id as NSString).abbreviatingWithTildeInPath }
}

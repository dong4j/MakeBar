import Foundation
import Testing
@testable import MakeBarCore

/// 验证目录导入只收集源码里的 Makefile，并跳过依赖和隐藏目录。
struct MakefileDirectoryScannerTests {
    @Test func scansProjectsAndSkipsIgnoredDirectories() async throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("MakeBarScannerTests", isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        let fixtures = [
            "ServiceA/Makefile",
            "ServiceB/Support/Makefile.build",
            "ServiceB/node_modules/Makefile",
            ".hidden/Makefile",
        ]
        for fixture in fixtures {
            let url = root.appending(path: fixture)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data("check:\n".utf8).write(to: url)
        }
        defer { try? FileManager.default.removeItem(at: root) }

        let result = await MakefileDirectoryScanner.scan([root])

        #expect(result.directories == [root])
        let rootPath = root.path + "/"
        let relativePaths = result.makefiles.map { file in
            file.path.hasPrefix(rootPath) ? String(file.path.dropFirst(rootPath.count)) : file.path
        }
        #expect(relativePaths == ["ServiceA/Makefile", "ServiceB/Support/Makefile.build"])
    }
}

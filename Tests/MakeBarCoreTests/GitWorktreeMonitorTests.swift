import Foundation
import Testing
@testable import MakeBarCore

/// 用临时 Git 仓库验证注册目录和 Makefile 的变化能触发同一条更新链路。
@MainActor
struct GitWorktreeMonitorTests {
    @Test func followsFirstCheckoutAndSubsequentChanges() async throws {
        let sandbox = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
            .resolvingSymlinksInPath()
        let main = sandbox.appending(path: "Main", directoryHint: .isDirectory)
        let checkout = sandbox.appending(path: "Linked tree", directoryHint: .isDirectory)
        let moved = sandbox.appending(path: "Linked\nmoved", directoryHint: .isDirectory)
        let initial = Data("check:\n\t@pwd\n".utf8)
        try FileManager.default.createDirectory(at: main, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: sandbox) }
        try git(["init", "--quiet"], in: main)
        try initial.write(to: main.appending(path: "Makefile"))
        try git(["add", "Makefile"], in: main)
        try git(["commit", "--quiet", "-m", "fixture"], in: main)

        let repository = try #require(await GitWorktreeRepository.discover(in: main)?.repository)
        var inventory: [URL: [URL]] = [:]
        var updates = 0
        var changed: Set<URL> = []
        let monitor = GitWorktreeMonitor(repository: repository) { latest, rescanned in
            inventory = latest
            changed = rescanned
            updates += 1
        }
        defer { withExtendedLifetime(monitor) {} }

        // 第一次监听时共享 Git 目录里还没有 worktrees 子目录。
        try await waitFor("initial inventory") { updates > 0 }
        #expect(inventory.isEmpty)
        try git(["worktree", "add", "--quiet", "--detach", checkout.path], in: main)
        let rootFile = checkout.appending(path: "Makefile")
        try await waitFor("first worktree") { inventory[checkout] == [rootFile] }
        #expect(await GitWorktreeRepository.discover(in: checkout) == nil)

        let nestedDirectory = checkout.appending(path: "Support", directoryHint: .isDirectory)
        let nestedFile = nestedDirectory.appending(path: "Makefile.build")
        try FileManager.default.createDirectory(at: nestedDirectory, withIntermediateDirectories: false)
        try initial.write(to: nestedFile)
        try await waitFor("new nested Makefile") { inventory[checkout]?.contains(nestedFile) == true }
        let renamedFile = nestedDirectory.appending(path: "GNUmakefile")
        try FileManager.default.moveItem(at: nestedFile, to: renamedFile)
        try await waitFor("renamed Makefile") { inventory[checkout]?.contains(renamedFile) == true }
        #expect(inventory[checkout]?.contains(nestedFile) == false)
        try FileManager.default.removeItem(at: nestedDirectory)
        try await waitFor("deleted source directory") { inventory[checkout] == [rootFile] }

        let beforeEdit = updates
        try Data("edited:\n\t@pwd\n".utf8).write(to: rootFile, options: .atomic)
        try await waitFor("edited Makefile") { updates > beforeEdit && changed.contains(checkout) }
        #expect(inventory[checkout] == [rootFile])

        try git(["worktree", "move", checkout.path, moved.path], in: main)
        try await waitFor("moved worktree") {
            inventory[checkout] == nil && inventory[moved] == [moved.appending(path: "Makefile")]
        }
        try git(["worktree", "remove", "--force", moved.path], in: main)
        try await waitFor("removed worktree") { inventory.isEmpty }

        try git(["worktree", "add", "--quiet", "--detach", "--no-checkout", checkout.path], in: main)
        try await waitFor("registered empty worktree") { inventory[checkout] == [] }
        try initial.write(to: rootFile)
        try await waitFor("first Makefile in an empty worktree") { inventory[checkout] == [rootFile] }
        try FileManager.default.removeItem(at: checkout)
        try await waitFor("worktree directory deleted outside Git") { inventory.isEmpty }
    }

    @Test func importsRepositoryWithMakefilesOnlyInANestedWorktree() async throws {
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        try git(["init", "--quiet"], in: root)
        try git(["commit", "--quiet", "--allow-empty", "-m", "fixture"], in: root)
        let checkout = root.appending(path: "feature", directoryHint: .isDirectory)
        try git(["worktree", "add", "--quiet", "--detach", checkout.path], in: root)
        let file = checkout.appending(path: "Makefile.debug")
        try Data("check:\n\t@pwd\n".utf8).write(to: file)

        let result = await MakefileDirectoryScanner.scan([root])
        #expect(result.directories == [root])
        #expect(result.repositories.map(\.directory) == [root])
        #expect(result.makefiles.isEmpty)

        let nodes = MakeProjectNode.tree(
            projects: [MakeProject(fileURL: file)], directories: [root], worktrees: [root: [checkout: [file]]]
        )
        let rows = MakeProjectNode.visibleRows(in: nodes, collapsed: [])
        #expect(rows.map(\.id) == [.directory(root.path), .worktrees(root.path), .directory(checkout.path), .project(file.path)])
        #expect(MakeProjectNode.visibleRows(in: nodes, collapsed: [.worktrees(root.path)]).count == 2)
    }

    /// 等待真实的文件事件，同时给机器繁忙时的事件合并留出时间。
    private func waitFor(_ change: Comment, _ condition: () -> Bool) async throws {
        let deadline = ContinuousClock.now + .seconds(8)
        while !condition() && ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(40))
        }
        try #require(condition(), change)
    }

    /// 固定测试 Git 配置和身份，避免加载开发者的提交钩子或签名设置。
    private func git(_ arguments: [String], in directory: URL) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/git")
        process.currentDirectoryURL = directory
        process.arguments = [
            "-c", "user.name=MakeBar Tests", "-c", "user.email=tests@example.invalid",
            "-c", "core.hooksPath=/dev/null",
        ] + arguments
        var environment = ProcessInfo.processInfo.environment
        environment["GIT_CONFIG_NOSYSTEM"] = "1"
        environment["GIT_CONFIG_GLOBAL"] = "/dev/null"
        process.environment = environment
        try process.run()
        process.waitUntilExit()
        try #require(process.terminationStatus == 0)
    }
}

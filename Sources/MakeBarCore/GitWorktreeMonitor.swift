import CoreServices
import Foundation

/// 为一个已导入的 Git 仓库跟踪工作树登记，以及各工作树的 Makefile。
@MainActor
public final class GitWorktreeMonitor {
    private let repository: GitWorktreeRepository
    private let onUpdate: ([URL: [URL]], Set<URL>) -> Void
    private var registrationEvents: WorktreeFileEvents?
    private var fileEvents: [URL: WorktreeFileEvents] = [:]
    private var makefiles: [URL: [URL]] = [:]
    private var refreshTask: Task<Void, Never>?
    private var needsInventory = false
    private var changedWorktrees: Set<URL> = []

    public init(repository: GitWorktreeRepository, onUpdate: @escaping ([URL: [URL]], Set<URL>) -> Void) {
        self.repository = repository
        self.onUpdate = onUpdate
        let metadataPath = WorktreeFileEvents.watchPath(for: repository.commonDirectory)
        let registrations = metadataPath + "/worktrees"
        // worktrees 目录在创建第一个工作树前可能不存在，先订阅共享 Git 目录。
        registrationEvents = WorktreeFileEvents(path: metadataPath) { [weak self] events in
            if events.contains(where: { Self.isRegistrationChange($0, under: registrations) }) {
                self?.requestInventory()
            }
        }
        requestInventory()
    }

    isolated deinit {
        refreshTask?.cancel()
    }

    private static func isRegistrationChange(_ event: WorktreeFileEvents.Event, under registrations: String) -> Bool {
        if event.requiresRescan || event.path == registrations { return true }
        guard event.path.hasPrefix(registrations + "/") else { return false }
        let relativePath = event.path.dropFirst(registrations.count + 1)
        // Git 的 index、HEAD 和日志也在此目录。登记的变化来自工作树目录或回指文件。
        return !relativePath.contains("/") || relativePath.hasSuffix("/gitdir")
    }

    private func requestInventory() {
        needsInventory = true
        scheduleRefresh()
    }

    /// 合并一次 Git 操作中的多批文件事件，扫描期间抵达的事件留给下一轮。
    private func scheduleRefresh() {
        guard refreshTask == nil else { return }
        refreshTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(180))
            guard let self, !Task.isCancelled else { return }
            await self.refresh()
            self.refreshTask = nil
            if self.needsInventory || !self.changedWorktrees.isEmpty { self.scheduleRefresh() }
        }
    }

    private func refresh() async {
        var changed = changedWorktrees
        changedWorktrees.removeAll()
        let updateInventory = needsInventory
        needsInventory = false

        if updateInventory, let directories = await repository.linkedDirectories() {
            let removed = Set(makefiles.keys).subtracting(directories)
            for directory in removed {
                fileEvents[directory] = nil
                makefiles[directory] = nil
            }
            for directory in directories where makefiles[directory] == nil {
                makefiles[directory] = []
                changed.insert(directory)
                watchFiles(in: directory)
            }
        }

        changed.formIntersection(makefiles.keys)
        if !changed.isEmpty {
            makefiles.merge(await MakefileDirectoryScanner.scanWorktrees(changed)) { _, latest in latest }
        }
        onUpdate(makefiles, changed)
    }

    private func watchFiles(in directory: URL) {
        let path = WorktreeFileEvents.watchPath(for: directory)
        // 先注册监听再扫描，覆盖初次检出时在后台陆续写入的文件。
        fileEvents[directory] = WorktreeFileEvents(path: path) { [weak self] events in
            guard let self else { return }
            if events.contains(where: { $0.has(kFSEventStreamEventFlagRootChanged) }) {
                self.requestInventory()
            }
            if events.contains(where: { Self.isMakefileChange($0, under: path) }) {
                self.changedWorktrees.insert(directory)
                self.scheduleRefresh()
            }
        }
    }

    private static func isMakefileChange(_ event: WorktreeFileEvents.Event, under directory: String) -> Bool {
        if event.requiresRescan { return true }
        guard event.path.hasPrefix(directory + "/") else { return false }
        let components = event.path.dropFirst(directory.count + 1).split(separator: "/")
        let directoryChanged = event.has(kFSEventStreamEventFlagItemIsDir)
            && event.has(kFSEventStreamEventFlagItemCreated | kFSEventStreamEventFlagItemRemoved | kFSEventStreamEventFlagItemRenamed)
        if directoryChanged {
            return !components.contains { MakefileDirectoryScanner.skipsDirectory(named: String($0)) }
        }
        return !components.dropLast().contains { MakefileDirectoryScanner.skipsDirectory(named: String($0)) }
            && components.last.map { MakefileDirectoryScanner.isMakefileName(String($0)) } == true
    }
}

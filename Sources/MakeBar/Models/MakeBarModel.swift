import Foundation
import Observation
import MakeBarCore

/// 管理记住的 Makefile 和星标、当前面板选择，以及各项目独立的运行记录。
@MainActor
@Observable
final class MakeBarModel {
    enum Selection: Equatable {
        case starred
        case project(String)
    }

    private static let projectsKey = "makefilePaths"
    private static let directoriesKey = "importedDirectoryPaths"
    private static let hiddenWorktreeFilesKey = "hiddenWorktreeMakefilePaths"
    private static let selectedProjectKey = "selectedMakefilePath"
    private static let starredTargetsKey = "starredTargets"
    private static let logExpandedKey = "logPanelExpanded"
    private static let darkAppearanceKey = "prefersDarkAppearance"

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var worktreeMonitors: [URL: GitWorktreeMonitor] = [:]
    @ObservationIgnored private var restoringProjectID: String?
    private var recentRuns: [String: [String: MakeRun]] = [:]
    private var selectedTargets: [String: String] = [:]
    private var selectedStarredTarget: ProjectTarget.ID?
    private var parsedTargets: [String: [MakeTarget]] = [:]
    private var starredTargetNames: [String: [String]]
    private var importedDirectories: [URL]
    private var importedProjects: [MakeProject]
    private var worktreeMakefiles: [URL: [URL: [URL]]] = [:]
    private var hiddenWorktreeFiles: Set<String>
    private var pendingRemoval: Set<String> = []

    private(set) var projects: [MakeProject]
    private(set) var selection: Selection?
    private(set) var loadError: String?
    let runSounds: RunSounds
    /// 弹层与固定窗口共享折叠状态，切换窗口时保留正在浏览的树枝。
    var collapsedDirectories: Set<MakeProjectNode.ID> = []

    var isLogExpanded: Bool {
        didSet { defaults.set(isLogExpanded, forKey: Self.logExpandedKey) }
    }

    /// 用户首次手动切换主题前，由系统决定面板的外观。
    var prefersDarkAppearance: Bool? {
        didSet { defaults.set(prefersDarkAppearance, forKey: Self.darkAppearanceKey) }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        runSounds = RunSounds(defaults: defaults)
        isLogExpanded = defaults.bool(forKey: Self.logExpandedKey)
        prefersDarkAppearance = defaults.object(forKey: Self.darkAppearanceKey) as? Bool
        let savedProjects = (defaults.stringArray(forKey: Self.projectsKey) ?? []).map {
            MakeProject(fileURL: URL(fileURLWithPath: $0))
        }
        projects = savedProjects
        importedProjects = savedProjects
        importedDirectories = (defaults.stringArray(forKey: Self.directoriesKey) ?? []).map {
            URL(fileURLWithPath: $0, isDirectory: true).standardizedFileURL
        }
        hiddenWorktreeFiles = Set(defaults.stringArray(forKey: Self.hiddenWorktreeFilesKey) ?? [])
        starredTargetNames = defaults.dictionary(forKey: Self.starredTargetsKey) as? [String: [String]] ?? [:]
        restoringProjectID = defaults.string(forKey: Self.selectedProjectKey)
        if let project = savedProjects.first(where: { $0.id == restoringProjectID }) ?? savedProjects.first {
            selection = .project(project.id)
            reloadTargets()
        }
    }

    var projectTree: [MakeProjectNode] {
        MakeProjectNode.tree(projects: projects, directories: importedDirectories, worktrees: worktreeMakefiles)
    }

    var isMonitoringWorktrees: Bool { !worktreeMakefiles.isEmpty }

    var filesPerDirectory: [URL: Int] {
        Dictionary(projects.map { ($0.directoryURL, 1) }, uniquingKeysWith: +)
    }

    var starredTargetCount: Int {
        projects.reduce(0) { $0 + (starredTargetNames[$1.id]?.count ?? 0) }
    }

    /// 路径提示沿用侧栏层级，独立文件显示本地目录。
    func directoryTrail(for project: MakeProject) -> String {
        let components = project.directoryURL.pathComponents
        for repository in importedDirectories {
            if let directory = worktreeMakefiles[repository]?.first(where: { $0.value.contains(project.fileURL) })?.key {
                let folders = components.dropFirst(directory.pathComponents.count - 1)
                return ([repository.lastPathComponent, "Worktrees"] + folders).joined(separator: " / ")
            }
        }
        let roots = importedDirectories.map(\.pathComponents).filter { components.starts(with: $0) }
        guard let root = roots.min(by: { $0.count < $1.count }) else {
            return (project.directoryURL.path as NSString).abbreviatingWithTildeInPath
        }
        return components.dropFirst(max(root.count - 1, 0)).joined(separator: " / ")
    }

    var selectedProject: MakeProject? {
        guard case let .project(projectID) = selection else { return nil }
        return projects.first { $0.id == projectID }
    }

    var selectedTargetID: ProjectTarget.ID? {
        switch selection {
        case .starred:
            return selectedStarredTarget
        case let .project(projectID):
            return selectedTargets[projectID].map { ProjectTarget.ID(projectID: projectID, name: $0) }
        case nil:
            return nil
        }
    }

    var selectedRun: MakeRun? {
        guard let selectedTargetID else { return nil }
        return recentRuns[selectedTargetID.projectID]?[selectedTargetID.name]
    }

    var canRemoveSelectedProject: Bool {
        guard let selectedProject else { return false }
        return activeRunCount(in: selectedProject) == 0
    }

    var targets: [ProjectTarget] {
        if selection == .starred { return starredTargets }
        guard let project = selectedProject else { return [] }

        // 刷新时如果规则已删除，运行中的 target 仍保留停止入口。
        let targets = parsedTargets[project.id] ?? []
        let parsedNames = Set(targets.map(\.name))
        let runningTargets = recentRuns[project.id]?.values
            .filter { $0.phase.isActive && !parsedNames.contains($0.target.name) }
            .map(\.target)
            .sorted { $0.name < $1.name } ?? []
        return (targets + runningTargets).map { ProjectTarget(project: project, target: $0) }
    }

    /// 文件暂时不可用或规则被删除时，仍可从星标列表查看记录或取消星标。
    private var starredTargets: [ProjectTarget] {
        projects.flatMap { project -> [ProjectTarget] in
            guard let names = starredTargetNames[project.id] else { return [] }
            let targetsByName = Dictionary(
                uniqueKeysWithValues: (parsedTargets[project.id] ?? []).map { ($0.name, $0) }
            )
            return names.map { name in
                let target = targetsByName[name]
                    ?? recentRuns[project.id]?[name]?.target
                    ?? MakeTarget(name: name, note: nil)
                return ProjectTarget(project: project, target: target)
            }
        }
    }

    /// 目录和单文件共用项目索引，已有星标和运行记录继续按 Makefile 路径关联。
    func importLocations(_ urls: [URL]) async -> Bool {
        let result = await MakefileDirectoryScanner.scan(urls)
        guard !result.makefiles.isEmpty || !result.repositories.isEmpty else { return false }

        var known = Set(importedDirectories.map(\.path))
        importedDirectories.append(contentsOf: result.directories.filter { known.insert($0.path).inserted })
        defaults.set(importedDirectories.map(\.path), forKey: Self.directoriesKey)
        addMakefiles(result.makefiles)
        for repository in result.repositories { watchWorktrees(of: repository) }
        return true
    }

    /// 应用启动时恢复监控，菜单栏弹层和固定窗的开关不影响监听。
    func startWorktreeMonitoring() {
        Task {
            for directory in importedDirectories where worktreeMonitors[directory] == nil {
                if let discovery = await GitWorktreeRepository.discover(in: directory) {
                    watchWorktrees(of: discovery.repository)
                }
            }
        }
    }

    private func watchWorktrees(of repository: GitWorktreeRepository) {
        let directory = repository.directory
        guard worktreeMonitors[directory] == nil else { return }
        worktreeMakefiles[directory] = [:]
        worktreeMonitors[directory] = GitWorktreeMonitor(repository: repository) { [weak self] makefiles, changed in
            self?.applyWorktrees(makefiles, changed: changed, for: directory)
        }
    }

    /// 自动发现的文件随工作树更新，只把原始导入和用户主动隐藏的路径写入偏好。
    private func applyWorktrees(_ makefiles: [URL: [URL]], changed: Set<URL>, for directory: URL) {
        let previous = worktreeMakefiles[directory, default: [:]]
        if previous != makefiles {
            let removed = Set(previous.values.joined()).subtracting(makefiles.values.joined())
            if !removed.isEmpty {
                // 旧版目录导入可能已把工作树文件存进普通项目；文件消失后不再保留失效入口。
                importedProjects.removeAll {
                    removed.contains($0.fileURL) && !FileManager.default.fileExists(atPath: $0.id)
                }
                defaults.set(importedProjects.map(\.id), forKey: Self.projectsKey)
            }
            worktreeMakefiles[directory] = makefiles
            updateProjects()
        }

        guard !changed.isEmpty else { return }
        if selection == .starred {
            reloadTargets()
        } else if let file = selectedProject?.fileURL, changed.contains(where: { makefiles[$0]?.contains(file) == true }) {
            reloadTargets()
        }
    }

    func monitoredRepository(for project: MakeProject) -> URL? {
        importedDirectories.first { directory in
            worktreeMakefiles[directory]?.values.contains { $0.contains(project.fileURL) } == true
        }
    }

    /// 停止自动发现并移除该仓库的工作树分组；手动添加且仍存在的 Makefile 保留。
    func stopMonitoringWorktrees(in directory: URL) {
        guard worktreeMonitors[directory] != nil else { return }
        worktreeMonitors[directory] = nil
        worktreeMakefiles[directory] = nil
        importedDirectories.removeAll { $0 == directory }
        defaults.set(importedDirectories.map(\.path), forKey: Self.directoriesKey)
        updateProjects()
    }

    /// 添加所选路径，重复添加时切换到对应项目。
    func addMakefiles(_ fileURLs: [URL]) {
        let imported = fileURLs.map(MakeProject.init(fileURL:))
        var known = Set(importedProjects.map(\.id))
        importedProjects.append(contentsOf: imported.filter { known.insert($0.id).inserted })
        hiddenWorktreeFiles.subtract(imported.map(\.id))
        defaults.set(importedProjects.map(\.id), forKey: Self.projectsKey)
        defaults.set(hiddenWorktreeFiles.sorted(), forKey: Self.hiddenWorktreeFilesKey)
        updateProjects()
        if let project = imported.last {
            selectProject(project)
        }
    }

    private func updateProjects() {
        let discovered = importedDirectories.flatMap { directory -> [MakeProject] in
            guard let checkouts = worktreeMakefiles[directory] else { return [] }
            return checkouts.keys.sorted { $0.path.localizedStandardCompare($1.path) == .orderedAscending }
                .flatMap { checkouts[$0, default: []] }
                .filter { !hiddenWorktreeFiles.contains($0.path) }
                .map(MakeProject.init(fileURL:))
        }
        var known: Set<String> = []
        let available = (importedProjects + discovered).filter { known.insert($0.id).inserted }
        let removed = projects.filter { !known.contains($0.id) }
        let running = removed.filter { activeRunCount(in: $0) > 0 }
        let oldIndex = projects.firstIndex { selection == .project($0.id) }

        // 文件消失时仍要能查看和停止正在运行的任务，退出后再收走它的入口。
        pendingRemoval = Set(running.map(\.id))
        for project in removed {
            parsedTargets[project.id] = nil
            if !pendingRemoval.contains(project.id) {
                recentRuns[project.id] = nil
                selectedTargets[project.id] = nil
                if selectedStarredTarget?.projectID == project.id { selectedStarredTarget = nil }
            }
        }

        let next = available + running
        if projects.map(\.id) != next.map(\.id) { projects = next }
        if let restoringProjectID, let project = available.first(where: { $0.id == restoringProjectID }) {
            selectProject(project)
        } else if let selectedProject, pendingRemoval.contains(selectedProject.id) {
            loadError = "这个 Makefile 已从工作树中移除。"
        } else if selection != .starred, selectedProject == nil {
            if !projects.isEmpty {
                selectProject(projects[min(oldIndex ?? 0, projects.count - 1)])
            } else {
                selection = nil
                loadError = nil
                defaults.removeObject(forKey: Self.selectedProjectKey)
            }
        }
    }

    func selectProject(_ project: MakeProject) {
        restoringProjectID = nil
        selection = .project(project.id)
        defaults.set(project.id, forKey: Self.selectedProjectKey)
        reloadTargets()
    }

    func selectStarredTargets() {
        restoringProjectID = nil
        selection = .starred
        reloadTargets()
    }

    /// 刷新当前项目，或星标列表涉及的 Makefile。文件读取失败时可再次刷新。
    func reloadTargets() {
        loadError = nil
        let projectsToReload = if selection == .starred {
            projects.filter { starredTargetNames[$0.id] != nil }
        } else {
            selectedProject.map { [$0] } ?? []
        }
        for project in projectsToReload {
            if pendingRemoval.contains(project.id) {
                if selection != .starred { loadError = "这个 Makefile 已从工作树中移除。" }
                continue
            }
            do {
                let text = try String(contentsOf: project.fileURL, encoding: .utf8)
                parsedTargets[project.id] = MakefileParser.targets(in: text)
            } catch {
                parsedTargets[project.id] = nil
                if selection != .starred { loadError = error.localizedDescription }
            }
        }
    }

    func removeSelectedProject() {
        guard let project = selectedProject, canRemoveSelectedProject else { return }
        importedProjects.removeAll { $0.id == project.id }
        if worktreeMakefiles.values.contains(where: { $0.values.joined().contains(project.fileURL) }) {
            hiddenWorktreeFiles.insert(project.id)
            defaults.set(hiddenWorktreeFiles.sorted(), forKey: Self.hiddenWorktreeFilesKey)
        }
        starredTargetNames[project.id] = nil
        defaults.set(importedProjects.map(\.id), forKey: Self.projectsKey)
        defaults.set(starredTargetNames, forKey: Self.starredTargetsKey)
        updateProjects()
    }

    func isStarred(_ entry: ProjectTarget) -> Bool {
        starredTargetNames[entry.project.id]?.contains(entry.target.name) == true
    }

    /// 仅保存 Makefile 路径和 target 名称，描述在刷新时从 Makefile 读取。
    func toggleStar(_ entry: ProjectTarget) {
        let id = entry.id
        var names = starredTargetNames[id.projectID] ?? []
        if let index = names.firstIndex(of: id.name) {
            names.remove(at: index)
            if selectedStarredTarget == id { selectedStarredTarget = nil }
        } else {
            names.append(id.name)
        }
        starredTargetNames[id.projectID] = names.isEmpty ? nil : names
        defaults.set(starredTargetNames, forKey: Self.starredTargetsKey)
    }

    func selectTarget(_ entry: ProjectTarget) {
        if selection == .starred {
            selectedStarredTarget = entry.id
        } else {
            selectedTargets[entry.project.id] = entry.target.name
        }
    }

    func recentRun(for entry: ProjectTarget) -> MakeRun? {
        recentRuns[entry.project.id]?[entry.target.name]
    }

    func canRun(_ entry: ProjectTarget) -> Bool {
        parsedTargets[entry.project.id]?.contains { $0.name == entry.target.name } == true
    }

    func activeRunCount(in project: MakeProject) -> Int {
        recentRuns[project.id]?.values.count(where: { $0.phase.isActive }) ?? 0
    }

    /// 同一项目的同名 target 只保留一个活动任务，不同项目可独立运行。
    func run(_ entry: ProjectTarget) {
        guard canRun(entry), recentRun(for: entry)?.phase.isActive != true else { return }

        let projectID = entry.project.id
        let run = MakeRun(target: entry.target) { [weak self] in
            guard let self else { return }
            // 运行记录先写入索引，启动同步失败时也能从这里读取最终状态。
            switch self.recentRun(for: entry)?.phase {
            case .succeeded?: self.runSounds.playIfEnabled(.succeeded)
            case .failed?: self.runSounds.playIfEnabled(.failed)
            default: break
            }
            if self.pendingRemoval.contains(projectID) { self.updateProjects() }
        }
        recentRuns[entry.project.id, default: [:]][entry.target.name] = run
        selectTarget(entry)
        run.start(in: entry.project)
        if run.phase == .running { runSounds.playIfEnabled(.started) }
    }

    func stop(_ entry: ProjectTarget) {
        selectTarget(entry)
        recentRun(for: entry)?.stop()
    }

    func stopAll() {
        runSounds.stopPlayback()
        for runs in recentRuns.values {
            for run in runs.values {
                run.stop()
            }
        }
    }
}

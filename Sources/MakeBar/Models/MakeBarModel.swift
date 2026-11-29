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
    private static let selectedProjectKey = "selectedMakefilePath"
    private static let starredTargetsKey = "starredTargets"
    private static let logExpandedKey = "logPanelExpanded"
    private static let darkAppearanceKey = "prefersDarkAppearance"

    @ObservationIgnored private let defaults: UserDefaults
    private var recentRuns: [String: [String: MakeRun]] = [:]
    private var selectedTargets: [String: String] = [:]
    private var selectedStarredTarget: ProjectTarget.ID?
    private var parsedTargets: [String: [MakeTarget]] = [:]
    private var starredTargetNames: [String: [String]]
    private var importedDirectories: [URL]

    private(set) var projects: [MakeProject]
    private(set) var selection: Selection?
    private(set) var loadError: String?
    /// 弹层与固定窗口共享折叠状态，切换窗口时保留正在浏览的树枝。
    var collapsedDirectories: Set<URL> = []

    var isLogExpanded: Bool {
        didSet { defaults.set(isLogExpanded, forKey: Self.logExpandedKey) }
    }

    /// 用户首次手动切换主题前，由系统决定面板的外观。
    var prefersDarkAppearance: Bool? {
        didSet { defaults.set(prefersDarkAppearance, forKey: Self.darkAppearanceKey) }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        isLogExpanded = defaults.bool(forKey: Self.logExpandedKey)
        prefersDarkAppearance = defaults.object(forKey: Self.darkAppearanceKey) as? Bool
        projects = (defaults.stringArray(forKey: Self.projectsKey) ?? []).map {
            MakeProject(fileURL: URL(fileURLWithPath: $0))
        }
        importedDirectories = (defaults.stringArray(forKey: Self.directoriesKey) ?? []).map {
            URL(fileURLWithPath: $0, isDirectory: true)
        }
        starredTargetNames = defaults.dictionary(forKey: Self.starredTargetsKey) as? [String: [String]] ?? [:]
        let previousID = defaults.string(forKey: Self.selectedProjectKey)
        if let project = projects.first(where: { $0.id == previousID }) ?? projects.first {
            selectProject(project)
        }
    }

    var projectTree: [MakeProjectNode] {
        MakeProjectNode.tree(projects: projects, directories: importedDirectories)
    }

    var filesPerDirectory: [URL: Int] {
        Dictionary(projects.map { ($0.directoryURL, 1) }, uniquingKeysWith: +)
    }

    var starredTargetCount: Int {
        starredTargetNames.values.reduce(0) { $0 + $1.count }
    }

    /// 从侧栏中最外层的导入目录开始显示路径，独立文件沿用本地目录路径。
    func directoryTrail(for project: MakeProject) -> String {
        let components = project.directoryURL.pathComponents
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
        guard !result.makefiles.isEmpty else { return false }

        var known = Set(importedDirectories.map(\.path))
        importedDirectories.append(contentsOf: result.directories.filter { known.insert($0.path).inserted })
        defaults.set(importedDirectories.map(\.path), forKey: Self.directoriesKey)
        addMakefiles(result.makefiles)
        return true
    }

    /// 添加所选路径，重复添加时切换到对应项目。
    func addMakefiles(_ fileURLs: [URL]) {
        let imported = fileURLs.map(MakeProject.init(fileURL:))
        var known = Set(projects.map(\.id))
        projects.append(contentsOf: imported.filter { known.insert($0.id).inserted })
        defaults.set(projects.map(\.id), forKey: Self.projectsKey)
        if let project = imported.last {
            selectProject(project)
        }
    }

    func selectProject(_ project: MakeProject) {
        selection = .project(project.id)
        defaults.set(project.id, forKey: Self.selectedProjectKey)
        reloadTargets()
    }

    func selectStarredTargets() {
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
        guard let project = selectedProject, canRemoveSelectedProject,
              let index = projects.firstIndex(where: { $0.id == project.id }) else { return }

        projects.remove(at: index)
        recentRuns[project.id] = nil
        selectedTargets[project.id] = nil
        parsedTargets[project.id] = nil
        starredTargetNames[project.id] = nil
        if selectedStarredTarget?.projectID == project.id { selectedStarredTarget = nil }
        defaults.set(projects.map(\.id), forKey: Self.projectsKey)
        defaults.set(starredTargetNames, forKey: Self.starredTargetsKey)

        if projects.isEmpty {
            selection = nil
            defaults.removeObject(forKey: Self.selectedProjectKey)
            loadError = nil
        } else {
            selectProject(projects[min(index, projects.count - 1)])
        }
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

        let run = MakeRun(target: entry.target)
        recentRuns[entry.project.id, default: [:]][entry.target.name] = run
        selectTarget(entry)
        run.start(in: entry.project)
    }

    func stop(_ entry: ProjectTarget) {
        selectTarget(entry)
        recentRun(for: entry)?.stop()
    }

    func stopAll() {
        for runs in recentRuns.values {
            for run in runs.values {
                run.stop()
            }
        }
    }
}

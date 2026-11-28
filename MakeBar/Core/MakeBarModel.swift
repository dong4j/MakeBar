import Foundation
import Observation

/// 管理记住的 Makefile、当前面板选择，以及各项目独立的运行记录。
@MainActor
@Observable
final class MakeBarModel {
    private static let projectsKey = "makefilePaths"
    private static let selectedProjectKey = "selectedMakefilePath"
    private static let logExpandedKey = "logPanelExpanded"
    private static let darkAppearanceKey = "prefersDarkAppearance"

    @ObservationIgnored private let defaults: UserDefaults
    private var recentRuns: [String: [String: MakeRun]] = [:]
    private var selectedTargets: [String: String] = [:]
    private var parsedTargets: [MakeTarget] = []

    private(set) var projects: [MakeProject]
    private(set) var selectedProjectID: String?
    private(set) var loadError: String?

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
        let previousID = defaults.string(forKey: Self.selectedProjectKey)
        if let project = projects.first(where: { $0.id == previousID }) ?? projects.first {
            selectProject(project)
        }
    }

    var selectedProject: MakeProject? {
        projects.first { $0.id == selectedProjectID }
    }

    var selectedTargetName: String? {
        selectedProjectID.flatMap { selectedTargets[$0] }
    }

    var selectedRun: MakeRun? {
        guard let selectedProjectID, let selectedTargetName else { return nil }
        return recentRuns[selectedProjectID]?[selectedTargetName]
    }

    var canRemoveSelectedProject: Bool {
        guard let selectedProject else { return false }
        return activeRunCount(in: selectedProject) == 0
    }

    var targets: [MakeTarget] {
        guard let selectedProjectID, let runs = recentRuns[selectedProjectID] else {
            return parsedTargets
        }

        // 刷新时如果规则已删除，运行中的 target 仍保留停止入口。
        let parsedNames = Set(parsedTargets.map(\.name))
        let runningTargets = runs.values
            .filter { $0.phase.isActive && !parsedNames.contains($0.target.name) }
            .map(\.target)
            .sorted { $0.name < $1.name }
        return parsedTargets + runningTargets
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
        selectedProjectID = project.id
        defaults.set(project.id, forKey: Self.selectedProjectKey)
        reloadTargets()
    }

    /// 从磁盘刷新当前 Makefile。读不到文件时保留项目供重试。
    func reloadTargets() {
        guard let selectedProject else { return }
        do {
            let text = try String(contentsOf: selectedProject.fileURL, encoding: .utf8)
            parsedTargets = MakefileParser.targets(in: text)
            loadError = nil
        } catch {
            parsedTargets = []
            loadError = error.localizedDescription
        }
    }

    func removeSelectedProject() {
        guard let selectedProjectID, canRemoveSelectedProject,
              let index = projects.firstIndex(where: { $0.id == selectedProjectID }) else { return }

        projects.remove(at: index)
        recentRuns[selectedProjectID] = nil
        selectedTargets[selectedProjectID] = nil
        defaults.set(projects.map(\.id), forKey: Self.projectsKey)

        if projects.isEmpty {
            self.selectedProjectID = nil
            defaults.removeObject(forKey: Self.selectedProjectKey)
            parsedTargets = []
            loadError = nil
        } else {
            selectProject(projects[min(index, projects.count - 1)])
        }
    }

    func selectTarget(_ target: MakeTarget) {
        guard let selectedProjectID else { return }
        selectedTargets[selectedProjectID] = target.name
    }

    func recentRun(for target: MakeTarget) -> MakeRun? {
        guard let selectedProjectID else { return nil }
        return recentRuns[selectedProjectID]?[target.name]
    }

    func activeRunCount(in project: MakeProject) -> Int {
        recentRuns[project.id]?.values.count(where: { $0.phase.isActive }) ?? 0
    }

    /// 同一项目的同名 target 只保留一个活动任务，不同项目可独立运行。
    func run(_ target: MakeTarget) {
        guard let selectedProject,
              parsedTargets.contains(where: { $0.name == target.name }),
              recentRun(for: target)?.phase.isActive != true else { return }

        let run = MakeRun(target: target)
        recentRuns[selectedProject.id, default: [:]][target.name] = run
        selectTarget(target)
        run.start(in: selectedProject)
    }

    func stop(_ target: MakeTarget) {
        selectTarget(target)
        recentRun(for: target)?.stop()
    }

    func stopAll() {
        for runs in recentRuns.values {
            for run in runs.values {
                run.stop()
            }
        }
    }
}

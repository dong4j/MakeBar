/// 将 target 和所属 Makefile 一起传给面板，区分跨项目的同名 target。
public nonisolated struct ProjectTarget: Identifiable, Sendable {
    public struct ID: Hashable, Sendable {
        public let projectID: String
        public let name: String

        public init(projectID: String, name: String) {
            self.projectID = projectID
            self.name = name
        }
    }

    public let project: MakeProject
    public let target: MakeTarget

    public var id: ID { ID(projectID: project.id, name: target.name) }

    public init(project: MakeProject, target: MakeTarget) {
        self.project = project
        self.target = target
    }
}

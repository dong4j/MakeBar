/// 将 target 和所属 Makefile 一起传给面板，区分跨项目的同名 target。
nonisolated struct ProjectTarget: Identifiable {
    struct ID: Hashable {
        let projectID: String
        let name: String
    }

    let project: MakeProject
    let target: MakeTarget

    var id: ID { ID(projectID: project.id, name: target.name) }
}

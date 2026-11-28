import Foundation

/// 面板列出的静态 target。名字同时作为同一项目内的日志索引。
nonisolated struct MakeTarget: Equatable, Identifiable {
    let name: String
    let note: String?

    var id: String { name }
}

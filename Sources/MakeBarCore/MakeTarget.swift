import Foundation

/// 面板列出的静态 target。名字同时作为同一项目内的日志索引。
public nonisolated struct MakeTarget: Equatable, Identifiable, Sendable {
    public let name: String
    public let note: String?

    public var id: String { name }

    public init(name: String, note: String?) {
        self.name = name
        self.note = note
    }
}

import Foundation

/// 从 Makefile 文本提取直接声明的 target。导入项目只需读取文件。
public nonisolated enum MakefileParser {
    /// 按规则出现顺序返回 target，并补上只在 `.PHONY` 中声明的名字。
    public static func targets(in source: String) -> [MakeTarget] {
        var targets: [MakeTarget] = []
        var targetIndices: [String: Int] = [:]
        var phonyNames: [String] = []
        var comments: [String] = []
        var defineDepth = 0

        func addTarget(_ name: String, note: String?) {
            if let index = targetIndices[name] {
                if targets[index].note == nil, let note {
                    targets[index] = MakeTarget(name: name, note: note)
                }
                return
            }
            targetIndices[name] = targets.count
            targets.append(MakeTarget(name: name, note: note))
        }

        for rawLine in logicalLines(in: source) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            guard !rawLine.hasPrefix("\t") else {
                comments.removeAll()
                continue
            }
            if line.hasPrefix("#") {
                guard defineDepth == 0 else { continue }
                let note = line.drop(while: { $0 == "#" || $0.isWhitespace })
                if note.contains(where: \.isLetter) {
                    comments.append(String(note))
                } else {
                    comments.removeAll()
                }
                continue
            }

            defer { comments.removeAll() }

            // define 块是变量内容，可能包含尚未生效的规则文本。
            if line.wholeMatch(of: /(?:(?:override|export|private)\s+)*define(?:\s+.*)?/) != nil {
                defineDepth += 1
                continue
            }
            if defineDepth > 0 {
                if line.wholeMatch(of: /endef(?:\s*(?:#.*)?)?/) != nil {
                    defineDepth -= 1
                }
                continue
            }

            let code = line.prefix(while: { $0 != "#" })
            guard let colon = code.firstIndex(of: ":") else { continue }
            let names = code[..<colon].trimmingCharacters(in: .whitespaces)
            let suffix = code[code.index(after: colon)...]
            if names == ".PHONY" {
                phonyNames.append(contentsOf: literalTargets(in: suffix))
                continue
            }

            guard !names.contains("="),
                  !names.hasPrefix("include "),
                  !names.hasPrefix("-include "),
                  !names.hasPrefix("sinclude "),
                  !suffix.hasPrefix("="),
                  !suffix.hasPrefix(":="),
                  !suffix.hasPrefix("::=")
            else { continue }

            let prerequisites = suffix.drop(while: { $0 == ":" || $0.isWhitespace })
            // `target: VAR = value` 为已有 target 设变量，本身不会声明一条规则。
            guard prerequisites.prefixMatch(
                of: /(?:(?:override|export|private)\s+)*[\w.-]+\s*(?:[+?!]?=|:{1,3}=)/
            ) == nil else { continue }

            let comment = line[code.endIndex...]
            let inlineNote = comment.hasPrefix("##")
                ? comment.dropFirst(2).trimmingCharacters(in: .whitespaces)
                : ""
            let precedingNote = comments.isEmpty ? nil : comments.joined(separator: " ")
            let note = inlineNote.isEmpty ? precedingNote : inlineNote

            for name in literalTargets(in: names[...]) {
                addTarget(name, note: note)
            }
        }

        for name in phonyNames {
            addTarget(name, note: nil)
        }
        return targets
    }

    /// 合并续行时保留行首 Tab，避免把跨行的 recipe 当成 target。
    private static func logicalLines(in source: String) -> [String] {
        var result: [String] = []
        var pending = ""
        for physicalLine in source.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline) {
            let backslashCount = physicalLine.reversed().prefix(while: { $0 == "\\" }).count
            if backslashCount.isMultiple(of: 2) {
                result.append(pending + physicalLine)
                pending = ""
            } else {
                pending += physicalLine.dropLast() + " "
            }
        }
        if !pending.isEmpty {
            result.append(pending)
        }
        return result
    }

    private static func literalTargets(in text: Substring) -> [String] {
        text.split(whereSeparator: \.isWhitespace).compactMap { name in
            guard !name.hasPrefix("."), name.wholeMatch(of: #/[\p{L}\p{N}_./@+-]+/#) != nil else {
                return nil
            }
            return String(name)
        }
    }
}

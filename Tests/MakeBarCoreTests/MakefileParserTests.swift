import Testing
@testable import MakeBarCore

/// 验证 Makefile 规则注释和 `.PHONY` target 的解析顺序。
struct MakefileParserTests {
    @Test func parsesTargetsInDeclarationOrder() {
        let source = """
        # 运行开发服务
        run:
        \t@echo run

        build: ## 构建产物
        build: run
        .PHONY: check
        """

        let targets = MakefileParser.targets(in: source)

        #expect(targets.map(\.name) == ["run", "build", "check"])
        #expect(targets.map(\.note) == ["运行开发服务", "构建产物", nil])
    }
}

import BumperBowlingCore
import Testing

struct EnumDecisionRulesTests {
    @Test(arguments: [
        """
        if case .failed(.reportUnavailable) = self { return true }
        return false
        """,
        "if case .checking = state { true } else { false }",
        """
        guard case .loaded = state else { return false }
        return isCurrent
        """,
    ])
    func `case tests cannot silently pick a Boolean for future states`(_ body: String) throws {
        let source = "var shouldRetry: Bool { \(body) }"
        let report = try evaluate(
            source,
            path: "Apple/Apps/Where/WhereUI/Sources/Report.swift",
            component: .whereUI,
        )
        let violation = try #require(report.violations.first)
        #expect(report.violations.count == 1)
        #expect(violation.rule.id == "swift.boolean_case_fallback")
        #expect(violation.rule.severity == .error)
        #expect(violation.message.contains("exhaustive switch"))

        let test = try evaluate(
            source,
            path: "Apple/Apps/Where/WhereUI/Tests/ReportTests.swift",
            component: .loggingTests,
        )
        #expect(test.violations.isEmpty)
    }

    @Test
    func `exhaustive decisions and event payload extraction pass`() throws {
        let report = try evaluate(
            """
            var shouldRetry: Bool {
                switch self {
                    case .failed(.reportUnavailable): true
                    case .idle, .loaded, .failed(.clearFailed): false
                }
            }
            func handle(_ event: Event) -> Bool {
                guard case .selected(let item) = event else { return false }
                return select(item)
            }
            """,
            path: "Apple/Apps/Where/WhereUI/Sources/Report.swift",
            component: .whereUI,
        )
        #expect(report.violations.isEmpty)
    }

    private func evaluate(
        _ source: String,
        path: RelativeFilePath,
        component: WhereComponent,
    ) throws -> RuleReport {
        try bumper.evaluate(
            RepositoryInput(
                architecture: bumper.architecture,
                files: [SourceInput(
                    path: path,
                    component: ComponentID(component.rawValue),
                    source: source,
                )],
            ),
        )
    }
}

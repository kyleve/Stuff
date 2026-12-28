import Foundation
import MrReviewAPI
@testable import MrReviewServiceCore
import Testing

@Test func pullSyntaxKeepsEachBlobsGrammarStateAndOriginalCoordinates() async throws {
    let host = try await RuleFixture()
    let common = "let a = 0\nlet b = 1\nlet c = 2\n"
    try host.git.write("Example.swift", "/*\n" + common + "let old = 3\n*/\n")
    let base = try host.git.commit("refs/heads/branch-1")
    try host.git.write("Example.swift", "// a\n// b\n" + common + "let value = 4\n// end\n")
    try host.git.write("Example.tla", "---- MODULE Example ----\n====\n")
    let head = try host.git.commit("refs/pull/2/head")
    host.snapshot.value.withLock {
        $0.base = base
        $0.head = head
    }
    let file = try await host.read("Example.swift")
    let library = host.library
    let token = host.token
    // The old hunk starts inside a comment whose opener is in another hunk.
    let narrow = try await library.pullSyntax(file, context: 0, token: token)
    #expect(narrow.old.contains { $0.line == 5 && $0.kind == .comment })
    #expect(narrow.new.contains { $0.line == 6 && $0.kind == .keyword })
    #expect(narrow.old.allSatisfy { [1, 5, 6].contains($0.line) })
    #expect(narrow.new.allSatisfy { [1, 2, 6, 7].contains($0.line) })

    // The same unchanged text is now visible at different offsets on each side.
    let wider = try await library.pullSyntax(file, context: 1, token: token)
    #expect(wider.old.contains { $0.line == 4 && $0.kind == .comment })
    #expect(wider.new.contains { $0.line == 5 && $0.kind == .keyword })
    let tla = try await host.read("Example.tla")
    let plain = try await library.pullSyntax(tla, context: 3, token: token)
    #expect(plain == SyntaxPatch(old: [], new: []))
    await library.shutdown()
}

@Test func pullSyntaxRequiresAnAuthorizedBoundedReadOfThePinnedFile() async throws {
    let host = try await RuleFixture()
    let file = try await host.read()
    let library = host.library
    let token = host.token
    await #expect(throws: Access.unauthorized) {
        try await library.pullSyntax(file, context: 3, token: "unpaired")
    }
    for context in [-1, 100_001] {
        await #expect(throws: Access.invalid) {
            try await library.pullSyntax(file, context: context, token: token)
        }
    }
    let missing = PullRead(
        id: file.id,
        registration: file.registration,
        comparison: file.comparison,
        fileID: "missing",
    )
    await #expect(throws: Access.invalid) {
        try await library.pullSyntax(missing, context: 3, token: token)
    }
    await #expect(throws: Access.unsupported) {
        try await library.snippetSyntax(
            "swift",
            source: String(repeating: "é", count: 32769),
            token: token,
        )
    }
    let runs = try await library.snippetSyntax("JSON", source: "true", token: token)
    #expect(runs == [SyntaxRun(line: 1, start: 0, length: 4, kind: .literal)])
    await library.shutdown()
}

@Test func clippedMarkdownKeepsOnlyTheVisibleCodeAndDiagramLinesOnEachSide() throws {
    let fixture = try GitFixture()
    let path = "Guide.md"
    func page(_ body: String, _ edge: String) -> String {
        """
        # Example

        ```swift
        let a = 0
        \(body)
        ```

        ~~~mermaid
        flowchart LR
        \(edge)
        ~~~

        ## End
        """
    }
    try fixture.write(path, page("let b = 1", "A --> B"))
    let base = try fixture.commit("refs/heads/main")
    try fixture.write(path, page("let b = 2\nlet c = 3", "A --> C"))
    let head = try fixture.commit("refs/pull/7/head")
    let git = fixture.store()
    let diff = try git.pin(number: 7, baseRef: "main", base: base, head: head)
    let file = try #require(diff.files.first)
    let patch = try git.patch(diff: diff, fileID: file.id, context: 1)
    #expect(patch.oldCodeLines == IndexSet([4, 5, 6, 9, 10, 11]))
    #expect(patch.newCodeLines == IndexSet([4, 5, 6, 7, 10, 11, 12]))
    let full = try git.patch(diff: diff, fileID: file.id, context: 20)
    #expect(full.oldCodeLines == nil && full.newCodeLines == nil)
}

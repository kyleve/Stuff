import Foundation
import MrReviewAPI
import Testing

@Test func syntaxRequestsRoundTripOnlyInTheBody() throws {
    let file = PullRead(
        id: PullID(repository: "owner/Repo", number: 17),
        registration: UUID(),
        comparison: "version",
        fileID: "file",
    )
    let target = ProgressTarget(
        review: .plan(.init(reviewID: "plan", pageID: "page")),
        fileID: "page",
        fingerprint: "digest",
        generation: UUID(),
    )
    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    for request: SyntaxRequest in [
        .patch(file, context: 10),
        .progress(target, part: 1),
        .snippet(language: "swift", source: "let text = \"🌟\"\n"),
    ] {
        let query = PullQuery.syntax(request)
        #expect(ReadResource(query) == nil)
        let data = try encoder.encode(query)
        let result = try JSONDecoder().decode(PullQuery.self, from: data)
        #expect(try encoder.encode(result) == data)
    }
    let patch = SyntaxPatch(
        old: [.init(line: 8, start: 3, length: 6, kind: .string)],
        new: [.init(line: 9, start: 0, length: 3, kind: .keyword)],
    )
    let bytes = try encoder.encode(patch)
    #expect(try JSONDecoder().decode(SyntaxPatch.self, from: bytes) == patch)
}

@Test func syntaxSelectsBundledGrammarsByFilenameOrFenceHint() {
    #expect(SyntaxLanguage.file("Sources/Example.SWIFT") == "swift")
    #expect(SyntaxLanguage.file("plans/review/files/01.md.source") == "markdown")
    #expect(SyntaxLanguage.file("Build/Dockerfile") == "docker")
    #expect(SyntaxLanguage.file("App/Package.resolved") == "json")
    #expect(SyntaxLanguage.grammar("py title=example.py") == "python")
    #expect(SyntaxLanguage.file("Models/Review.tla") == nil)
    #expect(SyntaxLanguage.grammar("PlusCal") == nil)
    #expect(SyntaxLanguage.grammar("../swift") == nil)
}

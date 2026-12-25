import Foundation
import MrReviewAPI
@testable import MrReviewServiceCore
import Synchronization
import Testing

@Test(arguments: ["user", "replacement"], [false, true])
func discussionAccessLossDuringAnAccessLease(viewer: String, partial: Bool) async throws {
    let connected = Mutex(false)
    let client = GitHubDiscussion(
        graph: { _ in
            guard connected.withLock({ $0 }) else { throw Access.unavailable }
            let errors = partial ? #","errors":[{"type":"NOT_FOUND","path":["repository"]}]"# : ""
            return Data("""
            {"data":{"viewer":{"id":"\(viewer)","login":"owner"},"repository":null}\(errors)}
            """.utf8)
        },
        rest: { _ in throw Access.invalid },
    )
    let host = try await RuleFixture(discussionClient: client)
    let library = host.library
    let token = host.token
    _ = try await library.perform(.catalog(.enable("Example/Second")))
    let target = try await host.read()
    let pin = PullDestination(
        id: target.id,
        registration: target.registration,
        comparison: target.comparison,
        fileID: target.fileID,
        side: .new,
        lines: 1 ... 1,
    )
    let draft = CodeDraft(
        id: UUID(),
        version: UUID(),
        parent: nil,
        anchor: CodeAnchor(
            target: target,
            commit: host.snapshot.value.withLock { $0.head },
            path: "reader.txt",
            side: .new,
            lines: 1 ... 1,
            quote: "new",
        ),
        threadID: nil,
        body: "Private draft",
        includesAgentText: false,
    )
    _ = try await library.code(pin, operation: .save(draft), token: token)

    // A transient outage keeps the full private workspace available.
    let data = try await library.code(pin, operation: .read, token: token)
    let saved = try JSONDecoder().decode(CodeWorkspace.self, from: data)
    #expect(saved.issue != nil)
    #expect(saved.drafts == [draft])
    #expect(try await library.pullSources(token: token).count == 2)

    // The same read now has evidence of an explicit loss of access.
    connected.withLock { $0 = true }
    await #expect(throws: Access.denied) {
        try await library.code(pin, operation: .read, token: token)
    }
    let remaining = try await library.pullSources(token: token)
    #expect(remaining.map(\.name) == (viewer == "user" ? ["Example/Second"] : []))
    await #expect(throws: Access.denied) {
        try await library.verifyPullAccess(id: target.id, token: token)
    }
    await library.shutdown()
}

@Test(arguments: [
    #"{"type":"FORBIDDEN","path":["result"]}"#,
    #"{"type":"FORBIDDEN","path":["result","thread"]}"#,
    #"{"type":"FORBIDDEN"}"#,
])
func forbiddenMutationDoesNotRetireReadAccess(problem: String) {
    let bytes = Data("""
    {"data":{"result":null},"errors":[\(problem)]}
    """.utf8)
    let client = GitHubDiscussion(
        graph: { _ in bytes },
        rest: { _ in throw Access.invalid },
        writesEnabled: true,
    )
    #expect(throws: Access.unavailable) { try client.perform(.resolve(UUID(), "thread", true)) }
}

@Test func deliveryStillRejectsInvalidCredentials() {
    let client = GitHubDiscussion(
        graph: { _ in Data(#"{"errors":[{"type":"UNAUTHORIZED"}]}"#.utf8) },
        rest: { _ in throw Access.invalid },
        writesEnabled: true,
    )
    #expect(throws: Access.denied) { try client.perform(.resolve(UUID(), "thread", true)) }
}

@Test(arguments: [("replacement", "Example/Reader"), ("repo", "Example/Different")])
func partialGraphQLResponseStillIdentifiesTheRepository(id: String, name: String) {
    let bytes = Data("""
    {"data":{"viewer":{"id":"user","login":"owner"},
     "repository":{"id":"\(id)","nameWithOwner":"\(name)","pullRequest":null}},
     "errors":[{"type":"NOT_FOUND","path":["repository","pullRequest"]}]}
    """.utf8)
    let discussion = GitHubDiscussion(
        graph: { _ in bytes },
        rest: { _ in throw Access.invalid },
    )
    #expect(throws: Access.denied) { try discussion.read(Fixture.enabled, number: 2) }
    let catalog = GitHubPulls { _ in bytes }
    #expect(throws: Access.denied) { try catalog.metadata(Fixture.enabled, number: 2) }
}

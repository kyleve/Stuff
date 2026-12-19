import Foundation
import MrReviewAPI
@testable import MrReviewServiceCore
import Synchronization
import Testing

@Test func privateDraftForksPreserveBothTextsAndNeverResurrectTheParent() async throws {
    let host = try await RuleFixture()
    let target = try await host.read()
    let pin = PullDestination(
        id: target.id,
        registration: target.registration,
        comparison: target.comparison,
        fileID: target.fileID,
        side: .new,
        lines: 1 ... 1,
        threadID: "PRRT_example",
    )
    #expect(PullDestination(url: pin.url) == pin)
    let anchor = CodeAnchor(
        target: target,
        commit: host.snapshot.value.withLock { $0.head },
        path: "reader.txt",
        side: .new,
        lines: 1 ... 1,
        quote: "new",
    )
    let id = UUID()
    func draft(_ text: String, parent: UUID? = nil) -> CodeDraft {
        CodeDraft(
            id: id,
            version: UUID(),
            parent: parent,
            anchor: anchor,
            threadID: nil,
            body: text,
            includesAgentText: false,
        )
    }
    let first = draft("First")
    let phone = draft("Phone", parent: first.version)
    let mac = draft("Mac", parent: first.version)
    let library = host.library
    let token = host.token
    _ = try await library.code(pin, operation: .save(first), token: token)
    let refused = draft(String(repeating: "a", count: 60001), parent: first.version)
    await #expect(throws: Access.invalid) {
        try await library.code(pin, operation: .save(refused), token: token)
    }
    // Both corrections replace the last accepted version. The journal
    // has no entry for the refused edit between it and these two saves.
    for item in [phone, phone, mac, first] {
        _ = try await library.code(pin, operation: .save(item), token: token)
    }
    let bytes = try await library.code(pin, operation: .save(mac), token: token)
    let workspace = try JSONDecoder().decode(CodeWorkspace.self, from: bytes)
    #expect(Set(workspace.drafts) == [phone, mac])
    #expect(workspace.feedback == nil && workspace.submissions.isEmpty)
    #expect(workspace.origins.isEmpty)
    let changed = CodeAnchor(
        target: target,
        commit: anchor.commit,
        path: anchor.path,
        side: .new,
        lines: 1 ... 1,
        quote: "other",
    )
    let wrong = CodeDraft(
        id: id,
        version: UUID(),
        parent: nil,
        anchor: changed,
        threadID: nil,
        body: "private",
        includesAgentText: false,
    )
    await #expect(throws: Access.stale) { try await library.code(
        pin,
        operation: .save(wrong),
        token: token,
    ) }
    _ = try await library.perform(.catalog(.retire(target.id.repository)))
    await #expect(throws: Access.self) { try await library.code(
        pin,
        operation: .save(phone),
        token: token,
    ) }
    await library.shutdown()
}

@Test func privateQuestionsUseThePathAndCommitOfEachRenameSide() async throws {
    let host = try await RuleFixture(model: WorldCoverageAgent())
    let git = host.git
    let retained = "Kept line one\nKept line two\nKept line three\n"
    try git.write("reader.txt", "before\n" + retained)
    let base = try git.commit("refs/heads/branch-1")
    _ = try git.tree.git("mv", "reader.txt", "renamed.txt")
    try git.write("renamed.txt", "after\n" + retained)
    let head = try git.commit("refs/pull/2/head")
    host.snapshot.value.withLock { $0.base = base; $0.head = head }
    let target = try await host.read("renamed.txt")
    let pin = PullDestination(
        id: target.id,
        registration: target.registration,
        comparison: target.comparison,
        fileID: nil,
        side: nil,
        lines: nil,
    )
    for side in [PullSide.old, .new] {
        func ask(path: String) -> CodeOperation {
            .ask(CodeQuestion(
                id: UUID(),
                anchor: CodeAnchor(
                    target: target,
                    commit: side == .old ? base : head,
                    path: path,
                    side: side,
                    lines: 1 ... 1,
                    quote: side == .old ? "before" : "after",
                ),
                origin: CodeOrigin(id: "agent", label: "PR conversation"),
                previous: nil,
                text: "Explain this change",
            ))
        }
        let correct = ask(path: side == .old ? "reader.txt" : "renamed.txt")
        _ = try await host.library.code(pin, operation: correct, token: host.token)
        let wrong = ask(path: side == .old ? "renamed.txt" : "reader.txt")
        await #expect(throws: Access.stale) {
            try await host.library.code(pin, operation: wrong, token: host.token)
        }
    }
    let journal = try #require(await host.library.state.code?.values.first)
    #expect(journal.questions.map(\.question.anchor.path) == ["reader.txt", "renamed.txt"])
    await host.library.shutdown()
}

private final class ExcerptAgent: AnswerModel {
    let routeID = Mutex(UUID().uuidString)
    let calls = AsyncStream<(String, CheckedContinuation<String, Never>)>.makeStream()
    func route(series _: String, identity: String) -> AgentRoute? {
        AgentRoute(id: routeID.withLock { $0 }, registration: identity, thread: "fixture")
    }

    func answer(
        _: String,
        route _: AgentRoute,
        authorize _: @escaping @Sendable () async throws -> Void,
    ) async throws -> String {
        throw Access.denied
    }

    func codeAnswer(
        _ prompt: String,
        route _: AgentRoute,
        authorize: @escaping @Sendable () async throws -> Void,
    ) async throws -> String {
        try await authorize()
        return await withCheckedContinuation { calls.continuation.yield((prompt, $0)) }
    }
}

private enum AnswerOutcome: CaseIterable, Sendable {
    case deliver
    case rebind
    case shutdown
    case revoke
}

@Test(.timeLimit(.minutes(1)), arguments: AnswerOutcome.allCases)
private func privateCodeAnswerChecksAuthorityThroughDelivery(outcome: AnswerOutcome) async throws {
    let agent = ExcerptAgent()
    let host = try await RuleFixture(model: agent)
    let target = try await host.read()
    let pin = PullDestination(
        id: target.id,
        registration: target.registration,
        comparison: target.comparison,
        fileID: nil,
        side: nil,
        lines: nil,
    )
    let anchor = CodeAnchor(
        target: target,
        commit: host.snapshot.value.withLock { $0.head },
        path: "reader.txt",
        side: .new,
        lines: 1 ... 1,
        quote: "new",
    )
    let question = CodeQuestion(
        id: UUID(),
        anchor: anchor,
        origin: CodeOrigin(id: agent.routeID.withLock { $0 }, label: "PR conversation"),
        previous: nil,
        text: "Explain this change",
    )
    let library = host.library
    let token = host.token
    try Data("Unrelated private checkout text".utf8)
        .write(to: host.catalog.checkout.appending(path: "private.txt"))
    var calls = agent.calls.stream.makeAsyncIterator()
    _ = try await library.code(pin, operation: .ask(question), token: token)
    let (prompt, reply) = try #require(await calls.next())
    let running = await library.codeTasks
    let task = try #require(running[question.id]?.task)
    let grant = try await library.authorize(token)
    let replacement = ReviewGenerationRequest(device: grant.device, replacement: UUID())
    let observation = DeviceObservation(app: nil, platform: nil)
    // The provider has checked its authorization and the HTTP request ended.
    // It can still send the excerpt until the task returns.
    await #expect(throws: Access.unavailable) {
        try await library.negotiate(token: token, request: replacement, observation: observation)
    }
    var shutdown: Task<Void, Never>?
    switch outcome {
        case .deliver: break
        case .rebind: agent.routeID.withLock { $0 = UUID().uuidString }
        case .shutdown:
            shutdown = Task { await library.shutdown() }
            while await !(library.isStopped) {
                await Task.yield()
            }
        case .revoke:
            _ = try await library.perform(.revoke(grant.id))
    }
    reply.resume(returning: "Only the selected line was available.")
    await task.value
    await shutdown?.value
    #expect(prompt.contains("Explain this change") && prompt.contains("reader.txt"))
    #expect(!prompt.contains("Unrelated private checkout text"))
    if outcome == .deliver {
        _ = try await library.code(pin, operation: .ask(question), token: token)
        let accepted = try await library.negotiate(
            token: token,
            request: replacement,
            observation: observation,
        )
        #expect(accepted.device == replacement.replacement)
    }
    let records = try #require(await library.state.code?.values.first)
    #expect(records.questions.count == 1)
    #expect((records.questions.first?.answer != nil) == (outcome == .deliver))
    // A stale failure callback cannot write a synthetic error into the journal.
    #expect((records.questions.first?.issue != nil) == (outcome == .rebind))
    #expect(records.drafts.isEmpty && records.submissions.isEmpty)
    await library.shutdown()
}

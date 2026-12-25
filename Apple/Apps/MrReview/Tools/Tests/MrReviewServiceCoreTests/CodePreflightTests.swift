import Foundation
import MrReviewAPI
@testable import MrReviewServiceCore
import Synchronization
import Testing

@Test func cancellationDuringReviewPreflight() async throws {
    let reply = Mutex(Data())
    let compare = Mutex(Data())
    let writes = Mutex(0)
    let armed = Mutex(false)
    let (started, continuation) = AsyncStream.makeStream(of: Void.self)
    let release = DispatchSemaphore(value: 0)
    let client = GitHubDiscussion(
        graph: { data in
            let text = String(decoding: data, as: UTF8.self)
            if text.contains("mutation") {
                writes.withLock { $0 += 1 }
                throw Access.invalid
            }
            let shouldPause = armed.withLock { shouldPause in
                defer { shouldPause = false }
                return shouldPause
            }
            if shouldPause {
                continuation.yield(())
                guard release.wait(timeout: .now() + 8) == .success else { throw Access.invalid }
            }
            return reply.withLock { $0 }
        },
        rest: { args in
            guard args.contains("GET") else { throw Access.invalid }
            if args.last?.contains("compare/") == true {
                return compare.withLock { $0 }
            }
            return Data(
                #"[{"filename":"reader.txt","additions":1,"deletions":1,"patch":"@@ -1 +1 @@\n-old\n+new"},{"filename":".mrreview/review.toml","additions":1,"deletions":1}]"#
                    .utf8,
            )
        },
        writesEnabled: true,
    )
    let host = try await RuleFixture(discussionClient: client)
    let target = try await host.read()
    let library = host.library
    let token = host.token
    let state = host.snapshot.value.withLock { $0 }
    let none = #"{"totalCount":0,"nodes":[],"pageInfo":{"hasNextPage":false,"endCursor":null}}"#
    let fields = ",\"id\":\"review-pull\",\"changedFiles\":2,\"comments\":\(none),\"reviews\":\(none),\"reviewThreads\":\(none)"
    let item = Fixture.pull(2, extra: fields).replacingOccurrences(
        of: String(repeating: "a", count: 40),
        with: state.base,
    ).replacingOccurrences(of: String(repeating: "b", count: 40), with: state.head)
    reply.withLock { $0 = Fixture.response(",\"pullRequest\":\(item)") }
    compare.withLock { $0 = Data("{\"merge_base_commit\":{\"sha\":\"\(state.base)\"}}".utf8) }
    let pin = PullDestination(
        id: target.id,
        registration: target.registration,
        comparison: target.comparison,
        fileID: target.fileID,
        side: .new,
        lines: 1 ... 1,
    )
    let anchor = CodeAnchor(
        target: target,
        commit: state.head,
        path: "reader.txt",
        side: .new,
        lines: 1 ... 1,
        quote: "new",
    )
    let draft = CodeDraft(
        id: UUID(),
        version: UUID(),
        parent: nil,
        anchor: anchor,
        threadID: nil,
        body: "disposable preflight",
        includesAgentText: false,
    )
    _ = try await library.code(pin, operation: .save(draft), token: token)
    let raw = try await library.code(pin, operation: .preview([draft.version]), token: token)
    let preview = try JSONDecoder().decode(CodePreview.self, from: raw)
    let id = UUID()
    armed.withLock { $0 = true }
    let request = Task {
        defer { continuation.finish() }
        return try await library.code(pin, operation: .submit(id, preview), token: token)
    }

    var iterator = started.makeAsyncIterator()
    _ = await iterator.next()
    request.cancel()
    release.signal()

    do {
        _ = try await request.value
        Issue.record("Cancellation should interrupt preflight")
    } catch is CancellationError {}
    let bytes = try await library.code(pin, operation: .read, token: token)
    let workspace = try JSONDecoder().decode(CodeWorkspace.self, from: bytes)

    let saved = try #require(workspace.submissions.first)
    #expect(saved.stage == .ready)
    #expect(saved.outstanding == nil)
    #expect(workspace.drafts == [draft])
    let checked = try await library.code(pin, operation: .reconcile(id), token: token)
    let again = try JSONDecoder().decode(CodeWorkspace.self, from: checked)
    let before = try #require(workspace.captureOrder)
    let after = try #require(again.captureOrder)
    #expect(before < after)
    #expect(again.originComparison == pin.comparison)
    #expect(again.submissions.first?.stage == .ready)
    #expect(writes.withLock { $0 } == 0)
    await library.shutdown()
}

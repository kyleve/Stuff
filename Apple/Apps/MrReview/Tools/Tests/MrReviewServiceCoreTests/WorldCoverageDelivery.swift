import Foundation
import MrReviewAPI
@testable import MrReviewCore
@testable import MrReviewServiceCore
import Testing

extension WorldChecks {
    func delivery() async throws {
        let pair = try await ReviewTestWorldTestsDispatch.Pair(world)
        let pin = pair.phoneReview.codeDestination
        let github = pair.github
        let draft = pair.draft("Review this")
        try await pair.save(draft)
        try github.expect([.read, .compare, .files])
        let preview = try await pull(.code(pin, .preview([draft.version])), as: CodePreview.self)
        #expect(preview.drafts == [draft] && preview.scope.head == pair.anchor.commit)

        let id = pair.operation
        let dispatch = ReviewTestWorldTestsDispatch()
        var writes: [WorldGitHub.Write] = [
            .create(id),
            .add(id, draft, commentID: "41"),
            .submit(id),
        ]
        try github.expect(dispatch.delivery(writes) + dispatch.preflight)
        let published = try await pull(.code(pin, .submit(id, preview)), as: CodeWorkspace.self)
        let receipt = try #require(published.submissions.first?.receipts.first)
        #expect(receipt.version == draft.version && receipt.commentID == "41")
        #expect(receipt.published && published.drafts.isEmpty)

        try github.expect([.read])
        let checked = try await pull(.code(pin, .reconcile(id)), as: CodeWorkspace.self)
        #expect(checked.submissions.first?.receipts == [receipt])
        var thread = try #require(checked.feedback?.threads.first { $0.id == "topic" })
        for resolve in [true, false] {
            let operation = UUID()
            let write = WorldGitHub.Write.thread(operation, resolve: resolve)
            try github.expect([.read, .accept(write), .read])
            let action = CodeOperation.thread(operation, thread, resolve: resolve)
            let result = try await pull(.code(pin, action), as: CodeWorkspace.self)
            let held = try #require(result.actions.last)
            #expect(held.stage == .observed && held.id == operation)
            let current = try #require(held.observed)
            #expect(current.id == thread.id && current.resolved == resolve)
            thread = current
            writes.append(write)
        }
        #expect(github.accepted == writes && github.attempts == writes.count)
    }

    func discard() async throws {
        let pair = try await ReviewTestWorldTestsDispatch.Pair(world)
        let draft = pair.draft("Keep my local comment")
        try await pair.save(draft)
        let preview = try await pair.preview([draft])
        let id = pair.operation
        let dispatch = ReviewTestWorldTestsDispatch()
        let lost = WorldGitHub.Write.add(id, draft, commentID: "41")
        try pair.github
            .expect(dispatch.delivery([.create(id)]) + dispatch.preflight + [.loseReply(lost)])
        await #expect(throws: ReviewClientError.server(503)) {
            try await pair.phone.changeCode(pair.phoneReview, .submit(id, preview))
        }
        try pair.github.expect([.missingReview, .node(exists: false), .missingReview])
        let pin = pair.phoneReview.codeDestination
        let result = try await pull(.code(pin, .confirmDiscard(id)), as: CodeWorkspace.self)
        #expect(result.submissions.first?.stage == .discarded)
        #expect(result.submissions.first?.holdsDrafts == false)
        #expect(result.drafts == [draft])
        let observed = try await pair.mac.codeWorkspace(pair.macReview)
        #expect(observed.submissions == result.submissions && observed.drafts == [draft])
        #expect(pair.github.accepted == [.create(id), lost] && pair.github.attempts == 2)
    }
}

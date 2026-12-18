import Foundation
import MrReviewAPI
@testable import MrReviewCore
import MrReviewDocuments
@testable import MrReviewServiceCore
import Testing

extension WorldChecks {
    @discardableResult
    private func accept(
        _ action: DiscussionAction,
        viewed: DiscussionVersion? = nil,
    ) async throws -> String {
        let mutation = DiscussionMutation(action: action, viewed: viewed)
        let receipt = try await send(.observed(action)) { try await $0.send(
            reviewID: world.planID,
            mutation: mutation,
        ) }
        try #require(receipt.eventID == mutation.id)
        let saved = try PlanLibrary(root: world.repository.checkout)
            .discussion(series: Fixture.series)
        let events = saved.threads.flatMap(\.events) + saved.guidance.flatMap(\.events)
        #expect(events.filter { $0.id == mutation.id }.map(\.action) == [action])
        return receipt.eventID
    }

    private func forbidden(
        _ action: DiscussionAction,
        viewed: DiscussionVersion? = nil,
    ) async throws {
        let mutation = DiscussionMutation(action: action, viewed: viewed)
        let documents = try PlanLibrary(root: world.repository.checkout)
        let before = try documents.discussion(series: Fixture.series)
        try await reject(.observed(action), 422) { try await $0.send(
            reviewID: world.planID,
            mutation: mutation,
        ) }
        #expect(try documents.discussion(series: Fixture.series) == before)
    }

    func discussion() async throws {
        let id = world.planID
        let mac = try #require(world.mac.session.grant?.pairing)
        let draft = ReviewDraft(
            draftID: UUID().uuidString.lowercased(),
            versionID: UUID().uuidString.lowercased(),
            parentVersionID: nil,
            payload: Data("Private".utf8),
        )
        let saved = try await send(.saveDraft) { try await $0.drafts(
            reviewID: id,
            change: .save(draft),
        ) }
        #expect(saved == [draft])
        let shared = try await send(.drafts, with: mac) { try await $0.drafts(
            reviewID: id,
            change: nil,
        ) }
        #expect(shared == [draft])
        let removed = try await send(.removeDraft, with: mac) {
            try await $0.drafts(
                reviewID: id,
                change: .remove(draftID: draft.draftID, versionID: draft.versionID),
            )
        }
        #expect(removed.isEmpty)
        #expect(try world.saved().isEmpty)

        let mutation = try await world.post("Can I reply here?")
        guard case let .post(anchor, _, _, _, _, _, _) = mutation.action else {
            throw ReviewClientError.invalidResponse
        }
        let thread = try await accept(mutation.action)
        let view = DiscussionVersion(digest: anchor.digest)
        let snapshot = try await send(.discussion, with: mac) { try await $0.discussion(
            reviewID: id,
            revision: nil,
        ) }
        #expect(snapshot.threads.first?.id == thread)
        #expect(snapshot.captureOrder != nil)
        let answers = try await send(.answers) { try await $0.answers(reviewID: id, retry: nil) }
        #expect(answers.jobs.isEmpty && answers.agent == nil)
        try await forbidden(.reply(
            threadID: thread,
            requestID: thread,
            assignmentID: thread,
            openingID: thread,
            body: "Impostor",
        ), viewed: view)
        let edit = DiscussionAction.startEdit(
            recordID: thread,
            requestID: thread,
            assignmentID: thread,
        )
        try await forbidden(edit)

        let clearance = try await send(.clearance) { try await $0.clearance(reviewID: id) }
        #expect(clearance.checkedAt == nil)
        let batch = try await send(.batch) { try await $0.previewBatch(
            reviewID: id,
            requestIDs: [thread],
        ) }
        #expect(batch.requestIDs == [thread])
        try await home(batch)

        let documents = try PlanLibrary(root: world.repository.checkout)
        func agent(_ action: DiscussionAction) throws -> String {
            try documents.apply(
                series: Fixture.series,
                mutation: .init(action: action),
                actor: .agent("Fixture"),
            ).eventID
        }
        let began = try agent(edit)
        let cancelled = try await accept(.cancel(
            recordID: thread,
            expected: began,
            requestID: thread,
        ))
        let reconciled = try await accept(.reconcile(
            recordID: thread,
            expected: cancelled,
            reason: "Checked work",
        ))
        let attached = try await accept(.reattach(
            recordID: thread,
            expected: reconciled,
            anchor: anchor,
        ))
        let closed = try await accept(.resolve(threadID: thread, expected: attached))
        let reopened = try await accept(.reopen(threadID: thread, expected: closed))
        try await accept(.post(
            anchor: anchor,
            body: "Follow up",
            handler: .batch,
            draftID: UUID().uuidString.lowercased(),
            versionID: UUID().uuidString.lowercased(),
            threadID: thread,
            openingID: reopened,
        ), viewed: view)

        let note = try await accept(.guide(
            anchor: nil,
            body: "Keep the link",
            kind: .hint,
            scope: .series,
        ))
        let editNote = try await accept(.queueEdit(noteID: note, expected: note))
        try await forbidden(.evidence(
            noteID: note,
            expected: editNote,
            body: "Pretend done",
            requestID: editNote,
        ))
        try await accept(.withdraw(noteID: note, expected: editNote, reason: "Obsolete"))
        let proposal = DiscussionAction.guide(
            anchor: nil,
            body: "Document it",
            kind: .requirement,
            scope: .series,
        )
        let first = try agent(proposal)
        let second = try agent(proposal)
        try await accept(.adopt(noteID: first, expected: first, reason: "Accepted"))
        try await accept(.decline(noteID: second, expected: second, reason: "Duplicate"))
        try await world.settle()
        let latest = try #require(world.mac.discussion)
        #expect(latest.threads.first { $0.id == thread }?.openingID == reopened)
        #expect(latest.guidance.first { $0.id == first }?.effective?.id == first)
        #expect(latest.guidance.first { $0.id == second }?.effective == nil)
    }

    private func home(_ batch: ReviewBatch) async throws {
        let initial = try await pull(.inbox(.read(after: nil)), as: InboxPage.self)
        let row = try #require(initial.rows.first { $0.section == .owner })
        try await reject(.inbox(.read(after: String(repeating: "x", count: 4097))), 409)
        let snooze = InboxChange(
            rowID: row.id,
            version: row.version,
            expected: row.choice,
            due: .distantFuture,
        )
        let held = try await pull(.inbox(.save(snooze)), as: InboxPage.self)
        #expect(held.rows.first { $0.id == row.id }?.section == .snoozed)
        let expire = InboxChange(
            rowID: row.id,
            version: row.version,
            expected: snooze.id,
            due: .distantPast,
        )
        let expired = try await pull(.inbox(.save(expire)), as: InboxPage.self)
        let alert = try #require(expired.rows.first { $0.id == row.id }?.alert)
        let verified = try await pull(.verifyAlert(alert.id), as: InboxRow.self)
        #expect(verified.id == row.id && verified.version == row.version)
        let cancel = InboxChange(rowID: row.id, version: row.version, expected: expire.id, due: nil)
        let shown = try await pull(.inbox(.save(cancel)), as: InboxPage.self)
        #expect(shown.rows.first { $0.id == row.id }?.section == .owner)
        let copied = InboxCopy(
            reviewID: world.planID,
            batchID: batch.id,
            requests: batch.requestIDs,
        )
        let updated = try await pull(.inbox(.copied(copied)), as: InboxPage.self)
        let current = try #require(updated.rows.first { $0.id == row.id })
        #expect(current.version != row.version && current.target != row.target)
        #expect(current.section == .owner)
    }
}

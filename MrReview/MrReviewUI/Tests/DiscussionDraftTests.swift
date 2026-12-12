import Foundation
import MrReviewAPI
@testable import MrReviewUI
import TestHostSupport
import Testing

@MainActor
struct DiscussionDraftTests {
    @Test func editingDuringSavePreservesTheParentAndSendsOnlyTheVisibleVersion() async throws {
        var saved: [ReviewDraft] = []
        var release: CheckedContinuation<Void, Never>?
        let anchor = DiscussionAnchor(page: "a.md", blockID: "a", digest: "old")
        let editor = DiscussionComposer(form: .init(
            purpose: .comment(nil),
            anchor: anchor,
            body: "First",
        )) { draft in
            saved.append(draft)
            if saved.count == 1 {
                await withCheckedContinuation { release = $0 }
            }
        }
        editor.save()
        try await waitForAsync { release != nil }
        let first = editor.versionID
        editor.form.body = "Second"
        editor.form.body = "Third"
        #expect(editor.current == nil)
        release?.resume()
        try await waitForAsync { editor.current != nil }
        #expect(saved.count == 2)
        #expect(saved.last?.parentVersionID == first)
        #expect(saved.last?.versionID != first)
        let restored = try JSONDecoder().decode(
            DiscussionDraft.self,
            from: #require(editor.current).payload,
        )
        #expect(restored.body == "Third")
        #expect(editor.action(.batch) == .post(
            anchor: anchor,
            body: "Third",
            handler: .batch,
            draftID: editor.draftID,
            versionID: editor.versionID,
        ))
    }

    @Test func failedSaveRetriesTheSameVersionAndASeparateDraftHasFreshIdentity() async throws {
        var attempts: [ReviewDraft] = []
        let form = DiscussionDraft(
            purpose: .guidance(editing: nil, promotedFrom: nil),
            body: "Reuse the cache",
        )
        let editor = DiscussionComposer(form: form) { draft in
            attempts.append(draft)
            if attempts.count == 1 {
                throw DiscussionError.conflict("offline")
            }
        }
        editor.save()
        try await waitForAsync { editor.failure != nil }
        #expect(editor.current == nil)
        editor.save()
        try await waitForAsync { editor.current != nil }
        #expect(attempts.first == attempts.last)
        let independent = DiscussionComposer(form: form) { _ in }
        #expect(independent.draftID != editor.draftID && independent.versionID != editor.versionID)
    }

    @Test func canonicallyEquivalentEditsStillGetDifferentWireVersions() async throws {
        let editor = DiscussionComposer(form: .init(purpose: .comment(nil), body: "é")) { _ in }
        let first = editor.versionID
        editor.form.body = "e\u{301}"
        try await waitForAsync { editor.current != nil || editor.versionID == first }
        #expect(editor.versionID != first)
    }

    @Test func adoptionAndReplyRetainTheVersionTheOwnerActuallySaw() throws {
        let decision = DiscussionDraft(
            purpose: .decide(.adopt, .init(id: "note", expected: "proposal")),
            body: "Use this service",
            reason: "Matches scope",
        )
        let restored = try JSONDecoder().decode(
            DiscussionDraft.self,
            from: JSONEncoder().encode(decision),
        )
        #expect(restored.action(draftID: "d", versionID: "v", handler: .batch)
            == .adopt(noteID: "note", expected: "proposal", reason: "Matches scope"))
        let anchor = DiscussionAnchor(page: "page", blockID: "block", digest: "d")
        let reply = DiscussionDraft(
            purpose: .comment(.init(threadID: "t", openingID: "reopening")),
            anchor: anchor,
            viewed: anchor.version,
            body: "Check this again",
        )
        #expect(reply.action(draftID: "d", versionID: "v", handler: .batch)
            == .post(
                anchor: anchor,
                body: reply.body,
                handler: .batch,
                draftID: "d",
                versionID: "v",
                threadID: "t",
                openingID: "reopening",
            ))
    }
}

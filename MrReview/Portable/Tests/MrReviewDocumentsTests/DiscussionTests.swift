import Foundation
import MrReviewAPI
@testable import MrReviewDocuments
import Testing

func reviewID() -> String {
    UUID().uuidString.lowercased()
}

extension Fixture {
    func target(
        _ kind: BlockKind = .heading,
        revision: String? = nil,
        quote: String? = nil,
        spans: [SourceSpan] = [],
    ) throws -> DiscussionAnchor {
        let library = try PlanLibrary(root: root)
        let content = try revision.map { try library.read(series: name, revision: $0) }?
            .content ?? read().content
        let page = try #require(content.pages.first)
        let block = try #require(page.blocks.first { $0.kind == kind })
        return DiscussionAnchor(
            page: page.path,
            blockID: block.id,
            digest: content.digest,
            revision: revision,
            quote: quote,
            spans: spans,
            assetDigest: content.assets.first { $0.id == block.assetID }?.digest,
        )
    }

    func discussion(_ revision: String? = nil) throws -> ReviewDiscussion {
        try PlanLibrary(root: root).discussion(series: name, revision: revision)
    }

    @discardableResult
    func apply(
        _ action: DiscussionAction,
        id: String = reviewID(),
        actor: DiscussionActor = .owner("Owner"),
        handler: DiscussionHandler = .batch,
    ) throws -> DiscussionReceipt {
        let viewed: DiscussionVersion? = switch action {
            case .post(_, _, _, _, _, .some, _), .reply:
                try .init(digest: read().content.digest)
            default: nil
        }
        return try PlanLibrary(root: root).apply(
            series: name,
            mutation: .init(id: id, action: action, viewed: viewed),
            actor: actor,
            handler: handler,
        )
    }

    func post(
        _ anchor: DiscussionAnchor,
        body: String = "Why?",
        draft: String = reviewID(),
        version: String = reviewID(),
        handler: DiscussionHandler = .batch,
    ) -> DiscussionAction {
        .post(anchor: anchor, body: body, handler: handler, draftID: draft, versionID: version)
    }
}

@Test func recordsAnExactSendOnceAndDifferentVersionsAsIndependentRequests() throws {
    try withCheckout { fixture in
        let anchor = try fixture.target()
        let draft = reviewID(), version = reviewID(), alias = reviewID()
        let text = "Café\r\n## Resolved\n```json\n{\"format\":1}\n```\n"
        let post = fixture.post(anchor, body: text, draft: draft, version: version)
        let first = try fixture.apply(post)
        let second = try fixture.apply(fixture.post(anchor, body: "Follow-up", draft: draft))
        #expect(second.recordID == first.recordID)
        let other = try fixture.apply(fixture.post(anchor, body: text))
        #expect(other.recordID != first.recordID)
        let discussion = try fixture.discussion()
        let thread = try #require(discussion.threads.first { $0.id == first.recordID })
        #expect(thread.pending.map(\.id) == [first.eventID, second.eventID])
        #expect(thread.events.last?.follows == first.eventID)
        #expect(thread.events.first?.action.text?.utf8.elementsEqual(text.utf8) == true)
        let path = fixture.series.appendingPathComponent("review/threads/\(first.recordID).md")
        let markdown = try String(contentsOf: path, encoding: .utf8)
        #expect(markdown.contains("> ## Resolved\n> ```json\n> {"))
        #expect(throws: DiscussionError.self) { try fixture.apply(.resolve(
            threadID: thread.id,
            expected: first.eventID,
        )) }
        try fixture.apply(.resolve(threadID: thread.id, expected: second.eventID))
        try fixture.write("README.md", "# The draft moved")
        #expect(try fixture.apply(post, id: first.eventID).replayed)
        #expect(try fixture.apply(post, id: alias).eventID == first.eventID)
        #expect(throws: DiscussionError.self) { try fixture.apply(fixture.post(anchor), id: alias) }
        #expect(throws: DiscussionError.self) { try fixture.apply(
            post,
            actor: .owner("Someone else"),
        ) }
        #expect(throws: DiscussionError.self) { try fixture.apply(fixture.post(
            anchor,
            body: text.decomposedStringWithCanonicalMapping,
            draft: draft,
            version: version,
        )) }
        #expect(throws: DiscussionError.self) { try fixture.apply(fixture.post(
            anchor,
            body: text,
            draft: draft,
            version: version,
            handler: .immediate,
        )) }
        #expect(throws: DiscussionError.self) { try fixture.apply(fixture.post(
            anchor,
            body: text,
            version: version,
        )) }
        #expect(throws: DiscussionError.self) {
            try fixture.apply(fixture.post(anchor, draft: draft))
        }
        #expect(try PlanLibrary.checkAll(root: fixture.root) == 0)
    }
}

@Test func transferredAndReopenedAssignmentsCannotReviveOldReplies() throws {
    try withCheckout { fixture in
        let anchor = try fixture.target()
        let first = try fixture.apply(fixture.post(anchor))
        let id = first.recordID
        let other = try fixture.apply(.post(
            anchor: anchor,
            body: "Separate edit",
            handler: .batch,
            draftID: reviewID(),
            versionID: reviewID(),
            threadID: id,
            openingID: id,
        ))
        let agent = DiscussionActor.agent("A")
        func reply(_ assignment: String) -> DiscussionAction {
            .reply(
                threadID: id,
                requestID: id,
                assignmentID: assignment,
                openingID: id,
                body: "Answer",
            )
        }
        #expect(throws: DiscussionError.self) { try fixture.apply(reply(id)) }
        #expect(throws: DiscussionError.self) { try fixture.apply(
            reply(id),
            actor: agent,
            handler: .immediate,
        ) }
        try fixture.apply(.startEdit(recordID: id, requestID: id, assignmentID: id), actor: agent)
        let immediate = try fixture.apply(.transfer(
            threadID: id,
            requestID: id,
            assignmentID: id,
            openingID: id,
            handler: .immediate,
        ))
        #expect(try fixture.discussion().threads.first?.editsNeedReview == true)
        let batch = try fixture.apply(.transfer(
            threadID: id,
            requestID: id,
            assignmentID: immediate.eventID,
            openingID: id,
            handler: .batch,
        ))
        #expect(throws: DiscussionError.self) { try fixture.apply(reply(id), actor: agent) }
        #expect(throws: DiscussionError.self) { try fixture.apply(
            reply(immediate.eventID),
            actor: agent,
            handler: .immediate,
        ) }
        try fixture.apply(.reconcile(
            recordID: id,
            expected: batch.eventID,
            reason: "Discarded the interrupted edit.",
        ))
        let answer = try fixture.apply(reply(batch.eventID), actor: agent)
        #expect(try fixture.apply(reply(batch.eventID), id: answer.eventID, actor: agent).replayed)
        #expect(throws: DiscussionError.self) {
            try fixture.apply(reply(batch.eventID), actor: agent)
        }
        let thread = try #require(try fixture.discussion().threads.first)
        #expect(!thread.resolved && !thread.editsNeedReview)
        #expect(thread.pending.map(\.id) == [other.eventID])
        let resolve = DiscussionAction.resolve(threadID: id, expected: answer.eventID)
        #expect(throws: DiscussionError.self) { try fixture.apply(resolve, actor: agent) }
        let closed = try fixture.apply(resolve)
        let reopened = try fixture.apply(.reopen(threadID: id, expected: closed.eventID))
        #expect(try fixture.discussion().threads.first?.openingID == reopened.eventID)
        #expect(throws: DiscussionError.self) {
            try fixture.apply(
                .reply(
                    threadID: id,
                    requestID: other.eventID,
                    assignmentID: other.eventID,
                    openingID: id,
                    body: "Late",
                ),
                actor: agent,
            )
        }
        #expect(try fixture.discussion().threads.first?.pending.isEmpty == true)
    }
}

@Test func verifiesOrderedByteSpansAndKeepsApproximateQuotesAcrossReattachment() throws {
    try withCheckout { fixture in
        let paragraph = "é **retry** now"
        try fixture.write("README.md", "# Sample\n\n\(paragraph)\n")
        let spans = [SourceSpan(start: 0, end: 3), SourceSpan(start: 5, end: 10)]
        let target = try fixture.target(.paragraph, quote: "é retry", spans: spans)
        let first = try fixture.apply(fixture.post(target))
        for invalid in [
            spans.reversed().map(\.self),
            [.init(start: 1, end: 10)],
            [.init(start: -1, end: Int.max)],
        ] {
            let bad = try fixture.target(.paragraph, quote: "é retry", spans: invalid)
            #expect(throws: DiscussionError.self) { try fixture.apply(fixture.post(bad)) }
        }
        let wrong = try fixture.target(.paragraph, quote: "other", spans: spans)
        #expect(throws: DiscussionError.self) { try fixture.apply(fixture.post(wrong)) }
        try fixture.write("README.md", "# Sample\n\nIntro\n\n\(paragraph)\n")
        let moved = try #require(try fixture.discussion().threads.first?.placement)
        #expect(moved.blockID != target.blockID && moved.spans == spans)
        try fixture.write("README.md", "# Sample\n\n\(paragraph)\n\n\(paragraph)\n")
        #expect(try fixture.discussion().threads.first?.placement == nil)
        let approximate = try fixture.target(.paragraph, quote: "retry")
        try fixture.apply(.reattach(
            recordID: first.recordID,
            expected: first.eventID,
            anchor: approximate,
        ))
        let thread = try #require(try fixture.discussion().threads.first)
        #expect(thread.id == first.recordID && !thread.resolved)
        #expect(thread.events.first?.context?.anchor == target)
        #expect(thread.placement == approximate && thread.placement?.spans.isEmpty == true)
    }
}

@Test func keepsOriginalFigureBytesEvenWhenAPathIsReused() throws {
    try withCheckout { fixture in
        try fixture.write("README.md", "# Sample\n\n![Route](route.png)\n")
        try fixture.write("route.png", "old image")
        let target = try fixture.target(.figure)
        let digest = try #require(target.assetDigest)
        try fixture.apply(fixture.post(target))
        try fixture.write("route.png", "new image")
        let library = try PlanLibrary(root: fixture.root)
        #expect(try fixture.discussion().threads.first?.placement == nil)
        #expect(try library
            .discussionEvidence(series: fixture.name, digest: digest) == Data("old image".utf8))
        #expect(throws: DiscussionError.self) { try fixture.apply(fixture.post(target)) }
        try fixture.write("review/evidence/\(digest).source", "changed")
        #expect(try !fixture.discussion().issues.isEmpty)
        #expect(throws: (any Error).self) { try PlanLibrary.checkAll(root: fixture.root) }
    }
}

@Test func isolatesDamagedFilesAndRefusesWritesUntilRepaired() throws {
    try withCheckout { fixture in
        let target = try fixture.target()
        let first = try fixture.apply(fixture.post(target))
        let second = try fixture.apply(fixture.post(target))
        let path = fixture.series.appendingPathComponent("review/threads/\(first.recordID).md")
        let original = try Data(contentsOf: path)
        let corrupted = original + Data("\n## Resolved\n".utf8)
        try corrupted.write(to: path)
        let partial = try fixture.discussion()
        #expect(partial.threads.map(\.id) == [second.recordID])
        #expect(partial.issues.contains { $0.contains(first.recordID) })
        #expect(throws: DiscussionError.self) { try fixture.apply(fixture.post(target)) }
        #expect(throws: (any Error).self) { try PlanLibrary.checkAll(root: fixture.root) }
        #expect(try Data(contentsOf: path) == corrupted)
        try original.write(to: path)
        #expect(try fixture.discussion().issues.isEmpty)
        #expect(try PlanLibrary.checkAll(root: fixture.root) == 0)
    }
}

@Test func aFollowUpAndAnswerCanReadDifferentVersionsWithoutMovingTheThread() throws {
    try withCheckout { fixture in
        let library = try PlanLibrary(root: fixture.root)
        let anchor = try fixture.target()
        let first = try fixture.apply(fixture.post(anchor))
        let revision = try fixture.publish("First")
        let named = DiscussionVersion(revision: revision.id, digest: anchor.digest)
        try fixture.write("README.md", "# Updated")
        let current = try DiscussionVersion(digest: fixture.read().content.digest)
        let action = DiscussionAction.post(
            anchor: anchor,
            body: "Is this still current?",
            handler: .batch,
            draftID: reviewID(),
            versionID: reviewID(),
            threadID: first.recordID,
            openingID: first.eventID,
        )
        let post = DiscussionMutation(action: action, viewed: named)
        let saved = try library.apply(series: fixture.name, mutation: post, actor: .owner("Owner"))
        let answer = DiscussionAction.reply(
            threadID: first.recordID,
            requestID: saved.eventID,
            assignmentID: saved.eventID,
            openingID: first.eventID,
            body: "The draft now explains it.",
        )
        #expect(throws: DiscussionError.self) {
            try library.apply(
                series: fixture.name,
                mutation: .init(action: answer),
                actor: .agent("Planner"),
            )
        }
        #expect(throws: DiscussionError.self) {
            try library.apply(
                series: fixture.name,
                mutation: .init(action: answer, viewed: .init(digest: anchor.digest)),
                actor: .agent("Planner"),
            )
        }
        let reply = DiscussionMutation(action: answer, viewed: current)
        _ = try library.apply(series: fixture.name, mutation: reply, actor: .agent("Planner"))
        try fixture.write("README.md", "# Updated again")
        #expect(try library.apply(series: fixture.name, mutation: reply, actor: .agent("Planner"))
            .replayed)
        #expect(throws: DiscussionError.self) {
            try library.apply(
                series: fixture.name,
                mutation: .init(id: reply.id, action: answer, viewed: named),
                actor: .agent("Planner"),
            )
        }
        let thread = try #require(try fixture.discussion().threads.first)
        #expect(thread.anchor == anchor && thread.placement == nil)
        #expect(thread.events.map(\.viewed) == [.init(digest: anchor.digest), named, current])
    }
}

@Test func hiddenLinkDestinationsCannotBecomeExactHighlights() throws {
    try withCheckout { fixture in
        try fixture.write("README.md", "# Sample\n\nretry this")
        let anchor = try fixture.target(
            .paragraph,
            quote: "retry",
            spans: [.init(start: 0, end: 5)],
        )
        try fixture.apply(fixture.post(anchor))
        try fixture.write("README.md", "# Sample\n\n[details](retry)")
        #expect(try fixture.discussion().threads.first?.placement == nil)
        let hidden = try fixture.target(
            .paragraph,
            quote: "retry",
            spans: [.init(start: 10, end: 15)],
        )
        #expect(throws: DiscussionError.self) { try fixture.apply(fixture.post(hidden)) }
        try fixture.write("README.md", "# Sample\n\n[retry](details)")
        #expect(try fixture.discussion().threads.first?.placement?.spans == [.init(
            start: 1,
            end: 6,
        )])
    }
}

import Foundation
import MrReviewAPI
@testable import MrReviewDocuments
import Testing

@Test func promotionPreservesTheSpeakerAndRequiresAnOwnerDecisionForNewObligations() throws {
    try withCheckout { fixture in
        let anchor = try fixture.target()
        let agent = DiscussionActor.agent("Planner")
        let id = try fixture.apply(fixture.post(anchor)).recordID
        let reply = try fixture.apply(
            .reply(
                threadID: id,
                requestID: id,
                assignmentID: id,
                openingID: id,
                body: "Use the local package.",
            ),
            actor: agent,
        )
        try fixture.apply(.resolve(threadID: id, expected: reply.eventID))
        try fixture.write("README.md", "# A new draft")
        let before = try fixture.discussion()
        let promote = DiscussionAction.guide(
            anchor: anchor,
            body: "Reuse this package",
            kind: .requirement,
            scope: .page("README.md"),
            source: "Proposal",
            promotedFrom: reply.eventID,
        )
        let first = try fixture.apply(promote, actor: agent)
        #expect(try fixture.apply(promote, id: first.eventID, actor: agent).replayed)
        let snapshot = try fixture.discussion()
        #expect(snapshot.threads == before.threads && snapshot.digest == before.digest)
        #expect(snapshot.guidanceDigest != before.guidanceDigest)
        let note = try #require(snapshot.guidance.first)
        #expect(note.effective == nil && note.proposal?.action == promote && note.pending.isEmpty)
        let adopt = DiscussionAction.adopt(
            noteID: note.id,
            expected: note.latest,
            reason: "Required for offline use.",
        )
        #expect(throws: DiscussionError.self) { try fixture.apply(adopt, actor: agent) }
        let decision = try fixture.apply(adopt)
        let change = DiscussionAction.guide(
            anchor: nil,
            body: "Try another package",
            kind: .hint,
            scope: .series,
            noteID: note.id,
            expected: decision.eventID,
            reason: "Different tradeoff.",
        )
        let proposal = try fixture.apply(change, actor: agent)
        #expect(throws: DiscussionError.self) { try fixture.apply(adopt) }
        let both = try #require(try fixture.discussion().guidance.first)
        #expect(both.effective?.id == first.eventID && both.proposal?.id == proposal.eventID && both
            .anchor == anchor)
        let decline = try fixture.apply(.decline(
            noteID: note.id,
            expected: both.latest,
            reason: "Keep offline support.",
        ))
        let queued = try fixture.apply(.queueEdit(noteID: note.id, expected: decline.eventID))
        let pending = try #require(try fixture.discussion().guidance.first?.pending.first)
        #expect(pending.id == queued.eventID && pending.openingID == first.eventID)
        let evidence = try fixture.apply(.evidence(
            noteID: note.id,
            expected: queued.eventID,
            body: "Verified offline in revision one.",
            requestID: queued.eventID,
        ), actor: agent)
        let replacement = try fixture.apply(.guide(
            anchor: nil,
            body: "New criterion",
            kind: .preference,
            scope: .series,
        ))
        try fixture.apply(.withdraw(
            noteID: note.id,
            expected: evidence.eventID,
            reason: "Replaced",
            replacementID: replacement.recordID,
        ))
        let inactive = try #require(try fixture.discussion().guidance.first { $0.id == note.id })
        #expect(inactive.effective == nil && inactive.proposal == nil && inactive.pending.isEmpty)
        #expect(try PlanLibrary.checkAll(root: fixture.root) == 0)
    }
}

@Test func capturesGuidanceSeparatelyAndReplaysAfterLaterAppends() throws {
    try withCheckout { fixture in
        let library = try PlanLibrary(root: fixture.root)
        let first = try fixture.publish("Before guidance")
        #expect(try fixture.discussion(first.id).earlierGuidance == [])
        let stale = try library.prepare(series: fixture.name)
        let anchor = try fixture.target(revision: first.id)
        let note = try fixture.apply(
            .guide(anchor: anchor, body: "Consider a local store", kind: .hint, scope: .target),
            actor: .agent("Planner"),
        )
        #expect(throws: DocumentError.self) { try fixture.publish("Stale", request: stale) }
        let request = try library.prepare(series: fixture.name)
        let captured = try fixture.publish("With guidance", request: request)
        let digest = try library.historyDigest(series: fixture.name)
        try fixture.apply(.withdraw(
            noteID: note.recordID,
            expected: note.eventID,
            reason: "No longer useful.",
        ))
        let snapshot = try fixture.discussion(captured.id)
        #expect(snapshot.earlierGuidance?.first?.effective?.id == note.eventID)
        #expect(snapshot.guidance.first?.effective == nil)
        #expect(try fixture.publish("With guidance", request: request) == captured)
        let changed = PreparedRevision(
            id: request.id,
            parents: request.parents,
            digest: request.digest,
            changes: request.changes,
            registration: request.registration,
            guidance: [],
        )
        #expect(throws: DocumentError.self) {
            try fixture.publish("With guidance", request: changed)
        }
        #expect(try library.historyDigest(series: fixture.name) == digest)
        let file = fixture.series.appendingPathComponent("review/guidance/\(note.recordID).md")
        let bytes = try Data(contentsOf: file)
        try (bytes + Data("\ncorrupt later tail".utf8)).write(to: file)
        #expect(try library.historyDigest(series: fixture.name) == digest)
        #expect(try fixture.publish("With guidance", request: request) == captured)
        #expect(throws: (any Error).self) { try library.check(series: fixture.name) }
        try Data(bytes.dropFirst()).write(to: file)
        let damaged = try library.reviewHistory(series: fixture.name)
        #expect(damaged.issue != nil && damaged.revisions == [first])
        #expect(throws: (any Error).self) { try fixture.publish("With guidance", request: request) }
        try bytes.write(to: file)
        #expect(try library.historyDigest(series: fixture.name) == digest)
    }
}

@Test func archivedFigureGuidanceRechecksOriginalBytesEvenAfterWarmReads() throws {
    try withCheckout { fixture in
        try fixture.write("README.md", "# Sample\n\n![Route](route.png)\n")
        try fixture.write("route.png", "old image")
        let anchor = try fixture.target(.figure)
        let digest = try #require(anchor.assetDigest)
        try fixture.apply(.guide(
            anchor: anchor,
            body: "Preserve the route",
            kind: .requirement,
            scope: .series,
        ))
        let revision = try fixture.publish("Capture the route")
        let library = try PlanLibrary(root: fixture.root)
        #expect(try library.check(series: fixture.name) == [revision])
        #expect(try library.historyDigest(series: fixture.name) != nil)
        try fixture.write("review/evidence/\(digest).source", "new image")
        #expect(throws: DocumentError.self) { try library.historyDigest(series: fixture.name) }
        #expect(throws: (any Error).self) { try PlanLibrary.checkAll(root: fixture.root) }
    }
}

@Test func legacyInventoriesReportAnUnknownGuidanceHistory() throws {
    try withCheckout { fixture in
        let first = try fixture.publish("Pre-guidance")
        let inventory = fixture.folder(first).appendingPathComponent(RevisionEntry.inventory)
        let current = try RevisionEntry.decode(Data(contentsOf: inventory))
        let legacy = RevisionEntry(
            format: 1,
            series: current.series,
            id: current.id,
            title: current.title,
            author: current.author,
            created: current.created,
            digest: current.digest,
            parents: current.parents,
            base: current.base,
            order: current.order,
            inputs: current.inputs,
            logDigest: current.logDigest,
            guidance: nil,
        )
        try legacy.encoded().write(to: inventory)
        #expect(try fixture.discussion(first.id).earlierGuidance == nil)
        #expect(try PlanLibrary.checkAll(root: fixture.root) == 1)
    }
}

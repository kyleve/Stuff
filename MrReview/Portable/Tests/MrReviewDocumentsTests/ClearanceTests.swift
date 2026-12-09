import Foundation
import MrReviewAPI
@testable import MrReviewDocuments
import Testing

private let clearRemote = RemoteReviewCheck(
    checkedAt: "2026-12-06T09:30:00Z",
    status: "clear",
    evidence: ["Explicitly unlinked fixture"],
    blockers: [],
    unknowns: [],
    fingerprint: "checked",
)
private let delivered = ReviewCriterion(
    criterion: "Offline",
    guidanceIDs: [],
    source: "README.md",
    evidence: ["Tested in airplane mode"],
)

extension Fixture {
    fileprivate func scope() throws -> ReviewScope {
        try PlanLibrary(root: root).withReviewScope(series: name) { $0 }
    }
}

extension ReviewScope {
    fileprivate func claim(
        _ decision: String = "completion",
        criteria: [ReviewCriterion] = [delivered],
    ) -> ClearanceClaim {
        .init(
            id: reviewID(),
            series: series,
            decision: decision,
            scope: "series",
            fingerprint: fingerprint,
            latestEvents: latestEvents,
            criteria: criteria,
            checkedAt: clearRemote.checkedAt,
            github: clearRemote,
        )
    }
}

@Test func decisionsDistinguishOpenThreadsUnknownEvidenceAndFutureDelivery() throws {
    try withCheckout { fixture in
        try fixture.write("01-first.md", "# First")
        try fixture.write("02-next.md", "# Next")
        let target = try fixture.target()
        let thread = try fixture.apply(fixture.post(target)).recordID
        try fixture.write("README.md", "# Moved")
        let detached = try fixture.scope()
        #expect(detached.discussion.threads.first?.placement == nil)
        #expect(!detached.clearance(scope: "series", criteria: [delivered], github: clearRemote)
            .signOff.clear)
        try fixture.apply(.resolve(threadID: thread, expected: thread))
        let note = try fixture.apply(.guide(
            anchor: nil,
            body: "Cache",
            kind: .requirement,
            scope: .page("02-next.md"),
        ))
        let current = try fixture.scope()
        #expect(!current.clearance(scope: "series", criteria: [delivered], github: clearRemote)
            .signOff.clear)
        let future = ReviewCriterion(
            criterion: "Cache",
            guidanceIDs: [note.recordID],
            source: "02-next.md",
            evidence: [],
            scope: "02-next.md",
        )
        let series = current.clearance(
            scope: "series",
            criteria: [delivered, future],
            github: clearRemote,
        )
        #expect(series.signOff.clear && !series.completion.clear)
        #expect(current.clearance(
            scope: "01-first.md",
            criteria: [delivered, future],
            github: clearRemote,
        ).completion.clear)
        let unknown = RemoteReviewCheck(
            checkedAt: clearRemote.checkedAt,
            status: "unknown",
            evidence: [],
            blockers: [],
            unknowns: ["Missing page"],
            fingerprint: "",
        )
        #expect(!current.clearance(scope: "series", criteria: [delivered, future], github: unknown)
            .signOff.unknowns.isEmpty)
    }
}

@Test func aClaimIsReproducibleFromAnExportAndHistoricalAfterReopening() throws {
    try withCheckout { fixture in
        let library = try PlanLibrary(root: fixture.root)
        let post = try fixture.apply(fixture.post(fixture.target()))
        let blocked = try fixture.scope().claim()
        #expect(throws: DiscussionError.self) { try library.installClaim(blocked) { _ in } }
        let closed = try fixture.apply(.resolve(threadID: post.recordID, expected: post.eventID))
        let current = try fixture.scope()
        let claim = current.claim()
        let path = try library.installClaim(claim) { _ in }
        #expect(try library.installClaim(claim) { _ in } == path)
        #expect(try fixture.scope().fingerprint == current.fingerprint)
        try PlanLibrary.checkClaim(root: fixture.root, series: fixture.name, id: claim.id)
        try fixture.apply(.reopen(threadID: post.recordID, expected: closed.eventID))
        #expect(throws: DiscussionError.self) { try PlanLibrary.checkClaim(
            root: fixture.root,
            series: fixture.name,
            id: claim.id,
        ) }
        #expect(throws: DiscussionError.self) { try library.installClaim(claim) { _ in } }
        #expect(try PlanLibrary.checkAll(root: fixture.root) == 0)
    }
}

@Test func directEditsDuringTheFinalCheckWithholdInstallation() throws {
    try withCheckout { fixture in
        let library = try PlanLibrary(root: fixture.root)
        let claim = try fixture.scope().claim("signOff")
        #expect(throws: DiscussionError.self) {
            try library.installClaim(claim) { _ in try fixture.write(
                "README.md",
                "# Changed after check",
            ) }
        }
        #expect(!FileManager.default
            .fileExists(atPath: fixture.series
                .appendingPathComponent("review/checks/\(claim.id).json").path))
        let hint = try fixture.apply(.guide(
            anchor: nil,
            body: "Look at existing tools",
            kind: .hint,
            scope: .series,
        ))
        let proposal = try fixture.apply(
            .guide(anchor: nil, body: "Proposed change", kind: .requirement, scope: .series),
            actor: .agent("Planner"),
        )
        let snapshot = try fixture.scope()
        #expect(snapshot.latestEvents[hint.recordID] == hint.eventID)
        #expect(snapshot.latestEvents[proposal.recordID] == proposal.eventID)
        #expect(snapshot.clearance(scope: "series", criteria: [delivered], github: clearRemote)
            .completion.clear)
    }
}

@Test func aCriterionOutsideThePlanNeedsACheckedSourceVersion() throws {
    try withCheckout { fixture in
        let current = try fixture.scope()
        let criterion = ReviewCriterion(
            criterion: "Follow the repository rule",
            guidanceIDs: [],
            source: "AGENTS.md#review",
            evidence: ["Verified"],
        )
        #expect(!current.clearance(scope: "series", criteria: [criterion], github: clearRemote)
            .signOff.clear)
        let pinned = RemoteReviewCheck(
            checkedAt: clearRemote.checkedAt,
            status: "clear",
            evidence: clearRemote
                .evidence +
                ["Source AGENTS.md " + Identity.digest(Data("Rule".utf8))],
            blockers: [],
            unknowns: [],
            fingerprint: clearRemote.fingerprint,
        )
        #expect(current.clearance(scope: "series", criteria: [criterion], github: pinned).completion
            .clear)
    }
}

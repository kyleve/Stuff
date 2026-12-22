import Foundation
import MrReviewAPI
@testable import MrReviewDocuments
import Testing

private func answer(_ id: String, viewed: DiscussionVersion) -> DiscussionMutation {
    .init(
        action: .reply(
            threadID: id,
            requestID: id,
            assignmentID: id,
            openingID: id,
            body: "Clarified.",
        ),
        viewed: viewed,
    )
}

@Test func privateBatchAllowsOnlySelectedWorkAndItsOwnAppends() throws {
    try withCheckout { fixture in
        let target = try fixture.target()
        let viewed = DiscussionVersion(digest: target.digest)
        let selected = try fixture.apply(fixture.post(target)).recordID
        let other = try fixture.apply(fixture.post(target)).recordID
        let immediate = try fixture.apply(fixture.post(target, handler: .immediate)).recordID
        let library = try PlanLibrary(root: fixture.root)
        let batch = try library.previewBatch(series: fixture.name, requestIDs: [selected])
        let all = try library.previewBatch(series: fixture.name)
        #expect(Set(all.requestIDs) == [selected, other])
        #expect(!all.requestIDs.contains(immediate))
        func send(_ operation: DiscussionMutation, in request: String) throws -> DiscussionReceipt {
            try library.applyBatch(
                series: fixture.name,
                requestID: request,
                mutation: operation,
                agent: "Planner",
            )
        }
        #expect(throws: DiscussionError.self) {
            try send(answer(other, viewed: viewed), in: batch.id)
        }
        #expect(throws: DiscussionError.self) { try send(
            answer(immediate, viewed: viewed),
            in: batch.id,
        ) }
        #expect(throws: DiscussionError.self) { try library.withBatchForPublication(
            series: fixture.name,
            requestID: batch.id,
        ) { scope, _ in scope.fingerprint } }
        let start = DiscussionMutation(action: .startEdit(
            recordID: selected,
            requestID: selected,
            assignmentID: selected,
        ))
        _ = try send(start, in: batch.id)
        let reply = answer(selected, viewed: viewed)
        _ = try send(reply, in: batch.id)
        #expect(try send(reply, in: batch.id).replayed)
        #expect(throws: DiscussionError.self) { try send(reply, in: all.id) }
        let reviewed = try library.withBatchForPublication(
            series: fixture.name,
            requestID: batch.id,
        ) { scope, _ in scope }
        #expect(reviewed.latestEvents[selected] == reply.id)
        let publication = try library.previewBatch(series: fixture.name, requestIDs: [])
        #expect(publication.requestIDs.isEmpty)
        try fixture.apply(.resolve(threadID: selected, expected: reply.id))
        #expect(try send(reply, in: batch.id).replayed)
        #expect(throws: DiscussionError.self) { try library.withBatchForPublication(
            series: fixture.name,
            requestID: publication.id,
        ) { scope, _ in scope.fingerprint } }
        let inspection = try library.inspectBatch(series: fixture.name, requestID: publication.id)
        #expect(inspection.batch.issues.contains { $0.contains("later arrival") })
        let renewed = try library.previewBatch(series: fixture.name, requestIDs: [])
        #expect(try library
            .withBatchForPublication(series: fixture.name, requestID: renewed.id) { scope, _ in
                scope.fingerprint
            } == renewed.fingerprint)
    }
}

@Test func changedInputsAndReusedBranchesRequireFreshReview() throws {
    try withCheckout { fixture in
        let id = try fixture.apply(fixture.post(fixture.target())).recordID
        let library = try PlanLibrary(root: fixture.root)
        let preview = try library.previewBatch(series: fixture.name)
        try fixture.write("README.md", "# Updated")
        #expect(throws: DiscussionError.self) {
            try library.applyBatch(
                series: fixture.name,
                requestID: preview.id,
                mutation: answer(id, viewed: .init(digest: fixture.read().content.digest)),
                agent: "Planner",
            )
        }
        try fixture.git("symbolic-ref", "HEAD", "refs/heads/another")
        let moved = try PlanLibrary(root: fixture.root)
        #expect(throws: DiscussionError.self) { try moved.inspectBatch(
            series: fixture.name,
            requestID: preview.id,
        ) }
        let fresh = try moved.previewBatch(series: fixture.name)
        _ = try moved.applyBatch(
            series: fixture.name,
            requestID: fresh.id,
            mutation: answer(id, viewed: .init(digest: fixture.read().content.digest)),
            agent: "Planner",
        )
        #expect(try fixture.discussion().threads.first?.events.last?.viewed?.digest == fixture
            .read().content.digest)
    }
}

@Test func approvalCallbackPinsAssignmentBeforeInstallationAndIsSkippedOnReplay() throws {
    try withCheckout { fixture in
        let library = try PlanLibrary(root: fixture.root)
        let operation = try DiscussionMutation(
            action: fixture.post(fixture.target(), handler: .immediate),
            authorizingDigest: fixture.discussion().digest,
        )
        let receipt = try library.apply(
            series: fixture.name,
            mutation: operation,
            actor: .owner("Owner"),
            beforeInstall: { scope, id, event in
                #expect(scope.discussion.threads.isEmpty)
                #expect(scope.discussion.digest == operation
                    .authorizingDigest)
                #expect(id == operation.id && event.id == operation.id)
            },
        )
        #expect(receipt.eventID == operation.id)
        let replay = try library.apply(
            series: fixture.name,
            mutation: operation,
            actor: .owner("Owner"),
            beforeInstall: { _, _, _ in
                Issue.record("A recovered receipt must not grant permission again.")
            },
        )
        #expect(replay.replayed)
        #expect(throws: DiscussionError.self) {
            try library.apply(
                series: fixture.name,
                mutation: .init(id: operation.id, action: operation.action),
                actor: .owner("Owner"),
            )
        }
        let id = receipt.recordID
        let reply = try answer(id, viewed: .init(digest: fixture.read().content.digest))
        #expect(throws: DiscussionError.self) {
            try library.apply(
                series: fixture.name,
                mutation: reply,
                actor: .agent("Immediate"),
                handler: .immediate,
                validate: { _ in throw DiscussionError.forbidden("Revoked before append.") },
            )
        }
        #expect(try fixture.discussion().threads.first?.pending.count == 1)
    }
}

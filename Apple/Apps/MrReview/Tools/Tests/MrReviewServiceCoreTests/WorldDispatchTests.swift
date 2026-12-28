import Foundation
import MrReviewAPI
@testable import MrReviewCore
@testable import MrReviewServiceCore
import Testing

@MainActor
struct ReviewTestWorldTestsDispatch {
    typealias Step = WorldGitHub.Step
    typealias Write = WorldGitHub.Write

    @MainActor
    struct Pair {
        let phone: ReviewSession
        let mac: ReviewSession
        let phoneReview: PullReview
        let macReview: PullReview
        let anchor: CodeAnchor
        let github: WorldGitHub
        let operation = UUID()

        init(_ world: ReviewTestWorld) async throws {
            phone = world.phone.session
            mac = world.mac.session
            github = world.repository.github
            phoneReview = try await phone.pullReview(Fixture.id)
            macReview = try await mac.pullReview(Fixture.id)
            let file = try #require(phoneReview.diff.files.first)
            #expect(macReview.diff.id == phoneReview.diff.id)
            #expect(file.path == "Example.md")
            anchor = CodeAnchor(
                target: PullRead(
                    id: Fixture.id,
                    registration: phoneReview.repository.registration,
                    comparison: phoneReview.diff.id,
                    fileID: file.id,
                ),
                commit: phoneReview.diff.head,
                path: file.path,
                side: .new,
                lines: 1 ... 1,
                quote: "Initial",
            )
            try await world.settle()
        }

        func draft(
            _ body: String,
            replyTo: String? = nil,
            replacing: CodeDraft? = nil,
        ) -> CodeDraft {
            CodeDraft(
                id: replacing?.id ?? UUID(),
                version: UUID(),
                parent: replacing?.version,
                anchor: anchor,
                threadID: replyTo,
                body: body,
                includesAgentText: false,
            )
        }

        /// A save returns once the text is queued. Wait for that exact version
        /// to leave the durable outbox, without causing a fresh discussion read.
        func save(_ draft: CodeDraft) async throws {
            let workspace = try await phone.changeCode(phoneReview, .save(draft))
            #expect(workspace.drafts.contains(draft))
            while try await phone.unsentCodeText().contains(draft) {
                try Task.checkCancellation()
                if let failure = phone.refusal(for: draft) {
                    throw failure
                }
                await Task.yield()
            }
        }

        func preview(_ drafts: [CodeDraft]) async throws -> CodePreview {
            try github.expect([.read, .compare, .files])
            let preview = try await phone.previewCode(phoneReview, versions: drafts.map(\.version))
            #expect(preview.drafts == drafts)
            #expect(preview.scope.head == phoneReview.diff.head)
            return preview
        }
    }

    let preflight: [Step] = [.compare, .files, .read]

    func delivery(_ writes: [Write]) -> [Step] {
        writes.flatMap { preflight + [.accept($0)] }
    }

    /// ReviewReceiptRecovery.TraceAccumulate. One known review, two acknowledged
    /// comment IDs and two complete reads. The second read no longer proves A.
    @Test(arguments: [WorldGitHub.Proof.second, .lookalike])
    func macCombinesOnlyExactReceiptsAfterPhoneLosesSubmitReply(
        second: WorldGitHub.Proof,
    ) async throws {
        try await ReviewTestWorld.run(catalog: true) { world in
            let pair = try await Pair(world)
            let github = pair.github
            let first = pair.draft("Explain the migration")
            let other = pair.draft("Use SwiftData")
            let privateDraft = pair.draft("Use SwiftData")
            for draft in [first, other, privateDraft] {
                try await pair.save(draft)
            }
            let preview = try await pair.preview([first, other])
            let id = pair.operation
            let selected: [Write] = [
                .create(id),
                .add(id, first, commentID: "41"),
                .add(id, other, commentID: "42"),
            ]
            try github.expect(delivery(selected) + preflight + [.loseReply(.submit(id))])
            await #expect(throws: ReviewClientError.server(503)) {
                try await pair.phone.changeCode(pair.phoneReview, .submit(id, preview))
            }
            let key = MrReviewServiceCore.Library.codeKey(
                pair.phoneReview.repository,
                Fixture.id.number,
            )
            let journal = await world.mini.codeJournal(key)
            let held = try #require(journal.submissions.first)
            #expect(held.id == id)
            #expect(held.stage == .uncertain)
            #expect(held.outstanding == .submit)
            #expect(held.receipts.map(\.commentID) == ["41", "42"])
            #expect(held.receipts.allSatisfy { !$0.published })
            #expect(github.accepted == selected + [.submit(id)])
            #expect(github.attempts == 4)

            // A new operation cannot bypass the hold. An edit made during
            // recovery must survive even when its parent is later confirmed.
            await #expect(throws: ReviewClientError.changed) {
                try await pair.mac.changeCode(pair.macReview, .submit(UUID(), preview))
            }
            let edit = pair.draft("Add migration notes", replacing: first)
            try await pair.save(edit)
            let mark = world.trace.mark()
            try github.expect([.partial(.first)])
            let firstCheck = try await pair.mac.changeCode(pair.macReview, .reconcile(id))
            let label = world.trace.label(id.uuidString)
            let submission = world.trace.observed(.submitReview, alias: label)
            #expect(submission.map(\.device) == [.phone, .github, .github, .github, .phone])
            #expect(world.trace.observed(.reconcileReview, alias: label).map(\.device) == [
                .mac,
                .mac,
            ])
            let partial = try #require(firstCheck.submissions.first)
            #expect(partial.stage == .submitted)
            #expect(partial.holdsDrafts)
            #expect(partial.receipts.map(\.published) == [true, false])
            #expect(partial.receipts.map(\.version) == [first.version, other.version])
            #expect(Set(firstCheck.drafts) == [other, edit, privateDraft])
            let repeated = try await pair.phone.changeCode(pair.phoneReview, .submit(id, preview))
            #expect(repeated.submissions == [partial])
            #expect(github.attempts == 4)

            try github.expect([.partial(second), .partial(second)])
            let checked = try await pair.mac.changeCode(pair.macReview, .reconcile(id))
            let result = try #require(checked.submissions.first)
            let confirmed = second == .second
            let receipt = try #require(result.receipts.last)
            #expect(result.receipts.first == partial.receipts.first)
            #expect(receipt.version == other.version)
            #expect(receipt.commentID == "42")
            #expect(receipt.published == confirmed)
            #expect((receipt.url != nil) == confirmed)
            #expect(result.holdsDrafts == !confirmed)
            #expect(result.issue != nil)
            let expected: Set<CodeDraft> = confirmed ? [edit, privateDraft] : [
                other,
                edit,
                privateDraft,
            ]
            #expect(Set(checked.drafts) == expected)
            let shown = try await pair.phone.codeWorkspace(pair.phoneReview)
            #expect(shown.submissions == [result])
            #expect(Set(shown.drafts) == expected)
            let saved = await world.mini.codeJournal(key)
            #expect(saved.submissions == [result])
            #expect(Set(saved.drafts.values) == expected)
            try await world.settle()
            #expect(github.attempts == 4)
            #expect(github.accepted == selected + [.submit(id)])
            #expect(world.trace.since(mark).githubWrites == 0)
        }
    }

    /// ReviewDispatch.LostReplyHold. The same pending review and even an
    /// identical remote comment cannot substitute for an unknown GitHub ID.
    @Test(arguments: [false, true])
    func heldWritesDoNotReplayAndOnlyVerifiedDiscardReleasesDraft(lostAdd: Bool) async throws {
        try await ReviewTestWorld.run(catalog: true) { world in
            let pair = try await Pair(world)
            let draft = pair.draft("Use SwiftData")
            try await pair.save(draft)
            let preview = try await pair.preview([draft])
            let id = pair.operation
            let completed: [Write] = lostAdd ? [.create(id)] : []
            let lost: Write = lostAdd ? .add(id, draft, commentID: "41") : .create(id)
            try pair.github.expect(delivery(completed) + preflight + [.loseReply(lost)])
            await #expect(throws: ReviewClientError.server(503)) {
                try await pair.phone.changeCode(pair.phoneReview, .submit(id, preview))
            }

            try pair.github.expect(preflight)
            let retry = try await pair.mac.changeCode(pair.macReview, .submit(id, preview))
            let held = try #require(retry.submissions.first)
            #expect(held.stage == .uncertain)
            #expect(held.outstanding == (lostAdd ? .add(version: draft.version) : .create))
            #expect(held.receipts.isEmpty)
            #expect(held.holdsDrafts)
            #expect(retry.drafts == [draft])
            await #expect(throws: ReviewClientError.changed) {
                try await pair.mac.changeCode(pair.macReview, .discard(draft.version))
            }
            try pair.github.expect(lostAdd ? [.read] : [])
            await #expect(throws: ReviewClientError.changed) {
                try await pair.mac.changeCode(pair.macReview, .confirmDiscard(id))
            }
            if lostAdd {
                // GitHub can omit a pending review from a list. Only explicit
                // confirmation followed by a missing node can release it.
                try pair.github.expect([.missingReview, .node(exists: true)])
                await #expect(throws: ReviewClientError.changed) {
                    try await pair.mac.changeCode(pair.macReview, .confirmDiscard(id))
                }
                try pair.github.expect([.missingReview, .node(exists: false), .missingReview])
                let released = try await pair.mac.changeCode(pair.macReview, .confirmDiscard(id))
                #expect(released.submissions.first?.stage == .discarded)
                #expect(released.submissions.first?.holdsDrafts == false)
                #expect(released.drafts == [draft])
                let phone = try await pair.phone.codeWorkspace(pair.phoneReview)
                #expect(phone.submissions == released.submissions)
                let cleared = try await pair.phone.changeCode(
                    pair.phoneReview,
                    .discard(draft.version),
                )
                #expect(cleared.drafts.isEmpty)
            }
            try await world.settle()
            #expect(pair.github.attempts == completed.count + 1)
            #expect(pair.github.accepted == completed + [lost])
        }
    }

    @Test func providerRejectsUnselectedTargetsAndExtraWrites() throws {
        let github = try WorldGitHub(trace: WorldRecording(.control, environment: [:]))
        let revision = WorldRepository.Revision(base: "base", head: "head")
        let client = GitHubDiscussion(
            graph: { try github.graph($0, revision: { _ in revision }) },
            rest: { try github.rest($0, revision: revision) },
            writesEnabled: true,
        )
        let id = UUID()
        let allowed = Write.thread(id, resolve: true)
        try github.expect([.accept(allowed)])
        #expect(throws: WorldGitHub.Failure.unconsumedSteps) { try github.expect([]) }
        #expect(throws: WorldGitHub.Failure.wrongTarget) {
            try client.perform(.resolve(id, "different", true))
        }
        #expect(github.attempts == 1)
        #expect(github.accepted.isEmpty)
        try github.expect([.accept(allowed)])
        _ = try client.perform(.resolve(id, "topic", true))
        #expect(throws: WorldGitHub.Failure.unexpectedWrite) {
            try client.perform(.resolve(id, "topic", true))
        }
        #expect(github.attempts == 3)
        #expect(github.accepted == [allowed])
    }

    /// ReviewDispatch.RetryAfterCancel. A single lane and operation are reused
    /// for explicit continuation. No worker may run for the cancelled step.
    @Test(arguments: [false, true])
    func cancellationDuringFeedbackKeepsThePriorStage(beforeSubmit: Bool) async throws {
        try await ReviewTestWorld.run(catalog: true) { world in
            let pair = try await Pair(world)
            let draft = pair.draft("Check migration")
            try await pair.save(draft)
            let preview = try await pair.preview([draft])
            let id = pair.operation
            let prior: [Write] = [.create(id), .add(id, draft, commentID: "41")]
            let completed = beforeSubmit ? prior : []
            let gate = WorldGitHub.Gate()
            try pair.github.expect(delivery(completed) + [.compare, .files, .pause(gate)])
            let request = Task {
                defer { gate.started.continuation.finish() }
                return try await pair.phone.changeCode(pair.phoneReview, .submit(id, preview))
            }
            var iterator = gate.started.stream.makeAsyncIterator()
            let reached = await iterator.next() != nil
            request.cancel()
            gate.release.signal()
            await #expect(throws: CancellationError.self) { try await request.value }
            try #require(reached)
            try pair.github.expect([.read])
            let workspace = try await pair.mac.codeWorkspace(pair.macReview)
            let saved = try #require(workspace.submissions.first)
            #expect(saved.id == id)
            #expect(saved.stage == (beforeSubmit ? .pending : .ready))
            #expect(saved.outstanding == nil)
            #expect(workspace.drafts == [draft])
            #expect(pair.github.accepted == completed)
            #expect(pair.github.attempts == completed.count)

            let remaining = (beforeSubmit ? [] : prior) + [.submit(id)]
            try pair.github.expect(delivery(remaining) + preflight)
            let finished = try await pair.mac.changeCode(pair.macReview, .submit(id, preview))
            #expect(finished.submissions.first?.stage == .submitted)
            #expect(finished.submissions.first?.receipts.first?.published == true)
            #expect(finished.drafts.isEmpty)
            #expect(pair.github.accepted == prior + [.submit(id)])
            #expect(pair.github.attempts == 3)
            try await world.settle()
        }
    }

    @Test func replyAndThreadActionsStayOnTheInspectedConversation() async throws {
        try await ReviewTestWorld.run(catalog: true) { world in
            let pair = try await Pair(world)
            let github = pair.github
            try github.expect([.read])
            let before = try await pair.mac.codeWorkspace(pair.macReview)
            let original = try #require(before.feedback?.threads.first)
            let reply = pair.draft("Use SwiftData", replyTo: original.id)
            try await pair.save(reply)
            let preview = try await pair.preview([reply])
            #expect(preview.replies == [original])
            let id = pair.operation
            let writes: [Write] = [.create(id), .add(id, reply, commentID: "41"), .submit(id)]
            try github.expect(delivery(writes) + preflight)
            let submitted = try await pair.phone.changeCode(pair.phoneReview, .submit(id, preview))
            #expect(submitted.drafts.isEmpty)
            #expect(submitted.submissions.first?.receipts.first?.published == true)
            let resolve = UUID()

            // The Mac still has the thread from before the reply. Reject the
            // stale selection instead of silently resolving the updated thread.
            try github.expect([.read, .read])
            await #expect(throws: ReviewClientError.changed) {
                try await pair.mac.changeCode(
                    pair.macReview,
                    .thread(resolve, original, resolve: true),
                )
            }
            #expect(github.accepted == writes)
            let updated = try await pair.mac.codeWorkspace(pair.macReview)
            let selected = try #require(updated.feedback?.threads.first)
            #expect(selected.id == original.id)
            #expect(selected.messages.map(\.id) == ["prior", "41"])
            #expect(selected.messages.last?.replyTo == original.messages.first?.id)

            let action = CodeOperation.thread(resolve, selected, resolve: true)
            let resolved = Write.thread(resolve, resolve: true)
            try github.expect([.read, .loseReply(resolved)])
            await #expect(throws: ReviewClientError.server(503)) {
                try await pair.mac.changeCode(pair.macReview, action)
            }
            let retry = try await pair.mac.changeCode(pair.macReview, action)
            #expect(retry.actions.first?.stage == .uncertain)
            try github.expect([.read])
            let recovered = try await pair.phone.changeCode(pair.phoneReview, .reconcile(resolve))
            let closed = try #require(recovered.actions.first?.observed)
            #expect(closed.resolved)
            #expect(recovered.actions.first?.stage == .observed)
            #expect(github.accepted == writes + [resolved])

            let reopen = UUID()
            let reopened = Write.thread(reopen, resolve: false)
            try github.expect([.read, .accept(reopened), .read, .read])
            let result = try await pair.phone.changeCode(
                pair.phoneReview,
                .thread(reopen, closed, resolve: false),
            )
            #expect(result.actions.last?.stage == .observed)
            #expect(result.actions.last?.observed == selected)
            let seen = try await pair.mac.codeWorkspace(pair.macReview)
            #expect(seen.actions == result.actions)
            #expect(seen.feedback?.threads == [selected])
            #expect(github.accepted == writes + [resolved, reopened])
            #expect(github.attempts == 5)
            try await world.settle()
        }
    }

    /// DiscussionAccess. The mini observes a denial during an access lease.
    /// The phone has a previously authorized response waiting in its connection.
    @Test(arguments: WorldGitHub.AccessResult.allCases)
    func discussionAccessChangesWhileAPrivateReplyIsInFlight(
        access: WorldGitHub.AccessResult,
    ) async throws {
        try await ReviewTestWorld.run(catalog: true) { world in
            let peer = try await world.repository.enablePeer(on: world.mini)
            try await world.settle()
            let pair = try await Pair(world)
            let source = pair.phoneReview.repository
            let draft = pair.draft("Private migration notes")
            try await pair.save(draft)
            try await world.settle()
            for session in [pair.phone, pair.mac] {
                #expect(session.pullRegistrations == [peer.registration, source.registration])
            }

            try pair.github.expect([.read, .access(access)])
            world.phone.holdNextCodeRead()
            async let waiting = pair.phone.codeWorkspace(pair.phoneReview)
            try await world.phone.waitForHeldRead()
            switch access {
                case .outage:
                    let fallback = try await pair.mac.codeWorkspace(pair.macReview)
                    #expect(fallback.issue != nil)
                    #expect(fallback.drafts == [draft])
                    world.phone.releaseHeldRead()
                    let allowed = try await waiting
                    #expect(allowed.drafts == [draft])
                    #expect(allowed.feedback == fallback.feedback)
                    #expect(allowed.issue == nil)
                    try pair.github.expect([.read])
                    let restored = try await pair.mac.codeWorkspace(pair.macReview)
                    #expect(restored.issue == nil)
                    #expect(restored.drafts == [draft])
                case .denied, .accountChanged:
                    await #expect(throws: ReviewClientError.server(403)) {
                        try await pair.mac.codeWorkspace(pair.macReview)
                    }
                    await pair.phone.refresh()
                    #expect(pair.phone.pullRegistrations?.contains(source.registration) == false)
                    world.phone.releaseHeldRead()
                    do {
                        _ = try await waiting
                        Issue.record("A late response exposed a retired workspace")
                    } catch ReviewClientError.superseded {}
                    // An old client can still name the pin. The listener must
                    // refuse it even if a correct reader would stop locally.
                    let transport = try #require(pair.phone.grant?.transport)
                    await #expect(throws: ReviewClientError.server(403)) {
                        try await transport.pull(.code(pair.phoneReview.codeDestination, .read))
                    }
            }
            try await world.settle()
            let remaining: Set<UUID> = switch access {
                case .outage: [peer.registration, source.registration]
                case .denied: [peer.registration]
                case .accountChanged: []
            }
            #expect(await world.mini.denied(peer) == !remaining.contains(peer.registration))
            #expect(await world.mini.denied(source) == !remaining.contains(source.registration))
            for session in [pair.phone, pair.mac] {
                #expect(session.pullRegistrations == remaining)
                #expect(Set(session.savedListings.map(\.repository.registration)) == remaining)
                let saved = try await session.savedPullReview(Fixture.id, pinned: nil)
                #expect((saved != nil) == remaining.contains(source.registration))
            }
            #expect(pair.github.attempts == 0)
        }
    }

    /// DiscussionOrdering. A read captured before the save must not hide the
    /// saved version after the phone has already retired its local queue entry.
    @Test func staleReadAfterSaveRetainsTheAcknowledgedDraft() async throws {
        try await ReviewTestWorld.run(catalog: true) { world in
            let pair = try await Pair(world)
            try pair.github.expect([.read, .read])
            world.phone.holdNextCodeRead()
            async let old = pair.phone.codeWorkspace(pair.phoneReview)
            try await world.phone.waitForHeldRead()
            let draft = pair.draft("Use SwiftData")
            try await pair.save(draft)
            world.phone.releaseHeldRead()
            let shown = try await old
            #expect(shown.drafts == [draft])
            #expect(shown.unsynced.isEmpty)
            let received = try await pair.mac.codeWorkspace(pair.macReview)
            #expect(received.drafts == [draft])
            #expect(received.unsynced.isEmpty)
            #expect(pair.github.attempts == 0)
            try await world.settle()
        }
    }
}

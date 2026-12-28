import Foundation
import MrReviewAPI
@testable import MrReviewUI
import TestHostSupport
import Testing

@MainActor
struct ReviewActivityTests {
    @Test func loadingOrReopeningAnImportedThreadNeverAuthorizesAnAnswer() async throws {
        let fixture = DiscussionFixture()
        let reader = fixture.reader()
        await reader.refreshActivity()
        reader.open(.thread("thread"), reveal: true)
        await reader.reload()
        #expect(reader.canAsk)
        #expect(fixture.immediateRetries.isEmpty && fixture.submissions.isEmpty)
        let action = DiscussionAction.transfer(
            threadID: "thread",
            requestID: "request",
            assignmentID: "previous",
            openingID: "opening",
            handler: .immediate,
        )
        let permission = try #require(reader.answerAuthorization)
        reader.submit(action, permission: permission)
        try await waitForAsync { !reader.sending }
        #expect(fixture.submissions.count == 1)
        #expect(fixture.submissions.first?.authorizingDigest == permission.discussionDigest)
        #expect(fixture.submissions.first?.agentID == permission.agent.id)
        #expect(fixture.submissions.first?.action == action)
    }

    @Test func lostImmediateRetryUsesOnePermissionAndRefusesChangedContext() async throws {
        let fixture = DiscussionFixture()
        let reader = fixture.reader()
        await reader.refreshActivity()
        let permission = try #require(reader.answerAuthorization)
        let job = ImmediateAnswer(
            threadID: "thread",
            requestID: "request",
            assignmentID: "assignment",
            openingID: "opening",
            state: .failed,
            message: "Try again",
        )
        fixture.loseRetryResponse = true
        reader.retryAnswer(job, permission: permission)
        try await waitForAsync { !reader.activity.retrying }
        #expect(reader.error != nil)
        fixture.loseRetryResponse = false
        reader.retryAnswer(job, permission: permission)
        try await waitForAsync { !reader.activity.retrying }
        #expect(fixture.immediateRetries.count == 2)
        #expect(fixture.immediateRetries.first == fixture.immediateRetries.last)
        #expect(fixture.immediateRetries.first?.agentID == permission.agent.id)
        reader.discussion = ReviewDiscussion(digest: "changed")
        reader.retryAnswer(job, permission: permission)
        #expect(!reader.activity.retrying)
        #expect(fixture.immediateRetries.count == 2)
    }

    @Test func aReboundConversationRequiresFreshConsentEvenWhenTheModeLooksIdentical() async throws {
        let fixture = DiscussionFixture()
        let reader = fixture.reader()
        await reader.refreshActivity()
        let old = try #require(reader.answerAuthorization)
        let move = DiscussionAction.transfer(
            threadID: "thread",
            requestID: "question",
            assignmentID: "batch",
            openingID: "opening",
            handler: .immediate,
        )
        let job = ImmediateAnswer(
            threadID: "thread",
            requestID: "question",
            assignmentID: "assignment",
            openingID: "opening",
            state: .failed,
            message: "Retry",
        )
        fixture.loseRetryResponse = true
        reader.retryAnswer(job, permission: old)
        try await waitForAsync { !reader.activity.retrying }

        fixture.agent = ReviewAgent(id: "rebound", forksConversation: true)
        await reader.refreshActivity()
        reader.submit(move, permission: old)
        reader.retryAnswer(job, permission: old)
        #expect(!reader.sending && !reader.activity.retrying)
        #expect(fixture.submissions.isEmpty && fixture.immediateRetries.count == 1)

        fixture.loseRetryResponse = false
        let current = try #require(reader.answerAuthorization)
        reader.retryAnswer(job, permission: current)
        try await waitForAsync { !reader.activity.retrying }
        #expect(fixture.immediateRetries.count == 2)
        #expect(fixture.immediateRetries.last?.agentID == "rebound")
        #expect(fixture.immediateRetries.last?.id != fixture.immediateRetries.first?.id)

        fixture.agent = nil
        await reader.refreshActivity()
        #expect(!reader.canAsk)
    }

    @Test func changesAndDisconnectionInvalidateTheDisplayedCheck() async {
        let fixture = DiscussionFixture()
        let reader = fixture.reader()
        await reader.refreshActivity()
        #expect(reader.hasCurrentCheck && reader.canAsk)
        reader.discussion = ReviewDiscussion(guidanceDigest: "new guidance")
        #expect(!reader.hasCurrentCheck)
        reader.discussion = fixture.value
        fixture.connection = .interrupted(URLError(.notConnectedToInternet))
        #expect(!reader.hasCurrentCheck && !reader.canAsk)
        // A parked reader can miss the entire offline interval.
        fixture.connection = .current(.init())
        #expect(!reader.hasCurrentCheck)
    }

    @Test func reconnectDoesNotRenewAnInterruptedCheck() async {
        let fixture = DiscussionFixture()
        let reader = fixture.reader()
        await reader.refreshActivity()
        #expect(reader.hasCurrentCheck)
        let previous = reader.activity.clearance

        fixture.loadClearance = { [unowned fixture] in
            fixture.connection = .interrupted(URLError(.notConnectedToInternet))
            let unknown = ClearanceResult(status: "unknown")
            return ReviewClearance(
                checkedAt: nil,
                scope: "Offline copy",
                signOff: unknown,
                completion: unknown,
                publication: "Unverified",
                evidence: [],
            )
        }
        await reader.refreshActivity()
        fixture.connection = .current(.init())
        #expect(!reader.hasCurrentCheck)
        #expect(reader.activity.clearance == previous)

        fixture.loadClearance = nil
        await reader.refreshActivity()
        #expect(reader.hasCurrentCheck)
    }

    @Test func onlyGitHubReviewURLsBecomeActionsInTheReport() {
        let message = ClearanceMessage.linked("""
        Resolve https://github.com/example/repo/pull/11#discussion_r1
        https://github.com.evil.example/example/repo/pull/11
        https://github.com/example/repo/settings
        https://user@github.com/example/repo/pull/11
        file:///tmp/file
        """)
        #expect(message.runs.compactMap { $0.link?.absoluteString } == [
            "https://github.com/example/repo/pull/11#discussion_r1",
        ])
    }

    @Test func askingPinsTheDisplayedDigestAndNeverSendsAChangedDraft() async throws {
        let fixture = DiscussionFixture()
        let reader = fixture.reader()
        await reader.refreshActivity()
        try reader.reply(to: #require(fixture.value.threads.first))
        let editor = try #require(reader.composer)
        let old = editor.versionID
        editor.form.body = "Does retry keep the original?"
        try await waitForAsync { editor.current != nil }
        let permission = try #require(reader.answerAuthorization)
        reader.ask(editor, version: old, permission: permission)
        reader.ask(
            editor,
            version: editor.versionID,
            permission: AnswerAuthorization(agent: permission.agent, discussionDigest: "different"),
        )
        #expect(!reader.sending && fixture.submissions.isEmpty)
        reader.ask(editor, version: editor.versionID, permission: permission)
        try await waitForAsync { !reader.sending }
        #expect(fixture.submissions.count == 1)
        #expect(fixture.submissions.first?.authorizingDigest == permission.discussionDigest)
        #expect(fixture.submissions.first?.agentID == permission.agent.id)
        #expect(fixture.submissions.first?.action == editor.action(.immediate))
    }

    @Test(arguments: ["checkout", "draft", "history", "discussion", "guidance"])
    func unchangedEventIDsDoNotAuthorizeADifferentPreview(_ changed: String) throws {
        let fixture = DiscussionFixture()
        let inputs = try BatchInputs(
            summary: #require(fixture.reviews.first),
            discussion: fixture.value,
        )
        let batch = ReviewBatch(
            id: "pinned",
            fingerprint: "proof",
            requestIDs: [],
            latestEvents: inputs.latest,
            issues: [],
            branch: "review",
            registration: changed == "checkout" ? "changed" : inputs.registration,
            draftDigest: changed == "draft" ? "changed" : inputs.draft,
            historyDigest: changed == "history" ? "changed" : inputs.history,
            discussionDigest: changed == "discussion" ? "changed" : inputs.discussionDigest,
            guidanceDigest: changed == "guidance" ? "changed" : inputs.guidanceDigest,
        )
        let preview = BatchPreview(inputs: inputs, selected: [], batch: batch)
        #expect(preview.request(current: inputs) == nil)
    }

    @Test func previewOnlyOffersTheExactSelectionAndSupportsPublicationAlone() throws {
        let fixture = DiscussionFixture()
        let original = try #require(fixture.value.threads.first)
        let thread = ReviewThread(
            id: original.id,
            events: original.events,
            anchor: original.anchor,
            openingID: original.openingID,
            pending: [
                .init(
                    id: "question",
                    assignmentID: "batch",
                    openingID: "question",
                    handler: .batch,
                ),
                .init(
                    id: "other",
                    assignmentID: "immediate",
                    openingID: "question",
                    handler: .immediate,
                ),
            ],
        )
        let summary = try #require(fixture.reviews.first)
        let inputs = BatchInputs(summary: summary, discussion: ReviewDiscussion(threads: [thread]))
        #expect(inputs.items.map(\.id) == ["question"])
        func preview(_ requests: [String], selected: Set<String>) -> BatchPreview {
            let batch = ReviewBatch(
                id: "pinned",
                fingerprint: "proof",
                requestIDs: requests,
                latestEvents: inputs.latest,
                issues: [],
                branch: "review",
                registration: inputs.registration,
                draftDigest: inputs.draft,
                historyDigest: inputs.history,
                discussionDigest: inputs.discussionDigest,
                guidanceDigest: inputs.guidanceDigest,
            )
            return BatchPreview(inputs: inputs, selected: selected, batch: batch)
        }
        let normal = preview(["question"], selected: ["question"])
        let copied = try #require(normal.request(current: inputs))
        #expect(copied == normal.batch.handoff(series: inputs.series))
        #expect(copied.contains("pinned"))
        #expect(copied.contains("Handle only the selected requests"))
        #expect(normal.request(current: nil) == nil)
        #expect(normal
            .request(current: BatchInputs(summary: summary, discussion: fixture.value)) == nil)
        #expect(preview([], selected: ["question"]).request(current: inputs) == nil)
        #expect(preview([], selected: []).request(current: inputs)?
            .contains("Publish this reviewed series only") == true)
    }
}

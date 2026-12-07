import Foundation
import MrReviewAPI
@testable import MrReviewUI
import Testing

@MainActor
struct ReviewActivityTests {
    @Test func changesAndDisconnectionInvalidateTheDisplayedCheck() async {
        let fixture = DiscussionFixture()
        let reader = fixture.reader()
        await reader.refreshActivity()
        #expect(reader.hasCurrentCheck)
        reader.discussion = ReviewDiscussion(guidanceDigest: "new guidance")
        #expect(!reader.hasCurrentCheck)
        reader.discussion = fixture.value
        fixture.connection = .interrupted(URLError(.notConnectedToInternet))
        #expect(!reader.hasCurrentCheck)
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

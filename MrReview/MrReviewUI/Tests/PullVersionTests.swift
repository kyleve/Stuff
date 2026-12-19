import MrReviewAPI
@testable import MrReviewUI
import SwiftUI
import TestHostSupport
import Testing
import UIKit

@MainActor
struct PullVersionTests {
    let sample = CodeExample()

    private func edited(_ body: String?) -> PullReview {
        let review = sample.review
        let summary = review.metadata.summary
        let diff = review.diff
        return .init(
            repository: review.repository,
            metadata: .init(summary: .init(
                id: summary.id,
                title: "Renamed",
                baseRef: summary.baseRef,
                headRef: summary.headRef,
                base: summary.base,
                head: summary.head,
                draft: true,
                state: summary.state,
                bodyDigest: body.map { _ in "edited" },
            ), body: body, stack: [], issue: nil),
            diff: .init(
                id: "metadata",
                base: diff.base,
                mergeBase: diff.mergeBase,
                head: diff.head,
                files: diff.files,
            ),
            focus: body.map { [.init(
                reason: $0,
                fileID: "lock",
                side: .new,
                lines: 9 ... 9,
                issue: nil,
            )] } ?? [],
            plans: [],
        )
    }

    @Test(arguments: [nil, "Inspect the change."] as [String?])
    func metadataKeepsThePatchAndBindsNewCommentsToTheVerifiedDescription(
        _ body: String?,
    ) async throws {
        var loaded: String?
        let reader = PullReader(sample.review, connect: { review in
            PullConnections(discussion: .init(load: {
                loaded = review.diff.id
                return .current(sample.state([]))
            }, change: sample.service.change, preview: sample.service.preview))
        })
        let code = try #require(reader.code)
        let patch = PullRuleExample().patch
        reader.display(patch)
        let position = PullPosition(file: "lock", side: .new, line: 9)
        reader.top = position
        code.edit(sample.draft.anchor, thread: sample.draft.threadID, saved: sample.draft)
        let editor = try #require(code.editors.values.first)
        editor.text = sample.editedReply
        let latest = edited(body)
        guard case .updated = try reader.receive(latest, opening: false, linked: false)
        else { Issue.record("Metadata offered as code"); return }
        reader.applyPendingMetadata()
        #expect(reader.review == sample.review)
        #expect(editor.text == sample.editedReply)
        #expect(code.hasPendingEdits)
        #expect(reader.readyMetadata == nil)
        code.cancel(editor)
        code.presented = false
        #expect(reader.readyMetadata == latest.diff.id)
        reader.applyPendingMetadata()
        #expect(reader.pendingMetadata == nil)
        #expect(reader.top == position)
        #expect(reader.section("lock")?.patch == patch)
        #expect(reader.review.metadata == latest.metadata)
        #expect(reader.map.hasDescription == (body != nil))
        #expect(reader.fileMarkers["lock"]?.focusCount ?? 0 == latest.focus.count)
        #expect(reader.destination().comparison == latest.diff.id)
        #expect(reader.place == .pull(reader.readingDestination))
        let current = try #require(reader.code)
        #expect(current === code)
        await current.refresh()
        #expect(loaded == latest.diff.id)
        #expect(current.review.diff.id == latest.diff.id)
        let anchor = try #require(reader.codeAnchor(patch.file))
        current.edit(anchor)
        #expect(current.editors.values.first?.anchor.target.comparison == latest.diff.id)
    }

    @Test func aPushSupersedesMetadataWaitingForTheViewerToFinish() throws {
        let viewer = PullViewerService(
            index: { _ in throw CancellationError() },
            manifest: { _, _ in throw CancellationError() },
            override: { _ in },
        )
        let reader = PullReader(sample.review, viewerService: viewer)
        let browser = try #require(reader.viewers)
        browser.composeAfterDismiss = {}
        let text = edited("Description edited while closing a visualization")
        _ = try reader.receive(text, opening: false, linked: false)
        #expect(reader.pendingMetadata == text)
        #expect(reader.readyMetadata == nil)
        let update = PullVersionExample.offer(for: sample.review)
        guard case .offer = try reader.receive(update.latest, opening: false, linked: false)
        else { Issue.record("A push did not supersede a waiting edit"); return }
        browser.composeAfterDismiss = nil
        reader.applyPendingMetadata()
        #expect(reader.pendingMetadata == nil)
        #expect(reader.review == sample.review)
    }

    @Test func exactLinksStayPinnedAndOtherRegistrationsCannotOfferAnUpdate() throws {
        let reader = PullReader(sample.review)
        let next = edited("New text")
        guard case .updated = try reader.receive(next, opening: false, linked: true)
        else { Issue.record("Metadata offered for a pinned link"); return }
        #expect(reader.review == sample.review)
        #expect(reader.destination().comparison == sample.review.diff.id)
        #expect(throws: InboxRouteError.self) {
            try reader.receive(CodeExample().review, opening: true, linked: false)
        }
        guard case .updated = try reader.receive(next, opening: true, linked: true)
        else { Issue.record("Could not refresh metadata"); return }
        #expect(reader.destination().comparison == next.diff.id)
    }

    @Test func reconnectOffersNewCodeWithoutReplayingAnEarlierNavigation() throws {
        let reader = PullReader(sample.review)
        let link = reader.destination()
        let push = PullVersionExample.offer(for: sample.review).latest
        for intent in [PullOpenRequest.Intent.latest, .resume(ReviewResume())] {
            let explicit = PullOpenRequest(intent: intent)
            #expect(explicit.retry().target(link, leftLink: false) == nil)
            #expect(explicit.retry() != explicit)
            let reconnect = PullOpenRequest()
            let target = reconnect.target(link, leftLink: false)
            #expect(target == link)
            #expect(reconnect.target(link, leftLink: true) == nil)
            guard case .offer = try reader.receive(
                push,
                opening: reconnect.opensLatest,
                linked: target != nil,
            ) else { Issue.record("Reconnect replaced the linked comparison"); return }
            #expect(reader.review == sample.review)
        }
    }

    @Test func aLateEditBlocksSwitchingButNotPreviewing() throws {
        let reader = PullReader(sample.review, discussion: sample.service)
        let code = try #require(reader.code)
        let next = PullVersionExample.offer(for: sample.review)
        guard case let .offer(offer) = try reader.receive(
            next.latest,
            opening: false,
            linked: false,
        )
        else { Issue.record("Opened without confirmation"); return }
        #expect(offer.changes.files.count == 3)
        guard case .replace = try reader.receive(next.latest, opening: true, linked: false)
        else { Issue.record("Could not switch"); return }
        code.edit(sample.draft.anchor, thread: sample.draft.threadID, saved: sample.draft)
        let editor = try #require(code.editors.values.first)
        editor.text = sample.editedReply
        code.presented = false
        guard case .offer = try reader.receive(next.latest, opening: true, linked: false)
        else { Issue.record("Switched during an edit"); return }
        #expect(code.presented)
        #expect(code.operationIssue != nil)
        #expect(reader.review == sample.review)
        #expect(editor.text == sample.editedReply)
    }

    @Test func previewDismissesWithoutSwitchingAndOpensOnlyOnRequest() async throws {
        let example = PullVersionExample()
        var opened = 0
        let host = UIHostingController(rootView: NavigationStack {
            Text("Review")
                .toolbar {
                    PullVersionToolbar(
                        reader: example.reader,
                        offer: example.offer,
                        loading: false,
                        open: { opened += 1 },
                    )
                }
                .navigationBarTitleDisplayMode(.inline)
        }.environment(\.localProgress, example.progress).reviewRoot())
        try await show(host) { _ in
            let window = try #require(host.view.window)
            window.layer.speed = 1
            try await activateHostedButton("New version", in: window) { $0 == "New version" }
            try await activateHostedButton("Keep reading", in: window) { $0 == "Keep reading" }
            try await waitForHostedState("Dismiss preview", in: window) {
                host.presentedViewController == nil
            }
            #expect(opened == 0)
            try await activateHostedButton("New version", in: window) { $0 == "New version" }
            try await activateHostedButton("Open latest", in: window) { $0 == "Open latest" }
            try await waitForHostedState("Accept preview", in: window) { opened == 1 }
        }
    }
}

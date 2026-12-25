import Foundation
import MrReviewAPI
import MrReviewCore
@testable import MrReviewUI
import SwiftUI
import TestHostSupport
import Testing
import UIKit

@MainActor
struct DiscussionRevisionTests {
    @Test(arguments: [nil, 408, 429, 503] as [Int?])
    func temporaryValidationFailureHidesThePlanButKeepsTheFailedEditForRetry(
        status: Int?,
    ) async throws {
        let fixture = DiscussionFixture()
        var displayed: DiscussionReader?
        var attempts = [ReviewDraft]()
        @MainActor func content(failure: (any Error)? = nil) -> some View {
            PlanValidation(
                refresh: UUID(),
                validate: {
                    if let failure {
                        throw failure
                    }
                },
                makeReader: fixture.reader,
                detail: { reader in Text("Plan").onAppear { displayed = reader } },
                unavailable: { _ in Text("Unavailable").onAppear { displayed = nil } },
            )
        }
        let host = UIHostingController(rootView: content())
        try await show(host) { _ in
            try await waitForAsync { displayed != nil }
            let editor = DiscussionComposer(form: .init(
                purpose: .comment(nil),
                body: "Keep this",
            )) {
                attempts.append($0)
                if attempts.count == 1 {
                    throw DiscussionError.conflict("Full disk")
                }
            }
            displayed?.composer = editor
            editor.save()
            try await waitForAsync { editor.failure != nil }
            if let status {
                host.rootView = content(failure: ReviewClientError.server(status))
            } else {
                host.rootView = content(failure: URLError(.timedOut))
            }
            try await waitForAsync { displayed == nil }
            host.rootView = content()
            try await waitForAsync { displayed != nil }
            let restored = try #require(displayed?.pendingEditor)
            #expect(restored === editor && restored.form.body == "Keep this")
            restored.save()
            try await waitForAsync { restored.current != nil }
            #expect(attempts.count == 2 && attempts.first == attempts.last)

            let refusal: ReviewClientError = status == nil ? .changed : .server(403)
            host.rootView = content(failure: refusal)
            try await waitForAsync { displayed == nil }
            host.rootView = content()
            try await waitForAsync { displayed != nil }
            #expect(displayed?.composer == nil)
        }
    }

    @Test func discussionLinksUseTheRecordedPageAndVersion() throws {
        let fixture = DiscussionFixture(fullPage: true)
        let reader = fixture.reader()
        let thread = try #require(fixture.value.threads.first)
        let question = try #require(thread.events.first)
        let unrelated = try #require(thread.events.last)
        #expect(reader.messageLinkAction(for: unrelated, reveal: nil) == nil)

        let answer = DiscussionEvent(
            id: "answer-with-link",
            actor: unrelated.actor,
            timestamp: unrelated.timestamp,
            action: unrelated.action,
            viewed: question.viewed,
        )
        let navigation = ReviewNavigation()
        navigation.showListedPlan(reader.reviewID)
        navigation.columns.appeared(UUID(), panel: .plan(reader))
        let action = try #require(reader.messageLinkAction(
            for: answer,
            reveal: { navigation.visit(.review) },
        ))
        let display = try #require(reader.display)
        let checks = try #require(display.reader.content.pages.first { $0.id == "checks" })
        display.reader.open(page: checks.id, section: nil)
        reader.presented = true
        try action(#require(URL(string: thread.anchor.page)))
        #expect(navigation.focus == .review)
        #expect(display.reader.page.path == thread.anchor.page)
        #expect(reader.presented)
    }

    @Test func changingVersionsClearsBothProjectionsEvenIfTheNextReadFails() async throws {
        let fixture = DiscussionFixture()
        let reader = fixture.reader()
        let item = DiscussionItem.thread("thread")
        reader.earlier = fixture.value
        reader.earlierIndex = reader.index
        var release: CheckedContinuation<ReviewDiscussion, Never>?
        fixture.load = { await withCheckedContinuation { release = $0 } }
        let old = Task { await reader.reload() }
        try await waitForAsync { release != nil }
        reader.changedVersion()
        fixture.load = { throw DiscussionError.damaged("Unreadable review") }
        await reader.reload()
        release?.resume(returning: fixture.value)
        await old.value
        #expect(reader.loadError != nil)
        #expect(reader.discussion == nil && reader.earlier == nil)
        #expect(reader.index[item] == nil && reader.earlierIndex[item] == nil)
    }

    @Test func earlierReplySurvivesDraftSyncAndNavigationBeforeSubmission() async throws {
        let fixture = DiscussionFixture()
        let reader = fixture.reader()
        let thread = try #require(fixture.value.threads.first)
        let display = try #require(reader.display)
        let earlier = DiscussionAnchor(
            page: thread.anchor.page,
            blockID: thread.anchor.blockID,
            digest: "before",
            revision: "one",
        )
        let old = ReviewThread(
            id: thread.id,
            events: thread.events,
            anchor: thread.anchor,
            placement: earlier,
            openingID: thread.openingID,
        )
        reader.earlierIndex = DiscussionIndex(
            ReviewDiscussion(threads: [old]),
            digest: earlier.digest,
        )
        display.showingChanges = true
        reader.open(.thread(thread.id), reveal: false, version: earlier.version)
        reader.reply(to: thread)
        let editor = try #require(reader.composer)
        editor.form.body = "What changed?"
        try await waitForAsync { editor.current != nil }
        let saved = try #require(editor.current)
        display.showingChanges = false
        reader.changedVersion()
        reader.resume(saved)
        let restored = try #require(reader.composer)
        #expect(restored.form.viewed == earlier.version)
        #expect(restored.form.anchor == thread.anchor)
        try reader.submit(#require(restored.action(.batch)), from: restored)
        try await waitForAsync { fixture.submissions.count == 1 }
        #expect(fixture.submissions.first?.viewed == earlier.version)
        #expect(thread.events.last?.viewedLabel == "Draft 93d4ac32b115")
    }

    @Test func embeddedDraftAndShareLinkKeepTheOriginalRegistration() async throws {
        let fixture = DiscussionFixture()
        let standalone = fixture.reader()
        let association = PullAssociation(
            id: .init(repository: "owner/repo", number: 31),
            registration: UUID(),
            comparison: "comparison",
            binding: UUID(),
            series: "Plans/example",
            checksum: nil,
            revision: nil,
        )
        let embedded = DiscussionReader(
            session: fixture,
            reviewID: standalone.reviewID,
            model: standalone.model,
            association: association,
        )
        try embedded.reply(to: #require(fixture.value.threads.first))
        let editor = try #require(embedded.composer)
        editor.form.body = "Preserve this question"
        try await waitForAsync { editor.current != nil }
        let saved = try #require(editor.current)
        embedded.closeEditor()
        standalone.resume(saved)
        #expect(standalone.error != nil)
        #expect(standalone.composer == nil)
        embedded.resume(saved)
        let restored = try #require(embedded.composer)
        #expect(restored.form.association == association)
        try embedded.submit(#require(restored.action(.batch)), from: restored)
        try await waitForAsync { fixture.submissions.count == 1 }
        #expect(fixture.submissions.first?.association == association)

        let display = try #require(embedded.display)
        let page = try #require(ReviewDestination(url: display.link(
            embedded.reviewID,
            association: association,
        )))
        let link = DiscussionItem.thread("thread").link(from: page)
        let navigation = ReviewNavigation()
        navigation.open(link)
        #expect(navigation.request?.target.association == association)
    }

    @Test func refusedActionsKeepRetryAndReturnDistinct() async throws {
        let fixture = DiscussionFixture()
        let reader = fixture.reader()
        reader.retryPending("retry")
        reader.discardPending("return")
        try await waitForAsync { !fixture.retries.isEmpty && !fixture.returned.isEmpty }
        #expect(fixture.retries == ["retry"])
        #expect(fixture.returned == ["return"])
    }

    @Test func proposalDecisionAndAmendmentPreviewTheSameRecordedTarget() throws {
        let moved = context("moved")
        let original = context("original")
        let proposed = context("proposal")
        let active = wording("active", target: original)
        let proposal = wording("proposal", target: proposed)
        let move = DiscussionEvent(
            id: "move",
            actor: .owner("Owner"),
            timestamp: "today",
            action: .reattach(
                recordID: "note",
                expected: proposal.id,
                anchor: moved.anchor,
            ),
            context: moved,
        )
        let competing = GuidanceNote(
            id: "note",
            events: [active, proposal, move],
            anchor: moved.anchor,
            placement: moved.anchor,
            effective: active,
            proposal: proposal,
        )
        #expect(competing.target(for: active) == moved)
        #expect(competing.target(for: proposal) == proposed)
        let decision = try #require(competing.draft(for: proposal, decision: .adopt))
        let amendment = try #require(competing.draft(for: proposal, decision: nil))
        #expect(decision.title == "Adopt proposal")
        #expect(decision.anchor == proposed.anchor && amendment.anchor == proposed.anchor)
        #expect(decision.excerpt == proposed.excerpt && amendment.excerpt == proposed.excerpt)
        #expect(GuidanceFilter(page: proposed.anchor.page).matches(competing))
        #expect(GuidanceFilter(page: moved.anchor.page).matches(competing))
        let lone = GuidanceNote(
            id: "note",
            events: [proposal, move],
            anchor: moved.anchor,
            proposal: proposal,
        )
        #expect(lone.draft(for: proposal, decision: .adopt)?.anchor == moved.anchor)
        #expect(lone.draft(for: proposal, decision: nil)?.excerpt == moved.excerpt)
    }

    private func context(_ name: String) -> DiscussionContext {
        let anchor = DiscussionAnchor(page: name + ".md", blockID: "block", digest: name)
        return DiscussionContext(anchor: anchor, excerpt: name, blockDigest: name)
    }

    private func wording(_ id: String, target: DiscussionContext) -> DiscussionEvent {
        DiscussionEvent(
            id: id,
            actor: .agent("Planner"),
            timestamp: "today",
            action: .guide(
                anchor: target.anchor,
                body: id,
                kind: .preference,
                scope: .target,
            ),
            context: target,
        )
    }
}

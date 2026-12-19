import Foundation
import MrReviewAPI
@testable import MrReviewUI
import TestHostSupport
import Testing

@MainActor
struct ReviewShelfTests {
    @Test func stackMembersKeepTheirOwnCardAndLocationWhenReopenedFromHome() {
        let shelf = ReviewShelf()
        let scope = CodeExample().scope
        let registration = scope.repository.registration
        let other = PullID(repository: scope.id.repository, number: scope.id.number + 1)
        func listed(_ id: PullID) -> ReviewNavigation {
            let branch = ReviewNavigation()
            branch.selection = .pull(id)
            branch.inboxRegistration = registration
            branch.visit(.review)
            return branch
        }
        let first = listed(scope.id)
        shelf.show(first, exact: false)
        let firstLocation = first.location.intent
        shelf.openMember(other, from: first, registration: registration)
        let second = shelf.active
        let secondLocation = second.location.intent
        #expect(shelf.open == [first, second])
        #expect(first.choice(in: nil)?.label == "#\(scope.id.number)")
        #expect(second.choice(in: nil)?.label == "#\(other.number)")
        second.visit(.library)
        shelf.show(listed(scope.id), exact: false)
        #expect(shelf.active === first && first.path.isEmpty && first.location
            .intent == firstLocation)
        first.visit(.library)
        shelf.show(listed(other), exact: false)
        #expect(shelf.active === second && second.location.intent == secondLocation)
        #expect(shelf.open == [first, second])
        let page = second.topID
        second.path.append(.plan(.init(reviewID: "linked", pageID: "first")))
        shelf.back(from: second, pageID: second.topID)
        #expect(second.topID == page && shelf.hasReturnLink(second))
        shelf.back(from: second, pageID: page)
        #expect(shelf.active === first && shelf.open == [first, second])
    }

    @Test func homeRestoresTheLastCardAndExplicitCloseRemovesOnlyThatCard() {
        let shelf = ReviewShelf()
        let first = plan("one")
        shelf.show(first, exact: false)
        let discussion = DiscussionFixture().reader()
        first.columns.appeared(UUID(), panel: .plan(discussion))
        #expect(first.focus == .discussion)
        first.visit(.library)
        let second = plan("two")
        shelf.show(second, exact: false)
        #expect(second.focus == .review)
        shelf.show(plan("one"), exact: false)
        #expect(shelf.open == [first, second])
        #expect(shelf.active === first && first.focus == .discussion)
        first.visit(.review)
        #expect(discussion.presented)
        shelf.choose(second.id)
        shelf.choose(first.id)
        #expect(first.focus == .review)
        discussion.browse(.drafts)
        #expect(first.focus == .discussion)
        first.columns.closeDiscussion()
        #expect(!discussion.presented && first.focus == .review)
        shelf.close()
        #expect(shelf.active === second && shelf.open == [second])
        shelf.close()
        #expect(shelf.open.isEmpty && shelf.active.focus == .library)
    }

    @Test func closingDuringAPlanSaveKeepsTheFailedEditUntilRetrySucceeds() async throws {
        let shelf = ReviewShelf()
        let branch = plan("review")
        shelf.show(branch, exact: false)
        let reader = DiscussionFixture().reader()
        branch.columns.appeared(UUID(), panel: .plan(reader))
        var release: CheckedContinuation<Void, any Error>?
        var attempts = [ReviewDraft]()
        let editor = DiscussionComposer(form: .init(purpose: .comment(nil), body: "Keep this")) {
            attempts.append($0)
            if attempts.count == 1 {
                try await withCheckedThrowingContinuation { release = $0 }
            }
        }
        reader.composer = editor
        editor.save()
        try await waitForAsync { release != nil }
        reader.closeEditor()
        branch.columns.closeDiscussion()
        shelf.close()
        #expect(shelf.active === branch && branch.focus == .discussion)
        #expect(reader.composer === editor && reader.draftIssue != nil)
        reader.discardFailedEdit(editor)
        #expect(reader.composer === editor)

        let other = plan("other")
        shelf.show(other, exact: false)
        release?.resume(throwing: DiscussionError.conflict("Full disk"))
        try await waitForAsync { editor.failure != nil }
        #expect(shelf.active === other)
        shelf.choose(branch.id)
        branch.columns.closeDiscussion()
        shelf.close()
        #expect(shelf.active === branch && branch.focus == .discussion)
        #expect(reader.composer?.form.body == "Keep this")
        editor.save()
        try await waitForAsync { editor.current != nil }
        #expect(attempts.count == 2 && attempts.first == attempts.last)
        #expect(reader.draftIssue == nil)
        shelf.close()
        #expect(shelf.open == [other])
    }

    @Test func backStopsAtTheFailedPlanEditorAndDiscardKeepsItsLastSavedVersion() async throws {
        let shelf = ReviewShelf()
        let branch = plan("first")
        shelf.show(branch, exact: false)
        let reader = DiscussionFixture().reader()
        branch.path = [.plan(.init(reviewID: reader.reviewID, pageID: "first"))]
        branch.columns.appeared(UUID(), panel: .plan(reader))
        var saved: ReviewDraft?
        let editor = DiscussionComposer(form: .init(purpose: .comment(nil), body: "Original")) {
            guard saved == nil else { throw DiscussionError.conflict("Full disk") }
            saved = $0
        }
        reader.composer = editor
        editor.save()
        try await waitForAsync { editor.current != nil }
        editor.form.body = "Unsaved changes"
        try await waitForAsync { editor.failure != nil }
        reader.browse(.drafts)
        branch.path.append(.plan(.init(reviewID: "nested", pageID: "first")))
        branch.columns.appeared(UUID(), panel: .plan(DiscussionFixture().reader()))
        shelf.close()
        #expect(shelf.active === branch && branch.message != nil)
        branch.backOneReview()
        #expect(branch.path.count == 1)
        branch.columns.appeared(UUID(), panel: .plan(reader))
        branch.backOneReview()
        #expect(branch.path.count == 1 && reader.composer === editor)
        #expect(reader.composer?.form.body == "Unsaved changes")
        reader.discardFailedEdit(editor)
        #expect(reader.composer == nil && reader.unsaved.isEmpty)
        #expect(editor.saved == saved && saved != nil)
        #expect(!branch.columns.hasPendingEdits)
        branch.backOneReview()
        #expect(branch.path.isEmpty)
    }

    @Test func closingAReviewRestoresItsUnfinishedCommentEvenAfterSwitchingCards() throws {
        let shelf = ReviewShelf()
        let sample = CodeExample()
        let branch = shelf.active
        branch.open(.pull(sample.scope.id, nil))
        let reader = PullReader(sample.review, discussion: sample.service)
        let code = try #require(reader.code)
        branch.columns.appeared(UUID(), panel: .code(reader, code))
        code.edit(sample.anchor)
        let editor = try #require(code.editors.values.first)
        editor.text = "Check the snapshot"
        branch.columns.closeDiscussion()
        #expect(!code.presented)
        let other = plan("another")
        shelf.show(other, exact: false)
        #expect(shelf.active === other)
        shelf.choose(branch.id)
        shelf.close()
        #expect(shelf.active === branch && branch.focus == .discussion)
        #expect(code.path.last == .editor(editor.id))
        #expect(editor.text == "Check the snapshot")
        code.cancel(editor)
        shelf.close()
        #expect(shelf.open == [other])
    }

    @Test func closingOverANestedReaderProtectsEditsButAccessRemovalStillRetiresTheBranch() throws {
        let shelf = ReviewShelf()
        let sample = CodeExample()
        let branch = shelf.active
        branch.open(.pull(sample.scope.id, nil))
        branch.inboxRegistration = sample.scope.repository.registration
        let reader = PullReader(sample.review, discussion: sample.service)
        let code = try #require(reader.code)
        branch.columns.appeared(UUID(), panel: .code(reader, code))
        code.edit(sample.anchor)
        let editor = try #require(code.editors.values.first)
        editor.text = "Recheck this change"
        branch.path.append(.plan(.init(reviewID: "plan", pageID: "first")))
        branch.columns.appeared(UUID(), panel: .plan(DiscussionFixture().reader()))
        withExtendedLifetime(reader) { shelf.close() }
        #expect(shelf.active === branch && branch.message != nil)
        shelf.retire(plans: [], registrations: [])
        #expect(shelf.open.isEmpty)
    }

    @Test func retiringTheSourceOfALinkKeepsTheAuthorizedReplyAndCannotReopenTheSource() throws {
        let shelf = ReviewShelf()
        let source = plan("source")
        shelf.show(source, exact: false)
        let sample = CodeExample()
        let link = PullDestination(
            id: sample.scope.id,
            registration: sample.scope.repository.registration,
            comparison: sample.scope.head,
            fileID: "lock",
            side: .new,
            lines: 10 ... 10,
            threadID: sample.thread.id,
        )
        shelf.follow(link.url)
        let linked = shelf.active
        #expect(linked.pinned == link && shelf.hasReturnLink(linked))
        let reader = PullReader(sample.review, discussion: sample.service)
        let code = try #require(reader.code)
        linked.columns.appeared(UUID(), panel: .code(reader, code))
        code.edit(sample.anchor, thread: sample.thread.id)
        let editor = try #require(code.editors.values.first)
        editor.text = "Please check the version"
        linked.columns.closeDiscussion()
        shelf.back(from: linked, pageID: linked.topID)
        #expect(shelf.active === linked && linked.focus == .discussion)
        shelf.retire(plans: [], registrations: [link.registration])
        #expect(shelf.active === linked && shelf.open == [linked])
        #expect(!shelf.hasReturnLink(linked))
        #expect(linked.columns.activeCode?.editors[editor.id]?.text == "Please check the version")
        code.cancel(editor)
        shelf.back(from: linked, pageID: linked.topID)
        shelf.choose(source.id)
        #expect(shelf.active === linked && shelf.open == [linked])
        shelf.retire(plans: [], registrations: [])
        #expect(shelf.open.isEmpty)
    }

    @Test func aBarePullLinkAboveItsPlanSurvivesRemovalOfJustThatPlan() {
        let shelf = ReviewShelf()
        let scope = CodeExample().scope
        let original = shelf.active
        original.open(.pull(scope.id, nil))
        original.inboxRegistration = scope.repository.registration
        original.path = [.plan(.init(reviewID: "narrower", pageID: "first"))]

        shelf.follow(scope.id.appURL)
        let linked = shelf.active
        shelf.resolved(linked, id: scope.id, registration: scope.repository.registration)
        #expect(linked !== original && shelf.active === linked)
        #expect(linked.checkCurrentLink)
        shelf.retire(plans: [], registrations: [scope.repository.registration])
        #expect(shelf.active === linked && original.path.isEmpty)
        shelf.back(from: linked, pageID: linked.topID)
        #expect(shelf.active === original && shelf.open == [original])
    }

    @Test func linkToAnAlreadyOpenReviewRestoresBothItsEarlierPositionAndTheSender() {
        let shelf = ReviewShelf()
        let first = plan("first")
        let second = plan("second")
        shelf.show(first, exact: false)
        shelf.show(second, exact: false)
        let destination = ReviewDestination(reviewID: "first", pageID: "next", thread: "reply")
        shelf.follow(destination.url)
        #expect(shelf.active === first && shelf.open == [first, second])
        guard case let .target(target, _) = first.path.last else {
            Issue.record("Expected the exact linked discussion above the original reader")
            return
        }
        #expect(target.request?.target == destination)
        shelf.back(from: first, pageID: first.topID)
        #expect(shelf.active === second && first.path.isEmpty)
        shelf.choose(first.id)
        #expect(shelf.active === first && first.request == nil)
    }

    @Test func aLateFirstAppearanceCannotAssignTheDraftToAnotherVisit() async throws {
        let shelf = ReviewShelf()
        let branch = plan("review")
        shelf.show(branch, exact: false)
        let root = branch.topID
        shelf.show(plan("review"), exact: true)
        let first = branch.topID
        shelf.show(plan("review"), exact: true)
        let second = branch.topID

        // Both links arrive before the first panel registers.
        let owner = UUID()
        let reader = DiscussionFixture().reader()
        branch.columns.appeared(owner, panel: .plan(reader), pageID: first)
        branch.columns.appeared(UUID(), panel: .plan(DiscussionFixture().reader()), pageID: second)
        shelf.back(from: branch, pageID: second)
        #expect(branch.topID == first)
        branch.columns.appeared(owner, panel: .plan(reader), pageID: first)
        let editor = DiscussionComposer(form: .init(purpose: .comment(nil), body: "Review this")) {
            _ in throw DiscussionError.conflict("Full disk")
        }
        reader.composer = editor
        editor.save()
        try await waitForAsync { editor.failure != nil }
        reader.browse(.drafts)

        shelf.show(plan("review"), exact: true)
        let third = branch.topID
        branch.columns.appeared(UUID(), panel: .plan(DiscussionFixture().reader()), pageID: third)
        shelf.back(from: branch, pageID: second)
        #expect(branch.topID == third)
        shelf.back(from: branch, pageID: third)
        #expect(branch.topID == first)
        branch.columns.appeared(owner, panel: .plan(reader), pageID: first)
        shelf.back(from: branch, pageID: first)
        #expect(branch.topID == first && reader.composer === editor)
        reader.discardFailedEdit(editor)
        shelf.back(from: branch, pageID: first)
        #expect(branch.topID == root)
    }

    @Test func repeatedBackCannotPopAFailedPlanEditBeforeItsPanelReturns() async throws {
        let shelf = ReviewShelf()
        let branch = plan("review")
        shelf.show(branch, exact: false)
        shelf.show(plan("review"), exact: true)
        let original = branch.topID
        let reader = DiscussionFixture().reader()
        let owner = UUID()
        branch.columns.appeared(owner, panel: .plan(reader), pageID: original)
        let editor = DiscussionComposer(form: .init(purpose: .comment(nil), body: "Keep this")) {
            _ in throw DiscussionError.conflict("Full disk")
        }
        reader.composer = editor
        editor.save()
        try await waitForAsync { editor.failure != nil }
        reader.browse(.drafts)

        shelf.show(plan("review"), exact: true)
        let covering = branch.topID
        let other = UUID()
        branch.columns.appeared(
            other,
            panel: .plan(DiscussionFixture().reader()),
            pageID: covering,
        )
        shelf.back(from: branch, pageID: covering)
        #expect(branch.topID == original)
        // The old action fires again. Then the new toolbar appears before
        // either reader has received its visibility callback.
        shelf.back(from: branch, pageID: covering)
        shelf.back(from: branch, pageID: original)
        #expect(branch.topID == original)
        branch.columns.disappeared(other)
        shelf.back(from: branch, pageID: original)
        #expect(branch.topID == original)
        branch.columns.appeared(owner, panel: .plan(reader), pageID: original)
        shelf.back(from: branch, pageID: original)
        #expect(branch.topID == original && reader.composer === editor)
        #expect(reader.composer?.form.body == "Keep this")
        reader.discardFailedEdit(editor)
        shelf.back(from: branch, pageID: covering)
        #expect(branch.topID == original)
        shelf.back(from: branch, pageID: original)
        #expect(branch.path.isEmpty)
    }

    @Test func backStopsAtTheReaderWithUnfinishedText() throws {
        let branch = ReviewNavigation()
        let sample = CodeExample()
        let reader = PullReader(sample.review, discussion: sample.service)
        let code = try #require(reader.code)
        let target = ReviewNavigation()
        target.open(.pull(sample.scope.id, nil))
        let pull = ReviewPush.target(target)
        branch.path = [pull]
        branch.columns.appeared(UUID(), panel: .code(reader, code))
        code.edit(sample.anchor)
        let editor = try #require(code.editors.values.first)
        editor.text = "Keep this"
        branch.path.append(.plan(.init(reviewID: "plan", pageID: "first")))
        branch.columns.appeared(UUID(), panel: .plan(DiscussionFixture().reader()))
        #expect(branch.columns.hasPendingEdits)
        branch.backOneReview()
        #expect(branch.path == [pull])
        branch.columns.appeared(UUID(), panel: .code(reader, code))
        branch.backOneReview()
        #expect(branch.path == [pull])
        #expect(code.path.last == .editor(editor.id))
        code.cancel(editor)
        branch.backOneReview()
        #expect(branch.path.isEmpty)
    }

    @Test func directTargetTakesPrecedenceOverTheParkedCard() {
        let shelf = ReviewShelf()
        let first = plan("one")
        first.columns.appeared(UUID(), panel: .plan(DiscussionFixture().reader()))
        shelf.show(first, exact: false)
        shelf.show(plan("two"), exact: false)
        let second = shelf.active
        second.settings = SettingsNavigation()
        let outbox = ReviewNavigation()
        outbox.showOutbox("one", association: nil)
        shelf.show(outbox, exact: true)
        #expect(shelf.active === first && first.focus == .review)
        guard case let .target(target, _) = first.path.last else {
            Issue.record("The outbox should open over the first review")
            return
        }
        #expect(first.path.count == 1 && target === outbox)
        #expect(second.settings == nil)
        #expect(shelf.open.count == 2)
    }

    @Test func sourceRemovalEvictsInactiveCardsAndWindowsNeverShareState() {
        let shelf = ReviewShelf()
        let first = plan("one")
        let second = plan("two")
        shelf.show(first, exact: false)
        shelf.show(second, exact: false)
        let other = ReviewShelf()
        other.show(plan("one"), exact: false)
        shelf.retire(plans: ["two"], registrations: [])
        shelf.choose(first.id)
        #expect(shelf.active === second && shelf.open == [second])
        shelf.reset()
        #expect(shelf.open.isEmpty && other.open.count == 1)
    }

    @Test func reopeningFromAVisibleReaderRevealsTheDiscussionEvenWithTheLibrarySelected() {
        let navigation = plan("one")
        let discussion = DiscussionFixture().reader()
        navigation.columns.appeared(UUID(), panel: .plan(discussion))
        navigation.visit(.library)
        #expect(navigation.focus == .library)
        discussion.browse(.drafts)
        #expect(navigation.focus == .discussion)
    }

    @Test func resolvedURLAndHomeReuseOnlyTheSameRegisteredPR() {
        let shelf = ReviewShelf()
        let source = UUID()
        let link = ReviewNavigation()
        link.open(.pull(PullID(repository: "Owner/App", number: 7), nil))
        shelf.resolved(link, id: PullID(repository: "Owner/App", number: 7), registration: source)
        link.columns.appeared(UUID(), panel: .plan(DiscussionFixture().reader()))
        link.visit(.library)
        shelf.show(link, exact: false)
        let listed = ReviewNavigation()
        listed.selection = .pull(PullID(repository: "owner/app", number: 7))
        listed.inboxRegistration = source
        shelf.show(listed, exact: false)
        #expect(shelf.active === link && shelf.active.focus == .discussion)
        let replaced = ReviewNavigation()
        replaced.selection = listed.selection
        replaced.inboxRegistration = UUID()
        shelf.show(replaced, exact: false)
        #expect(shelf.open.count == 2)
        shelf.retire(plans: [], registrations: [source])
        #expect(shelf.open == [link])
    }

    @Test func parkedURLCannotDuplicateAReviewOpenedBeforeTheFirstPageArrives() {
        let shelf = ReviewShelf()
        let id = PullID(repository: "owner/app", number: 715)
        let registration = UUID()
        let pending = shelf.active
        pending.open(.pull(id, nil))
        pending.visit(.library)
        let listed = ReviewNavigation()
        listed.selection = .pull(id)
        listed.inboxRegistration = registration
        listed.visit(.review)
        shelf.show(listed, exact: false)
        let discussion = DiscussionFixture().reader()
        listed.columns.appeared(UUID(), panel: .plan(discussion))
        #expect(shelf.open.count == 2)
        shelf.resolved(pending, id: id, registration: registration)
        #expect(shelf.open == [listed] && shelf.active === listed)
        #expect(listed.focus == .discussion && listed.path.isEmpty)
    }

    private func plan(_ id: String) -> ReviewNavigation {
        let branch = ReviewNavigation()
        branch.showListedPlan(id)
        return branch
    }
}

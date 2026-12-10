import Foundation
import MrReviewAPI
import MrReviewCore
@testable import MrReviewUI
import Testing

@MainActor struct InboxUITests {
    private func page(
        refreshing: Bool?,
        pending: Bool = false,
        issues: [String] = [],
    ) -> InboxPage {
        InboxPage(
            revision: "one",
            next: nil,
            rows: [],
            refreshed: .distantPast,
            issues: issues,
            emptySelection: false,
            baselinePending: pending,
            pendingDiscussions: pending ? [.init(repository: "example/Guides", number: 12)] : [],
            refreshing: refreshing,
        )
    }

    @Test func connectionAndRecoveryTakePriorityOverCachedRefresh() {
        let saved = page(refreshing: true)
        func status(_ connection: ReviewSession.Connection, _ page: InboxPage?) -> InboxStatus {
            InboxStatus(connection: connection, showingSaved: true, page: page, problems: [])
        }
        let offline = ReviewSession.Connection.interrupted(URLError(.notConnectedToInternet))
        #expect(status(offline, nil).phase == .interrupted)
        #expect(status(offline, saved).phase == .interrupted)
        #expect(!status(offline, saved).issues.isEmpty)
        #expect(status(.checking, nil).phase == .loading)
        #expect(status(.checking, saved).phase == .refreshing)
        let mismatch = ReviewClientError.differentBuild("new")
        #expect(status(.interrupted(mismatch), saved).phase == .updateRequired)
        let failed = InboxStatus(
            connection: .current,
            showingSaved: true,
            page: saved,
            problems: ["Retry"],
        )
        #expect(failed.phase == .incomplete)
    }

    @Test func onlyActiveWorkShowsRefreshingAndLegacyChecksStayQuiet() {
        func status(_ page: InboxPage) -> InboxStatus {
            InboxStatus(connection: .current, showingSaved: false, page: page, problems: [])
        }
        let checking = "example/Guides #12 · Checking discussion."
        let failure = "example/Guides #32 · Discussion refresh incomplete."
        let legacy = status(page(
            refreshing: nil,
            pending: true,
            issues: [checking, failure, failure],
        ))
        #expect(legacy.phase == .refreshing)
        #expect(legacy.issues == [failure])
        #expect(status(page(refreshing: true)).phase == .refreshing)
        let failed = status(page(refreshing: false, pending: true, issues: [failure]))
        #expect(failed.phase == .incomplete)
        #expect(failed.issues == [failure])
        #expect(status(page(refreshing: false)).phase == .checked)
        #expect(status(page(refreshing: nil)).phase == .checked)
    }

    @Test func preparingTitleRequiresOneMatchingAuthorizedListing() {
        let review = PullReaderTests().review
        let registration = review.repository.registration
        let summary = review.metadata.summary
        let listing = PullListing(repository: review.repository, pulls: [summary], issue: nil)
        func title(_ source: UUID?, _ allowed: Set<UUID>, _ rows: [PullListing]) -> String? {
            PullDetail.listedSummary(
                summary.id,
                registration: source,
                listings: rows,
                allowed: allowed,
            )?.title
        }
        #expect(title(nil, [registration], [listing]) == summary.title)
        #expect(title(registration, [registration], [listing]) == summary.title)
        #expect(title(UUID(), [registration], [listing]) == nil)
        #expect(title(nil, [], [listing]) == nil)
        #expect(title(nil, [registration], [listing, listing]) == nil)
        let denied = PullListing(
            repository: review.repository,
            pulls: [summary],
            issue: nil,
            denied: true,
        )
        #expect(title(nil, [registration], [denied]) == nil)
    }

    @Test func copiedBatchIdentifiesOnlySecondaryCheckouts() {
        let worktree = UUID()
        #expect(BatchPreview.handoff("Request", worktree: nil) == "Request")
        let copy = BatchPreview.handoff("Request", worktree: worktree)
        #expect(copy.contains(worktree.uuidString))
        #expect(copy.hasSuffix("\n\nRequest"))
    }

    @Test func groupsKeepParentOrderAndAllIndependentReasons() {
        let rows = Array(InboxExample.rows.reversed())
        let groups = InboxGroup.groups(rows, section: .ready, query: "")
        #expect(groups.count == 1)
        #expect(groups.first?.rows.map(\.id) == ["32", "33"])
        #expect(InboxGroup.groups(rows, section: .owner, query: "").count == 2)
        #expect(InboxGroup.groups(rows, section: .owner, query: "Receipt").first?.rows.first?
            .id == "reply")
    }

    @Test func snoozeRetainsTheVersionAndThePriorChoice() {
        let previous = UUID()
        let row = InboxRow(
            id: "item",
            version: "seen",
            section: .snoozed,
            source: "plan",
            title: "title",
            reason: "reply",
            target: .plan("plan"),
            choice: previous,
            due: .now,
        )
        let due = Date.now.addingTimeInterval(3600)
        let change = row.reminder(due)
        #expect(change.version == "seen")
        #expect(change.expected == previous)
        #expect(change.due == due)
        #expect(row.reminder(nil).due == nil)
    }

    @Test func reEnablingTheSameRepositoryDoesNotExposeOldActivity() {
        let id = PullID(repository: "example/Guides", number: 1)
        let registration = UUID()
        let target = InboxTarget.code(.init(id: id, registration: registration, question: UUID()))
        #expect(target.permitted([registration], plans: []))
        #expect(!target.permitted([UUID()], plans: []))
        #expect(!InboxTarget.batch("draft").permitted([registration], plans: ["other"]))
    }

    @Test func replyOpensExactMessageAndMissingMessageNeverSubstitutesAnother() throws {
        let example = CodeExample()
        let reader = PullReader(example.review, discussion: example.service)
        let code = try #require(reader.code)
        code.state = example.state([])
        func target(_ message: String) -> InboxCodeTarget {
            .init(
                id: example.scope.id,
                registration: example.review.repository.registration,
                threadID: example.thread.id,
                messageID: message,
            )
        }
        reader.revealInbox(target("missing"))
        #expect(code.operationIssue != nil)
        #expect(code.path.isEmpty)
        code.operationIssue = nil
        reader.revealInbox(target("first"))
        #expect(code.path == [.thread(example.thread.id)])
        #expect(code.messageFocus == "first")
        #expect(reader.target?.lines == example.anchor.lines)
    }

    @Test func sourceLossClosesInboxDetailsEvenWithoutAVisibleRow() {
        let window = ReviewNavigation()
        window.showOutbox("removed", association: nil)
        window.message = "diagnostic"
        window.settings = true
        window.retireInbox(plans: [], registrations: [])
        #expect(window.selection == nil)
        #expect(!window.openOutbox)
        #expect(window.message == nil)
        #expect(!window.settings)
    }

    @Test func sourceLossKeepsAuthorizedWindowsAndDropsOnlyRemovedDestinations() {
        let window = ReviewNavigation()
        let registration = UUID()
        let id = PullID(repository: "example/Guides", number: 2)
        window.selection = .pull(id)
        window.fromInbox = true
        window.inboxRegistration = registration
        window.path = [.pull(id), .plan(.init(reviewID: "removed", pageID: "first"))]
        let opening = window.opening
        window.retireInbox(plans: [], registrations: [registration])
        #expect(window.opening == opening)
        #expect(window.selection == .pull(id))
        #expect(window.path == [.pull(id)])
        window.retireInbox(plans: [], registrations: [UUID()])
        #expect(window.selection == nil)

        window.showOutbox("retained", association: nil)
        window.retireInbox(plans: ["retained"], registrations: [])
        #expect(window.selection == .plan("retained"))
    }

    @Test func reminderMenuAndSheetWaitForTheMatchingSave() throws {
        let model = InboxModel()
        let row = try #require(InboxExample.rows.first)
        #expect(!model.reminderBlocked(row, pending: []))
        model.saving = true
        #expect(model.reminderBlocked(row, pending: []))
        model.saving = false
        let queued = InboxRequest.save(row.reminder(.now))
        #expect(model.reminderBlocked(row, pending: [queued]))
        let another = try #require(InboxExample.rows.last)
        #expect(!model.reminderBlocked(another, pending: [queued]))
    }

    @Test func notificationTargetsOneSceneRegardlessOfObserverOrder() {
        let a = ReviewRecipient(id: "a", active: true, key: false)
        let b = ReviewRecipient(id: "b", active: true, key: true)
        let opening = ReviewRecipient(id: "opening", active: false, key: false)
        for windows in [[a, b, opening], [opening, b, a]] {
            #expect(ReviewRecipient.choose("a", among: windows) == "a")
            #expect(ReviewRecipient.choose("opening", among: windows) == nil)
            #expect(ReviewRecipient.choose(nil, among: windows) == "b")
            #expect(ReviewRecipient.choose("closed", among: windows) == "b")
        }
        let other = ReviewRecipient(id: "c", active: true, key: false)
        #expect(ReviewRecipient.choose(nil, among: [other, a]) == "a")
        #expect(ReviewRecipient.choose(nil, among: [opening]) == nil)
    }

    @Test func directLinksReplaceInboxIntentInTheirOwnWindow() {
        let first = ReviewNavigation(), second = ReviewNavigation()
        let id = PullID(repository: "example/Guides", number: 1)
        first.selection = .pull(id)
        first.inboxRegistration = UUID()
        first.resumeOnOpen = UUID()
        first.open(id.appURL)
        #expect(first.inboxRegistration == nil)
        #expect(first.resumeOnOpen == nil)
        #expect(second.selection == nil)
    }
}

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
        #expect(status(.current(.init()), saved).phase == .incomplete)
        #expect(status(.current(.init()), saved).needsAttention)
        let mismatch = ReviewClientError.differentBuild("new")
        #expect(status(.interrupted(mismatch), saved).phase == .updateRequired)
        let failed = InboxStatus(
            connection: .current(.init()),
            showingSaved: true,
            page: saved,
            problems: ["Retry"],
        )
        #expect(failed.phase == .incomplete)
    }

    @Test func onlyActiveWorkShowsRefreshingAndLegacyChecksStayQuiet() {
        func status(_ page: InboxPage) -> InboxStatus {
            InboxStatus(
                connection: .current(.init()),
                showingSaved: false,
                page: page,
                problems: [],
            )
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
        #expect(legacy.needsAttention)
        let active = status(page(refreshing: true, pending: true))
        #expect(active.phase == .refreshing)
        #expect(!active.needsAttention)
        #expect(status(page(refreshing: false, pending: true)).needsAttention)
        let failed = status(page(refreshing: false, pending: true, issues: [failure]))
        #expect(failed.phase == .incomplete)
        #expect(failed.issues == [failure])
        #expect(status(page(refreshing: false)).phase == .checked)
        #expect(status(page(refreshing: nil)).phase == .checked)
    }

    @Test func libraryUsesTheActiveListForOfflineFeedback() {
        let timeout = URLError(.timedOut)
        func context(
            _ tab: LibraryTab,
            rows: Bool,
            failure: any Error = URLError(.timedOut),
            listingFailure: (any Error)? = nil,
            connection: ReviewSession.Connection = .current(.init()),
        ) -> OfflineToast.Context? {
            tab.offlineContext(
                connection: connection,
                inboxFailure: failure,
                listingFailure: listingFailure,
                hasPlans: false,
                hasInboxRows: rows,
                listings: [],
            )
        }
        guard case .library? = context(.home, rows: true),
              case .emptyLibrary? = context(.home, rows: false),
              case .emptyLibrary? = context(.all, rows: true, listingFailure: timeout),
              case .emptyLibrary? = context(.all, rows: true, connection: .interrupted(timeout))
        else {
            Issue.record("Expected feedback for the active list")
            return
        }
        #expect(context(.all, rows: true) == nil)
        #expect(context(.home, rows: true, failure: ReviewClientError.invalidResponse) == nil)
        func status(_ issues: [String]) -> InboxStatus {
            InboxStatus(
                connection: .interrupted(timeout),
                showingSaved: true,
                page: nil,
                problems: issues,
                offlineNotice: true,
            )
        }
        #expect(!status([]).needsAttention)
        #expect(status(["Check this draft"]).issues == ["Check this draft"])
        #expect(status(["Check this draft"]).needsAttention)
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

    @Test func newReviewsUseCreationOrderAcrossRepositoriesAndKeepThreadSearch() throws {
        let discussion = InboxExample.discussion
        let known = try #require(discussion.last)
        let hydrated = InboxRow(
            id: known.id,
            version: known.version,
            section: .ready,
            source: known.source,
            title: known.title,
            reason: known.reason,
            remaining: known.remaining,
            target: known.target,
            newReviewCreatedAt: Date(timeIntervalSince1970: 50),
        )
        let draft = InboxRow(
            id: "draft-pr",
            version: "1",
            section: .activity,
            source: "example/Guides #2",
            title: "Illustrate the reader",
            reason: "Draft · Open to review files",
            target: .pull(.init(repository: "example/Guides", number: 2), registration: UUID()),
            newReviewCreatedAt: Date(timeIntervalSince1970: 70),
        )
        let rows = Array(discussion.dropLast()) + [hydrated, draft]
        for input in [rows, Array(rows.reversed())] {
            let sections = InboxGroup.sections(input, query: "")
            #expect(sections.newReviews.map(\.first.target) == [draft.target, hydrated.target])
            #expect(sections.groups.isEmpty)
            #expect(sections.hasRowsBeforeSearch)
            #expect(sections.newReviews.first?.summary == draft.reason)
            #expect(sections.newReviews.last?.summary == "3 open threads · 2 files left")
        }
        let searched = InboxGroup.sections(rows, query: "Receipt.swift")
        #expect(searched.newReviews.map(\.target) == [hydrated.target])
        #expect(searched.newReviews.first?.reasons.count == 4)

        let opened = InboxGroup.sections(rows, query: "") { _, _ in true }
        #expect(opened.newReviews.isEmpty)
        #expect(opened.groups[.owner]?.first?.entries.first?.target == hydrated.target)
        #expect(opened.groups[.ready] == nil)
        let untouched = InboxGroup.sections([draft], query: "No match")
        #expect(untouched.isEmpty && untouched.hasRowsBeforeSearch)
        let dismissed = InboxGroup.sections([draft], query: "") { _, _ in true }
        #expect(dismissed.isEmpty && !dismissed.hasRowsBeforeSearch)
    }

    @Test func openedStackMemberRejoinsReadyAndSnoozedPullStaysSnoozed() throws {
        let rows = InboxExample.rows(newPull: 33)
        let child = try #require(rows.first { $0.id == "33" })
        let before = InboxGroup.sections(rows, query: "")
        #expect(before.newReviews.map(\.target) == [child.target])
        #expect(before.groups[.ready]?.first?.entries.map(\.first.id) == ["32"])
        let after = InboxGroup.sections(rows, query: "") { _, _ in true }
        #expect(after.newReviews.isEmpty)
        #expect(after.groups[.ready]?.first?.entries.map(\.first.id) == ["32", "33"])

        let snoozed = InboxRow(
            id: child.id,
            version: child.version,
            section: .snoozed,
            source: child.source,
            title: child.title,
            reason: child.reason,
            target: child.target,
            due: .distantFuture,
        )
        let later = InboxGroup.sections([snoozed], query: "")
        #expect(later.newReviews.isEmpty)
        #expect(later.groups[.snoozed]?.first?.entries.first?.first == snoozed)
    }

    @Test func groupsKeepParentOrderAndAllIndependentReasons() {
        let rows = Array(InboxExample.rows().reversed())
        let groups = InboxGroup.sections(rows, query: "").groups[.ready] ?? []
        #expect(groups.count == 1)
        #expect(groups.first?.entries.map(\.first.id) == ["32", "33"])
        #expect(InboxGroup.sections(rows, query: "").groups[.owner]?.count == 2)
        #expect(InboxGroup.sections(rows, query: "Receipt").groups[.owner]?.first?.entries.first?
            .first
            .id == "reply")
    }

    @Test func aPullHasOneHomeDestinationAcrossSectionsAndSearchKeepsItsThreads() throws {
        let rows = InboxExample.discussion
        let ready = try #require(rows.last)
        let sections = InboxGroup.sections(rows.reversed(), query: "Receipt.swift")
        #expect(sections.groups.count == 1)
        let groups = try #require(sections.groups[.owner])
        #expect(groups.count == 1)
        let entry = try #require(groups.first?.entries.first)
        #expect(entry.target == ready.target)
        #expect(entry.needsDisclosure)
        #expect(entry.summary == "3 open threads · 2 files left")
        #expect(Set(entry.reasons) == Set(rows))
        #expect(entry.reasons
            .contains {
                $0.detail.title == "Receipt.swift:18" && $0.detail
                    .subtitle == "Can we reuse the saved receipt?"
            })
        let unfiltered = InboxGroup.sections(rows, query: "")
        #expect(unfiltered.groups[.ready] == nil)
        #expect(unfiltered.groups[.owner]?.first?.entries.first?.id == entry.id)
    }

    @Test func groupingPreservesDraftPullStatusAlongsideThreadAndFileCounts() throws {
        let rows = InboxExample.discussion
        let listing = try #require(rows.last)
        let draft = InboxRow(
            id: listing.id,
            version: listing.version,
            section: .ready,
            source: listing.source,
            title: listing.title,
            reason: "Draft · Files remaining",
            remaining: 1,
            target: listing.target,
        )
        let sections = try InboxGroup.sections([#require(rows.first), draft], query: "")
        let entry = try #require(sections.groups[.owner]?.first?.entries.first)
        #expect(entry.summary == "1 open thread · Draft PR · 1 file left")
        #expect(draft.detail.title == draft.reason)
    }

    @Test func evenOneThreadOpensTheReviewByTitleAndKeepsItsExactShortcut() throws {
        let thread = try #require(InboxExample.discussion.first)
        guard case let .code(code) = thread.target
        else { Issue.record("Expected a thread"); return }
        let sections = InboxGroup.sections([thread], query: "")
        let entry = try #require(sections.groups[.owner]?.first?.entries.first)
        #expect(entry.target == .pull(code.id, registration: code.registration))
        #expect(entry.reasons.first?.target == thread.target)
        #expect(entry.needsDisclosure)
    }

    @Test func sameTitleAndNumberCannotJoinDifferentRepositoriesOrRegistrations() {
        let a = UUID(), b = UUID()
        let rows = [("a/Books", a), ("b/Books", a), ("a/Books", b)].map { name, registration in
            InboxRow(
                id: name + registration.uuidString,
                version: "1",
                section: .ready,
                source: name,
                title: "Same",
                reason: "Ready",
                target: .pull(.init(repository: name, number: 2), registration: registration),
            )
        }
        #expect(InboxGroup.sections(rows, query: "").groups[.ready]?.count == 3)
    }

    @Test func savedWorkAndRemindersRetainTheirOwnVersionAndDeviceBookmark() throws {
        let rows = InboxExample.discussion
        let ready = try #require(rows.last)
        guard case let .pull(id, registration) = ready.target
        else { Issue.record("Expected a PR"); return }
        let pin = PullDestination(
            id: id,
            registration: registration,
            comparison: "older",
            fileID: "file",
            side: .old,
            lines: 3 ... 3,
        )
        let bookmark = ProgressBookmark(
            deviceID: "mac",
            deviceName: "Laptop",
            currentDevice: false,
            location: .pull(pin),
            target: .init(
                review: .pull(pin),
                fileID: "file",
                fingerprint: "a",
                generation: UUID(),
            ),
            sequence: 1,
            saved: .distantPast,
            restoredFileID: nil,
        )
        let resume = InboxRow(
            id: "resume",
            version: "1",
            section: .resume,
            source: "Laptop",
            title: "Continue",
            reason: "Continue reviewing",
            target: .bookmark(bookmark),
        )
        let saved = InboxRow(
            id: "draft",
            version: "1",
            section: .saved,
            source: id.repository,
            title: "Draft",
            reason: "Saved",
            target: .code(.init(
                id: id,
                registration: registration,
                draft: UUID(),
            )),
        )
        let reminder = InboxRow(
            id: "later",
            version: "v",
            section: .snoozed,
            source: ready.source,
            title: ready.title,
            reason: ready.reason,
            target: ready.target,
            choice: UUID(),
            due: .distantFuture,
        )
        let sections = InboxGroup.sections(
            rows.dropLast() + [saved, resume, reminder],
            query: "Laptop",
        )
        let entry = try #require(sections.groups[.owner]?.first?.entries.first)
        let alone = InboxGroup.sections([resume], query: "").groups[.resume]?.first?.entries.first
        #expect(alone?.target == resume.target)
        #expect(alone?.needsDisclosure == false)
        let active = InboxGroup.sections([saved, reminder], query: "")
        #expect(active.groups[.saved]?.first?.entries.first?.reasons.count == 2)
        #expect(active.groups[.snoozed] == nil)
        #expect(entry.reasons.contains(resume))
        #expect(entry.reasons.contains(saved))
        let change = try #require(entry.reasons.first { $0.id == reminder.id }).reminder(nil)
        #expect(change.rowID == reminder.id && change.version == reminder.version && change
            .expected == reminder.choice)
        #expect(sections.groups.count == 1)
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
        window.settings = SettingsNavigation(open: .savedText)
        window.retireInbox(plans: [], registrations: [])
        #expect(window.selection == nil)
        #expect(!window.openOutbox)
        #expect(window.message == nil)
        #expect(window.settings == nil)
    }

    @Test func sourceLossKeepsAuthorizedWindowsAndDropsOnlyRemovedDestinations() {
        let window = ReviewNavigation()
        let registration = UUID()
        let id = PullID(repository: "example/Guides", number: 2)
        window.selection = .pull(id)
        window.fromInbox = true
        window.inboxRegistration = registration
        let target = ReviewNavigation()
        target.selection = .pull(id)
        target.inboxRegistration = registration
        let pull = ReviewPush.target(target)
        window.path = [pull, .plan(.init(reviewID: "removed", pageID: "first"))]
        let opening = window.opening
        window.retireInbox(plans: [], registrations: [registration])
        #expect(window.opening == opening)
        #expect(window.selection == .pull(id))
        #expect(window.path == [pull])
        window.retireInbox(plans: [], registrations: [UUID()])
        #expect(window.selection == nil)

        window.showOutbox("retained", association: nil)
        window.retireInbox(plans: ["retained"], registrations: [])
        #expect(window.selection == .plan("retained"))
    }

    @Test func reminderMenuAndSheetWaitForTheMatchingSave() throws {
        let model = InboxModel()
        let row = try #require(InboxExample.rows().first)
        #expect(!model.reminderBlocked(row, pending: []))
        model.saving = true
        #expect(model.reminderBlocked(row, pending: []))
        model.saving = false
        let queued = InboxRequest.save(row.reminder(.now))
        #expect(model.reminderBlocked(row, pending: [queued]))
        let another = try #require(InboxExample.rows().last)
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

import Foundation
import MrReviewAPI
@testable import MrReviewCore
import Testing
import UserNotifications

private let empty = NoticeInventory(pending: [], delivered: [])
private let now = Date(timeIntervalSince1970: 1000)
private let later = Date(timeIntervalSince1970: 2000)
private let pull = PullID(repository: "private/project", number: 1)

func noticePage(_ rows: [InboxRow], waiting: [PullID] = []) -> InboxPage {
    InboxPage(
        revision: "one",
        next: nil,
        rows: rows,
        refreshed: now,
        issues: [],
        emptySelection: false,
        pendingDiscussions: waiting,
    )
}

func noticeRow(
    _ id: String,
    fire: Date? = nil,
    target: InboxTarget = .plan("secret"),
    stale: Bool = false,
) -> InboxRow {
    InboxRow(
        id: id,
        version: id,
        section: .owner,
        source: "private",
        title: "secret",
        reason: "reply",
        target: target,
        stale: stale,
        alert: InboxAlert(id: id, fire: fire),
    )
}

@Test func noticeBaselineIncludesLateDiscoveryWithoutSuppressingFreshPlanReplies() throws {
    var state = NoticeLedger(pairing: "grant")
    let initial = noticePage([noticeRow("old")], waiting: [pull])
    #expect(try state.changes(initial, inventory: empty, now: now).additions.isEmpty)
    let direct = noticeRow("imported", target: .code(.init(id: pull, registration: UUID())))
    let page = noticePage([noticeRow("old"), direct, noticeRow("new")])
    let changes = try state.changes(page, inventory: empty, now: now)
    let notice = try #require(changes.additions.first)
    #expect(changes.additions.count == 1)
    #expect(try state.candidate(notice.id, in: page, now: now).id == "new")
    state.submitted(notice)
    let bytes = try JSONEncoder().encode(state)
    #expect(!String(decoding: bytes, as: UTF8.self).contains("private"))
    state = try JSONDecoder().decode(NoticeLedger.self, from: bytes)
    #expect(try state.changes(page, inventory: empty, now: now).additions.isEmpty)
}

@Test func noticeExpiryCancellationAndRevocationCannotReplayOrOpenOldWork() throws {
    var state = NoticeLedger(pairing: "grant")
    let reminder = noticePage([noticeRow("due", fire: later)])
    let notice = try #require(state.changes(reminder, inventory: empty, now: now).additions.first)
    state.submitted(notice)
    #expect(throws: ReviewClientError.unavailable) {
        try state.candidate(notice.id, in: reminder, now: now)
    }
    #expect(try state.candidate(notice.id, in: reminder, now: later).id == "due")
    let pending = NoticeInventory(pending: [notice.id], delivered: [])
    #expect(try state.changes(reminder, inventory: pending, now: now).additions.isEmpty)
    #expect(try state.changes(reminder, inventory: empty, now: later).additions.isEmpty)
    #expect(try state.changes(noticePage([]), inventory: pending, now: later)
        .obsolete == [notice.id])
    #expect(throws: ReviewClientError.unavailable) {
        try NoticeLedger(pairing: "replacement").candidate(
            notice.id,
            in: reminder,
            now: later,
        )
    }
}

@Test func expiredDiscussionKeepsExistingAlertsForVerificationWithoutPostingNewOnes() throws {
    var state = NoticeLedger(pairing: "grant")
    let target = InboxTarget.code(.init(id: pull, registration: UUID(), threadID: "thread"))
    let reminder = noticeRow("due", fire: later, target: target)
    let active = noticePage([reminder])
    let notice = try #require(state.changes(active, inventory: empty, now: now).additions.first)
    state.submitted(notice)
    let stale = noticePage([
        noticeRow("due", fire: later, target: target, stale: true),
        noticeRow("other", target: target, stale: true),
    ])
    let pending = NoticeInventory(pending: [notice.id], delivered: [])
    let changes = try state.changes(stale, inventory: pending, now: now)
    #expect(changes.additions.isEmpty && changes.obsolete.isEmpty)
    let delivered = NoticeInventory(pending: [], delivered: [notice.id])
    #expect(try state.changes(stale, inventory: delivered, now: later).obsolete.isEmpty)
    #expect(try state.candidate(notice.id, in: stale, now: later).stale)
    #expect(try state.changes(active, inventory: empty, now: later).additions.isEmpty)
}

@MainActor @Test func noticeRequestsContainOnlyGenericTextAndAnAbsoluteDeadline() throws {
    let request = AppleNotices.request(.init(id: "opaque", due: later))
    #expect(request.identifier == "opaque")
    #expect(request.content.userInfo.isEmpty)
    #expect(request.content.title == "Mr Review")
    #expect(!request.content.body.contains("private"))
    let trigger = try #require(request.trigger as? UNCalendarNotificationTrigger)
    #expect(trigger.dateComponents.date == later)
}

@MainActor final class FakeNoticeCenter: NoticeCenter {
    var allowed = false
    var scheduled = [LocalNotice]()
    func authorized(request _: Bool) async throws -> Bool {
        allowed
    }

    func inventory() async -> NoticeInventory {
        .init(
            pending: Set(scheduled.map(\.id)),
            delivered: [],
        )
    }

    func schedule(_ notice: LocalNotice) async throws {
        scheduled.append(notice)
    }

    func remove(_ ids: Set<String>) {
        scheduled.removeAll { ids.contains($0.id) }
    }

    func clear() {
        scheduled.removeAll()
    }
}

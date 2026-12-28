import Foundation
import MrReviewAPI
import OSLog

extension ReviewSession {
    public static func installAlertDelivery() {
        ReviewNotices.apple.install()
    }

    public func enableNotifications(_ enabled: Bool) async throws {
        guard let notices else { throw ReviewClientError.unavailable }
        try await notices.enable(enabled, session: self)
    }

    func reconcileAlerts(_ page: InboxPage, epoch: UUID) async {
        guard generation == epoch, page.next == nil else { return }
        await notices?.reconcile(page, session: self)
    }

    /// Withdraw even generic pending and delivered alerts immediately when
    /// part of the library disappears before the next complete inbox arrives.
    func invalidateAlerts() {
        notices?.invalidate(session: self)
    }
}

public struct InboxDelivery: Equatable, Sendable {
    public let target: InboxTarget
    public let sceneID: String?
    let id = UUID()
}

@MainActor final class ReviewNotices {
    static let apple = AppleNotices()
    static let live = ReviewNotices(
        center: apple,
        defaults: .standard,
        read: { try await $0.freshInbox() },
    )
    private static let key = "MrReview.localNotifications"
    private static let log = Logger(subsystem: "com.stuff.mrreview", category: "notifications")
    private let center: any NoticeCenter
    private let defaults: UserDefaults
    private let read: @MainActor (ReviewSession) async throws -> InboxPage
    private weak var session: ReviewSession?
    private var ledger: NoticeLedger?
    private var pendingTap: (id: String, sceneID: String?)?
    private var version = UUID()
    private var latestTap = UUID()
    private var tail: Task<Void, Never>?

    init(
        center: any NoticeCenter,
        defaults: UserDefaults,
        read: @escaping @MainActor (ReviewSession) async throws -> InboxPage,
    ) {
        self.center = center
        self.defaults = defaults
        self.read = read
    }

    func attach(_ owner: ReviewSession) {
        session = owner
        owner.notices = self
        // No preference means opt out. A corrupt or mismatched preference
        // cannot authorize a fresh pairing to open an old device notification.
        guard let scope = owner.grant?.scope, let data = defaults.data(forKey: Self.key) else {
            reset()
            return
        }
        do {
            let saved = try JSONDecoder().decode(NoticeLedger.self, from: data)
            guard saved.matches(scope) else { reset(); return }
            ledger = saved
            owner.notificationsEnabled = true
            if let pendingTap {
                open(pendingTap.id, sceneID: pendingTap.sceneID)
            }
        } catch {
            reset()
            report(error, "Turn on notifications again for this device.")
        }
    }

    private func report(_ error: any Error, _ message: String) {
        Self.log.warning("Could not update a local notification.")
        session?.notificationFailure = error
        session?.notificationIssue = message
    }

    private func save(_ next: NoticeLedger) throws {
        try defaults.set(JSONEncoder().encode(next), forKey: Self.key)
        ledger = next
    }

    func reset() {
        version = UUID()
        latestTap = UUID()
        pendingTap = nil
        ledger = nil
        session?.inboxTarget = nil
        session?.notificationsEnabled = false
        defaults.removeObject(forKey: Self.key)
        center.clear()
    }

    func retire(_ owner: ReviewSession) {
        guard session === owner else { return }
        reset()
        session = nil
    }

    func invalidate(session owner: ReviewSession) {
        guard session === owner else { return }
        owner.inboxTarget = nil
        version = UUID()
        latestTap = UUID()
        center.clear()
        guard var next = ledger else { return }
        next.invalidate()
        do { try save(next) }
        catch { report(error, "Refresh the inbox to check reminders again.") }
    }

    func enable(_ enabled: Bool, session owner: ReviewSession) async throws {
        guard session === owner,
              let scope = owner.grant?.scope else { throw ReviewClientError.unavailable }
        owner.notificationIssue = nil
        owner.notificationFailure = nil
        guard enabled else { reset(); return }
        let expected = version
        let allowed = try await center.authorized(request: true)
        guard version == expected, session === owner else { throw ReviewClientError.superseded }
        guard allowed else {
            reset()
            report(
                ReviewClientError.unavailable,
                "Allow notifications for Mr Review in Settings, then turn them on here.",
            )
            throw ReviewClientError.unavailable
        }
        if ledger == nil {
            try save(NoticeLedger(pairing: scope))
        }
        owner.notificationsEnabled = true
        refresh()
    }

    func foreground(_ owner: ReviewSession) {
        guard session === owner, ledger != nil else { return }
        let expected = version
        Task {
            do {
                let allowed = try await center.authorized(request: false)
                guard version == expected else { return }
                if !allowed {
                    reset()
                }
            } catch {
                guard version == expected else { return }
                report(error, "Check notification access in Settings.")
            }
        }
    }

    func refresh() {
        guard let owner = session, ledger != nil else { return }
        Task {
            do { _ = try await read(owner) }
            catch {
                Self.log.debug("Local alerts will refresh after the next successful inbox read.")
            }
        }
    }

    func open(_ id: String, sceneID: String? = nil) {
        guard let owner = session else { pendingTap = (id, sceneID); return }
        pendingTap = nil
        guard let ledger, owner.notificationsEnabled else { return }
        let request = UUID()
        latestTap = request
        let epoch = owner.generation
        owner.inboxTarget = nil
        Task {
            do {
                let page = try await read(owner)
                guard latestTap == request, owner.generation == epoch,
                      owner.notificationsEnabled else { return }
                let local = try ledger.candidate(id, in: page, now: Date())
                guard let alert = local.alert else { throw ReviewClientError.unavailable }
                let bytes = try await owner.pullBytes(.verifyAlert(alert.id), registration: nil)
                let current = try JSONDecoder().decode(InboxRow.self, from: bytes)
                guard latestTap == request, owner.generation == epoch,
                      owner.notificationsEnabled else { return }
                guard !current.stale, current.id == local.id, current.version == local.version,
                      current.alert == alert else { throw ReviewClientError.unavailable }
                owner.inboxTarget = InboxDelivery(target: current.target, sceneID: sceneID)
            } catch {
                guard latestTap == request, owner.generation == epoch else { return }
                report(error, "This alert could not be verified. Reconnect and check your inbox.")
            }
        }
    }

    func reconcile(_ page: InboxPage, session owner: ReviewSession) async {
        guard session === owner, ledger != nil else { return }
        // One writer serializes system submissions across windows. Reset can
        // still clear immediately and invalidate an add awaiting an OS reply.
        let expected = version
        let previous = tail
        let task = Task {
            await previous?.value
            guard expected == version else { return }
            await update(page, expected: expected)
        }
        tail = task
        await task.value
    }

    private func update(_ page: InboxPage, expected: UUID) async {
        do {
            let allowed = try await center.authorized(request: false)
            guard version == expected else { return }
            guard allowed else { reset(); return }
            let inventory = await center.inventory()
            guard version == expected, var next = ledger else { return }
            let changes = try next.changes(page, inventory: inventory, now: Date())
            center.remove(changes.obsolete)
            try save(next)
            if changes.overflow {
                session?.notificationIssue = "Some alerts must wait for space on this device. Open Mr Review to refresh them."
            }
            for notice in changes.additions {
                do { try await center.schedule(notice) }
                catch {
                    guard version == expected else { return }
                    report(
                        error,
                        "Some notifications could not be scheduled. Mr Review will retry on refresh.",
                    )
                    continue
                }
                guard version == expected else { center.remove([notice.id]); return }
                next.submitted(notice)
                try save(next)
            }
        } catch {
            guard version == expected else { return }
            report(error, "Notifications could not be refreshed. Check the inbox.")
        }
    }
}

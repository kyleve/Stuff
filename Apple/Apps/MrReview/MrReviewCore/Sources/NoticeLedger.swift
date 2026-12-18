import CryptoKit
import Foundation
import MrReviewAPI

struct LocalNotice: Hashable, Sendable {
    let id: String
    let due: Date?
}

struct NoticeInventory: Sendable {
    let pending: Set<String>
    let delivered: Set<String>
}

/// Only hashed identifiers and deadlines live here. The paired service remains
/// the only authority for the destination, including after a cold launch.
struct NoticeLedger: Codable {
    let scope: String
    private var started = false
    private var awaiting = Set<String>()
    private var handled = Set<String>()
    private var scheduled = [String: Date]()

    init(pairing: String) {
        scope = Self.digest(pairing)
    }

    private static func digest(_ value: String) -> String {
        SHA256.hash(data: Data(value.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    private static func source(_ id: PullID) -> String {
        digest(id.url.absoluteString)
    }

    func matches(_ pairing: String) -> Bool {
        scope == Self.digest(pairing)
    }

    func identifier(_ alert: InboxAlert) -> String {
        "mrreview." + Self.digest(scope + alert.id)
    }

    /// Only the service can verify this candidate. Its GitHub cache can
    /// expire between delivery and a tap even when the reply is unchanged.
    func candidate(_ id: String, in page: InboxPage, now: Date) throws -> InboxRow {
        guard page.next == nil else { throw ReviewClientError.unavailable }
        let rows = page.rows.filter { row in
            guard let alert = row.alert,
                  alert.fire.map({ $0 <= now }) ?? true else { return false }
            return identifier(alert) == id
        }
        guard rows.count == 1, let row = rows.first else { throw ReviewClientError.unavailable }
        return row
    }

    mutating func invalidate() {
        scheduled.removeAll()
    }

    mutating func submitted(_ notice: LocalNotice) {
        if let due = notice.due {
            scheduled[notice.id] = due
        } else {
            handled.insert(notice.id)
        }
    }

    struct Changes {
        let obsolete: Set<String>
        let additions: [LocalNotice]
        let overflow: Bool
    }

    mutating func changes(
        _ page: InboxPage,
        inventory: NoticeInventory,
        now: Date,
    ) throws -> Changes {
        guard page.next == nil else { throw ReviewClientError.invalidResponse }
        let waiting = Set(page.pendingDiscussions.map(Self.source))
        let existing = inventory.pending.union(inventory.delivered)
        var active = Set<String>()
        var additions = [LocalNotice]()
        for row in page.rows {
            guard let alert = row.alert else { continue }
            let id = identifier(alert)
            guard active.insert(id).inserted else { throw ReviewClientError.invalidResponse }
            let future = alert.fire.map { $0 > now } ?? false
            // A discussion can arrive several refreshes after the first catalog.
            // Suppress its imported history without muting another PR or a plan.
            let importing: Bool = if case let .code(target) = row.target,
                                     target.question == nil, target.submission == nil,
                                     target.action == nil
            {
                awaiting.contains(Self.source(target.id))
            } else {
                false
            }
            if inventory.delivered.contains(id) || (!future && !started) ||
                (alert.fire == nil && importing)
            {
                handled.insert(id)
            }
            if let due = scheduled[id], due <= now, !inventory.pending.contains(id) {
                // A delivered reminder can already have been dismissed. Do not
                // post a second one just because the system tray is now empty.
                handled.insert(id)
            }
            guard !handled.contains(id) else { continue }
            // Keep an existing reminder through a temporary refresh failure.
            // Wait for confirmation before adding any new notification.
            guard !row.stale || inventory.pending.contains(id) else { continue }
            if inventory.pending.contains(id) {
                if let due = alert.fire {
                    scheduled[id] = due
                }
            }
            additions.append(LocalNotice(id: id, due: future ? alert.fire : nil))
        }
        awaiting = started ? awaiting.intersection(waiting) : waiting
        started = true
        // Prefer immediate alerts and the nearest deadlines even when older,
        // farther reminders already fill the platform's pending queue.
        let pendingHandled = inventory.pending.intersection(active).intersection(handled)
        let capacity = max(0, 60 - pendingHandled.count)
        additions.sort { ($0.due ?? .distantPast, $0.id) < ($1.due ?? .distantPast, $1.id) }
        let selected = additions.prefix(capacity)
        let retained = Set(selected.map(\.id)).union(pendingHandled)
        scheduled = scheduled
            .filter { retained.contains($0.key) && inventory.pending.contains($0.key) }
        return Changes(
            obsolete: existing.subtracting(active).union(inventory.pending.subtracting(retained)),
            additions: selected.filter { !inventory.pending.contains($0.id) },
            overflow: additions.count > capacity,
        )
    }
}

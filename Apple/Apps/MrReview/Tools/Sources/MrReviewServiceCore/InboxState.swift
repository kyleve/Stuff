import Foundation
import MrReviewAPI

func inboxDigest(_ value: some Encodable) throws -> String {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys]
    return try digest(encoder.encode(value))
}

struct InboxAssignment: Codable, Hashable, Sendable {
    let reviewID: String
    let assignment: String
}

struct InboxChoices: Codable, Equatable, Sendable {
    private var choices = [String: InboxChange]()
    private var receipts = [UUID: String]()
    var copied = Set<InboxAssignment>()

    /// The same operation can arrive after the work cleared or after a
    /// cancellation. Never reinstall its old choice during a receipt replay.
    func replay(_ request: InboxRequest) throws -> Bool {
        let id: UUID
        switch request {
            case .read, .opened: return false
            case let .save(value): id = value.id
            case let .copied(value): id = value.id
        }
        guard let existing = receipts[id] else { return false }
        guard try inboxDigest(request) == existing else { throw Access.stale }
        return true
    }

    func hasReminder(for rowID: String, generation: UUID?) -> Bool {
        guard let choice = choices[rowID] else { return false }
        return choice.version == generation?.uuidString && choice.due != nil
    }

    mutating func save(_ value: InboxChange, rows: [InboxFact]) throws {
        if try replay(.save(value)) {
            return
        }
        guard let row = rows.first(where: { $0.id == value.rowID }),
              row.version == value.version,!row.stale,
              row.section != .activity || row.newReviewCreatedAt != nil,
              choices[value.rowID]?.id == value.expected,
              value.due?.timeIntervalSinceReferenceDate.isFinite != false
        else { throw Access.stale }
        choices[value.rowID] = value
        receipts[value.id] = try inboxDigest(InboxRequest.save(value))
    }

    mutating func record(_ value: InboxCopy, assignments: [InboxAssignment]) throws {
        if try replay(.copied(value)) {
            return
        }
        copied.formUnion(assignments)
        receipts[value.id] = try inboxDigest(InboxRequest.copied(value))
    }

    func render(_ fact: InboxFact, now: Date) throws -> InboxRow {
        let choice = choices[fact.id]
        let due = choice?.version == fact.version ? choice?.due : nil
        let snoozed = due.map { $0 > now } ?? false
        let alert: InboxAlert? = if let due, let choice {
            // Keep the same opaque ID after expiry so a local notification
            // that already fired can still open the checked reason.
            try InboxAlert(
                id: inboxDigest([fact.id, fact.version, choice.id.uuidString]),
                fire: due,
            )
        } else if let signal = fact.signal {
            try InboxAlert(id: inboxDigest([fact.id, signal]), fire: nil)
        } else {
            nil
        }
        return InboxRow(
            id: fact.id,
            version: fact.version,
            section: snoozed ? .snoozed : fact.section,
            source: fact.source,
            title: fact.title,
            reason: fact.reason,
            remaining: fact.remaining,
            stackID: fact.stackID,
            stackPosition: fact.position,
            target: fact.target,
            stale: fact.stale,
            choice: choice?.id,
            due: due,
            alert: alert,
            newReviewCreatedAt: snoozed ? nil : fact.newReviewCreatedAt,
        )
    }
}

/// One outstanding reason or explicit shortcut. Its stable identity survives
/// an edit. Its version changes only with the underlying work, so an unrelated
/// push cannot wake a snoozed plan decision or trigger a reply alert.
struct InboxFact: Codable, Equatable, Sendable {
    let id: String
    var version: String
    var section: InboxSection
    let source: String
    let title: String
    let reason: String
    let target: InboxTarget
    let remaining: Int?
    let stackID: String?
    let position: Int?
    var newReviewCreatedAt: Date?
    var signal: String?
    var stale: Bool

    init(
        key: [String],
        version: String,
        section: InboxSection,
        source: String,
        title: String,
        reason: String,
        target: InboxTarget,
        remaining: Int? = nil,
        stackID: String? = nil,
        position: Int? = nil,
        alert: Bool = false,
        signal: String? = nil,
        stale: Bool = false,
    ) throws {
        id = try inboxDigest(key)
        self.version = version
        self.section = section
        self.source = source
        self.title = title
        self.reason = reason
        self.target = target
        self.remaining = remaining
        self.stackID = stackID
        self.position = position
        self.signal = signal ?? (alert ? version : nil)
        self.stale = stale
    }
}

struct InboxState: Codable, Equatable {
    var choices = InboxChoices()
    var listings = [UUID: InboxListing]()
    var details = [String: InboxDetail]()
    var plans = [String: InboxPlanCache]()
    var activity = [String: InboxActivity]()
    var knownReviews: [UUID: KnownPullReviews]?

    func newReviewDate(for number: Int, registration: UUID) -> Date? {
        guard let known = knownReviews?[registration], known.seeded, !known.numbers.contains(number)
        else { return nil }
        return listings[registration]?.creationDates?[number]
    }

    mutating func acknowledge(_ open: InboxOpen) -> Bool {
        var registrations = knownReviews ?? [:]
        guard registrations[open.registration, default: KnownPullReviews()].numbers
            .insert(open.pull.number).inserted else { return false }
        knownReviews = registrations
        return true
    }
}

struct KnownPullReviews: Codable, Equatable {
    var seeded = false
    /// PR numbers are stable through pushes, rebases, closure and reopening within one
    /// registration.
    var numbers = Set<Int>()
}

struct InboxListing: Codable, Equatable {
    let pulls: [PullSummary]
    let checked: Date
    var creationDates: [Int: Date]?
}

struct InboxDetail: Codable, Equatable {
    var summary: PullSummary?
    var feedback: CodeFeedback?
    var membershipChecked: Date?

    var stack: [PullSummary] = []
    var stackIssue: String?
    var checked: Date?
    var failed: Date?
    var inaccessible = false
}

struct InboxPlanCache: Codable, Equatable, Sendable {
    let facts: [InboxFact]
    let checked: Date
}

struct InboxRemote: Codable, Equatable {
    let registration: UUID
    let id: PullID
    let inventory: Bool
}

struct InboxActivity: Codable, Equatable {
    let version: String
    let observed: Date
    let generation: UUID
    let remote: InboxRemote?
    var catalogOnly: Bool?
}

struct InboxProjection {
    var facts = [InboxFact]()
    var issues = [String]()
    var emptySelection = true
    var baselinePending = false
    var refreshing = false
    var pendingDiscussions = [PullID]()

    /// Group only Ready rows. Recent activity ranks groups, while verified
    /// parent order ranks members. Paging never changes a source coordinate.
    mutating func ordered(activity: inout [String: InboxActivity], now: Date) throws {
        var next = [String: InboxActivity]()
        var recent = [String: Date]()
        var labels = [String: String]()
        for index in facts.indices {
            let fact = facts[index]
            guard next[fact.id] == nil else { throw Access.stale }
            var record: InboxActivity
            if let previous = activity[fact.id], previous.version == fact.version {
                record = previous
            } else {
                // If the same reason disappears and returns, a stale reminder
                // from its earlier lifetime must never hide it again.
                let remote: InboxRemote? = switch fact.target {
                    case let .pull(id, registration): .init(
                            registration: registration,
                            id: id,
                            inventory: true,
                        )
                    case let .code(target): .init(
                            registration: target.registration,
                            id: target.id,
                            inventory: false,
                        )
                    case .plan, .passage, .batch, .draft, .bookmark: nil
                }
                record = InboxActivity(
                    version: fact.version,
                    observed: now,
                    generation: UUID(),
                    remote: remote,
                )
            }
            // Tracking an unhydrated New row must not make it eligible for legacy Ready
            // on the following read. Keep its generation when the discussion arrives.
            record.catalogOnly = fact.section == .activity && fact
                .newReviewCreatedAt != nil ? true : nil
            next[fact.id] = record
            facts[index].version = record.generation.uuidString
            if fact.signal == fact.version {
                facts[index].signal = record.generation.uuidString
            }
            let group = fact.stackID ?? fact.id
            recent[group] = max(recent[group] ?? .distantPast, record.observed)
            labels[group] = min(labels[group] ?? fact.source, fact.source)
        }
        activity = next
        facts.sort { left, right in
            let a = left.stackID ?? left.id, b = right.stackID ?? right.id
            if a == b {
                return (left.position ?? 0, left.id) < (right.position ?? 0, right.id)
            }
            let first = recent[a] ?? .distantPast, second = recent[b] ?? .distantPast
            if first != second {
                return first > second
            }
            return (labels[a] ?? "", a) < (labels[b] ?? "", b)
        }
    }

    func page(choices: InboxChoices, after: String?, now: Date) throws -> InboxPage {
        let rows = try facts.map { try choices.render($0, now: now) }
        let problems = Array(Set(issues)).sorted()
        let identity = try inboxDigest([
            inboxDigest(rows),
            inboxDigest(problems),
            String(emptySelection),
            String(baselinePending),
            String(refreshing),
            inboxDigest(pendingDiscussions),
        ])
        let start: Int
        if let after {
            let fields = after.split(separator: "/", omittingEmptySubsequences: false)
            guard fields.count == 2, fields[0] == identity, let offset = Int(fields[1]),
                  offset > 0, offset < rows.count else { throw Access.stale }
            start = offset
        } else {
            start = 0
        }
        let end = min(start + 64, rows.count)
        return InboxPage(
            revision: identity,
            next: end == rows.count ? nil : "\(identity)/\(end)",
            rows: Array(rows[start ..< end]),
            refreshed: now,
            issues: problems,
            emptySelection: emptySelection,
            baselinePending: baselinePending,
            pendingDiscussions: pendingDiscussions,
            refreshing: refreshing,
            supportsOpenReceipts: true,
        )
    }
}

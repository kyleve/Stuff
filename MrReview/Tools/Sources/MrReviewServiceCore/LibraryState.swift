import Foundation
import MrReviewAPI
import MrReviewServiceStorage
import SwiftData

extension ReviewSummary {
    /// A heading or diagnostic can span a whole page. Cap display text before
    /// retaining it in the inventory history. Even six-byte JSON escapes then
    /// fit comfortably in a 64-entry sync page. Full text stays in the review.
    var inventoryEntry: ReviewSummary {
        func preview(_ value: String) -> String {
            let limit = 2048
            guard value.utf8.count > limit else { return value }
            let suffix = "…"
            var bytes = value.utf8.prefix(limit - suffix.utf8.count)
            // A grapheme can itself be arbitrarily large. Stop at a complete
            // UTF-8 scalar even when a combining sequence crosses the limit.
            while value.utf8[bytes.endIndex] & 0xC0 == 0x80 {
                bytes.removeLast()
            }
            return String(decoding: bytes, as: UTF8.self) + suffix
        }
        return ReviewSummary(
            id: id,
            title: preview(title),
            worktree: worktree,
            series: series,
            digest: digest,
            issue: issue.map(preview),
            historyDigest: historyDigest,
            historyIssue: historyIssue.map(preview),
            discussionDigest: discussionDigest,
            guidanceDigest: guidanceDigest,
            draftsDigest: draftsDigest,
            discussionIssue: discussionIssue.map(preview),
            seriesIdentity: seriesIdentity,
            answersDigest: answersDigest,
            clearanceDigest: clearanceDigest,
            paused: paused,
        )
    }
}

struct Registration: Codable, Equatable {
    let identity: String
    let id: String
}

struct Inventory: Codable, Equatable {
    let cursor: String
    let reviews: [ReviewSummary]
}

struct DeviceGrant: Codable, Equatable {
    let id: String
    let tokenHash: String
    let deviceName: String
    let pairedAt: Date
}

/// Every paired device sees the same plans, drafts and answers. Keep one
/// cursor history and check the requesting device before serving any page.
struct InventoryHistory: Codable, Equatable {
    private(set) var history: [Inventory] = []

    mutating func observe(
        _ summaries: [ReviewSummary],
        drafts: [String: PrivateDrafts] = [:],
        answers: [String: String] = [:],
    ) {
        let reviews = summaries.map { summary in
            ReviewSummary(
                id: summary.id,
                title: summary.title,
                worktree: summary.worktree,
                series: summary.series,
                digest: summary.digest,
                issue: summary.issue,
                historyDigest: summary.historyDigest,
                historyIssue: summary.historyIssue,
                discussionDigest: summary.discussionDigest,
                guidanceDigest: summary.guidanceDigest,
                draftsDigest: drafts[summary.id]?.fingerprint,
                discussionIssue: summary.discussionIssue,
                seriesIdentity: summary.seriesIdentity,
                answersDigest: answers[summary.id],
                clearanceDigest: summary.clearanceDigest,
                paused: summary.paused,
            )
        }
        guard history.last?.reviews != reviews else { return }
        history.append(Inventory(cursor: UUID().uuidString, reviews: reviews))
        history.removeFirst(max(0, history.count - 16))
    }

    /// Continuations name both endpoints. If either is gone, restart from
    /// the current inventory.
    func changes(since: String?) throws -> ReviewChanges {
        guard let current = history.last else { throw Access.unavailable }
        let parts = (since ?? "").components(separatedBy: ".")
        let continuing = parts.count == 3 && parts[1] == current.cursor
        let base = history.first { $0.cursor == parts[0] }
        let old = Dictionary(uniqueKeysWithValues: (base?.reviews ?? []).map { ($0.id, $0) })
        let updates = current.reviews.filter { old[$0.id] != $0 }
        let present = Set(current.reviews.map(\.id))
        let removed = old.keys.filter { !present.contains($0) }.sorted()
        let total = updates.count + removed.count
        let offset = continuing ? Int(parts[2]) ?? -1 : 0
        if (parts.count != 1 && !continuing) || offset < 0 || offset > total ||
            (continuing && parts[0] != "-" && base == nil)
        {
            return try changes(since: nil)
        }
        let end = min(total, offset + 64)
        let split = updates.count
        let cursor = end == total ? current.cursor : "\(base?.cursor ?? "-").\(current.cursor).\(end)"
        return ReviewChanges(
            reviews: Array(updates[min(offset, split) ..< min(end, split)]),
            removed: Array(removed[max(0, offset - split) ..< max(0, end - split)]),
            cursor: cursor,
            reset: offset == 0 && base == nil,
            more: end < total,
        )
    }
}

struct LibraryState: Codable, Equatable {
    var worktrees: [RegisteredWorktree]?
    var progress: ProgressLedger?
    var code: [String: CodeJournal]?
    var inbox: InboxState?
    var proposals: Set<ProposalEvidence>?
    let checkout: String
    var port: Int
    var pulls: PullCatalog?
    var ruleVersion: UUID?
    var ruleOverrides: [RuleScope: RuleOverrides]?
    var registrations: [String: Registration] = [:]
    var inventory = InventoryHistory()
    var grants: [DeviceGrant] = []
    /// Another checkout at the same hostname can reject a valid credential.
    /// Only a deliberate revocation lets the app discard private offline work.
    var revokedTokenHashes: Set<String> = []
    /// Retain drafts for retired registrations. Only the local operator can
    /// recover those, even if a new plan takes the same path.
    var drafts: [String: PrivateDrafts] = [:]
    var answers: [String: AnswerLedger] = [:]
}

enum Access: Error {
    case denied
    case unauthorized
    case revoked
    case missing
    case stale
    case unavailable
    case invalid
    case unsupported
}

/// All SwiftData values stay on the service executor. Failed saves leave the
/// in-memory authority and subscriptions at the previously committed snapshot.
final class Checkpoints {
    private let context: ModelContext
    private let checkpoint: ServiceCheckpoint
    private let persist: (ModelContext) throws -> Void
    private(set) var current: LibraryState

    init(
        url: URL,
        checkout: String,
        initialPort: Int?,
        persist: @escaping (ModelContext) throws -> Void = { try $0.save() },
    ) throws {
        self.persist = persist
        let container = try ServiceStorage.makeContainer(url: url)
        context = ModelContext(container)
        context.autosaveEnabled = false
        let rows = try context.fetch(FetchDescriptor<ServiceCheckpoint>())
        guard rows.count <= 1 else { throw HostProblem("The private registration is ambiguous.") }
        if let row = rows.first {
            current = try JSONDecoder().decode(LibraryState.self, from: row.state)
            guard current.checkout == checkout else {
                throw HostProblem(
                    "Checkout or branch changed. Restore it or explicitly reset the old registration before serving this one.",
                )
            }
            checkpoint = row
        } else {
            guard initialPort != nil
            else { throw HostProblem("Start the service before using its registration.") }
            // Port zero marks an installation that has never completed binding.
            current = LibraryState(checkout: checkout, port: 0)
            checkpoint = try ServiceCheckpoint(
                state: JSONEncoder().encode(current),
                registrationCount: 0,
                grantCount: 0,
            )
            context.insert(checkpoint)
            try persist(context)
        }
    }

    /// Recovery must work after a branch switch or retirement of the last
    /// registration. The caller holds the exclusive installation lock.
    static func pending(at url: URL, holding _: Ownership) throws -> [String: [ReviewDraft]] {
        guard FileManager.default.fileExists(atPath: url.path) else { return [:] }
        try Installation.secureDirectory(url.deletingLastPathComponent())
        let container = try ServiceStorage.makeContainer(url: url)
        let rows = try ModelContext(container).fetch(FetchDescriptor<ServiceCheckpoint>())
        guard rows.count == 1, let row = rows.first else { throw Access.unavailable }
        let snapshot = try JSONDecoder().decode(LibraryState.self, from: row.state)
        return snapshot.drafts.mapValues(\.drafts).filter { !$0.value.isEmpty }
    }

    func save(_ state: LibraryState) throws {
        guard state != current else { return }
        checkpoint.state = try JSONEncoder().encode(state)
        checkpoint.registrationCount = state.registrations.count
        checkpoint.grantCount = state.grants.count
        do {
            try persist(context)
            current = state
        } catch {
            context.rollback()
            throw error
        }
    }
}

import Foundation
import MrReviewAPI

extension ReviewSummary {
    static func inventoryPreview(_ value: String, maxBytes: Int) -> String {
        guard value.utf8.count > maxBytes else { return value }
        let suffix = "…"
        var bytes = value.utf8.prefix(maxBytes - suffix.utf8.count)
        // A grapheme can itself be arbitrarily large. Stop at a complete
        // UTF-8 scalar even when a combining sequence crosses the limit.
        while value.utf8[bytes.endIndex] & 0xC0 == 0x80 {
            bytes.removeLast()
        }
        return String(decoding: bytes, as: UTF8.self) + suffix
    }

    /// A heading or diagnostic can span a whole page. Cap display text before
    /// retaining it in the inventory history. Even six-byte JSON escapes then
    /// fit comfortably in a 64-entry sync page. Full text stays in the review.
    var inventoryEntry: ReviewSummary {
        func preview(_ value: String) -> String {
            Self.inventoryPreview(value, maxBytes: 2048)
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
            details: details,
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
    var device = UUID()
    var previous: UUID?
    var retired = Set<UUID>()
    var observation: DeviceObservation?
    var storageReport: ReceivedStorageReport?
}

struct DeviceObservation: Codable, Equatable {
    let api: String
    let appBuild: String?
    let platform: String?
    let lastSeen: Date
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
                details: summary.details,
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
    /// Only fields required across a review reset belong to the registration.
    /// ReviewSnapshot owns the other fields and may change format independently.
    private enum CodingKeys: String, CodingKey {
        case worktrees
        case code
        case proposals
        case checkout
        case port
        case discussionLaunch
        case pulls
        case registrations
        case grants
        case revokedTokenHashes
        case drafts
        case answers
    }

    mutating func pauseAnswers(for device: String? = nil) {
        for (review, ledger) in answers {
            for (id, job) in ledger.permissions
                where job.active && (device == nil || job.grantID == device)
            {
                answers[review]?.permissions[id]?.finish(.needsPermission)
            }
        }
    }

    var worktrees: [RegisteredWorktree]?
    var progress: ProgressLedger?
    var code: [String: CodeJournal]?
    var inbox: InboxState?
    var proposals: Set<ProposalEvidence>?
    let checkout: String
    var port: Int
    var discussionLaunch: UInt64?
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

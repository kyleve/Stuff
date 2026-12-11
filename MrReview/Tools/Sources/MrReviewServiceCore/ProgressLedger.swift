import Foundation
import MrReviewAPI

enum ProgressScope: Codable, Hashable {
    case pull(UUID, Int)
    case plan(String)
}

extension ProgressReview {
    var pullComparison: String? {
        if case let .pull(pin) = self {
            return pin.comparison
        }
        return nil
    }

    var scope: ProgressScope {
        switch self {
            case let .pull(pin): .pull(pin.registration, pin.id.number)
            case let .plan(page): .plan(page.reviewID)
        }
    }

    /// Locations within a review share one inventory. A plan association is
    /// still checked separately on every request before returning any data.
    var endpoint: String {
        switch self {
            case let .pull(pin): pin.comparison
            case let .plan(page): page.revision.map { "revision-" + $0 } ?? page.digest ?? ""
        }
    }
}

struct ProgressLedger: Codable, Equatable {
    struct Receipt: Codable, Equatable {
        let device: String
        let request: String
        let result: ProgressReceipt
    }

    var version = UUID()
    var reviews = [ProgressScope: FileReview]()
    var receipts = [UUID: Receipt]()
    var unreferenced = [String: Date]()
}

struct ProgressItem: Codable, Equatable {
    let key: String
    let id: String
    let path: String
    let fingerprint: String
    let label: String
    let issue: String?
    /// A live page has no immutable Git pin. Save its original inputs even
    /// before a decision so a subsequent withdrawal remains inspectable.
    let page: [ProgressBlob]?
}

struct ProgressInventory: Codable, Equatable {
    let review: ProgressReview
    let files: [ProgressItem]
    let summary: PullSummary?
    let planDigest: String?
}

struct FileReview: Codable, Equatable {
    struct Mark: Codable, Equatable {
        let state: ProgressState
        let item: ProgressItem
        let evidence: [ProgressBlob]
        /// Older records retain their original blob comparison. A complete Git
        /// pin also lets a viewer read the unchanged dependencies of this model.
        var pullComparison: String?
    }

    struct Decision: Codable, Equatable {
        var mark: Mark?
        var opened: String?
        var interrupted = false
        var lostEvidence = false
        var acknowledged = false
    }

    struct Entry: Codable, Equatable {
        var item: ProgressItem
        var review: ProgressReview
        var withdrawn = false
        // A visit may arrive after the inputs change, but only until the next
        // decision. A delayed decision needs the stricter per-version token.
        var decisionEpoch = UUID()
        var generation = UUID()
        var decision = Decision()

        var id: String {
            withdrawn ? "withdrawn-" + item.key : item.id
        }

        var fingerprint: String {
            withdrawn ? "withdrawn-" + item.fingerprint : item.fingerprint
        }

        var unchanged: Bool {
            !withdrawn && !decision.interrupted && decision.mark?.item.fingerprint == item
                .fingerprint
        }

        mutating func update(_ next: ProgressItem?, review: ProgressReview) {
            if let next {
                if withdrawn || item.fingerprint != next.fingerprint {
                    generation = UUID()
                }
                if withdrawn || (decision.opened != nil && decision.opened != next.fingerprint) {
                    decision.interrupted = true
                }
                decision.acknowledged = false
                item = next
                self.review = review
                withdrawn = false
            } else if !withdrawn {
                // A file returning byte-for-byte after a withdrawal still
                // needs an explicit review. Keep the earlier evidence.
                generation = UUID()
                withdrawn = true
                decision.interrupted = true
            }
        }
    }

    struct Undo: Codable, Equatable {
        let key: String
        let fingerprint: String
        let previous: Decision
    }

    struct Bookmark: Codable, Equatable {
        let target: ProgressTarget
        let key: String
        let location: ProgressReview
        let sequence: Int64
        let saved: Date
    }

    struct Seen: Codable, Equatable {
        let key: String
        let decisionEpoch: UUID
        let date: Date
        let outstanding: Bool
    }

    var inventory: ProgressInventory?
    var entries = [String: Entry]()
    var undo: Undo?
    var bookmarks = [String: Bookmark]()
    var seen = [String: Seen]()
    var remaining: Int?

    mutating func observe(_ latest: ProgressInventory) {
        let byKey = Dictionary(uniqueKeysWithValues: latest.files.map { ($0.key, $0) })
        for key in entries.keys {
            entries[key]?.update(byKey[key], review: latest.review)
        }
        for item in latest.files where entries[item.key] == nil {
            entries[item.key] = Entry(item: item, review: latest.review)
        }
        if let undo, entries[undo.key]?.fingerprint != undo.fingerprint {
            self.undo = nil
        }
        inventory = latest
    }

    /// Register the exact endpoint returned to a reader. An old opening may
    /// arrive after newer visits, but a changed decision generation fences it.
    static func witness(_ target: ProgressTarget) throws -> String {
        try digest(reviewJSON([
            target.review.endpoint,
            target.fileID,
            target.fingerprint,
            target.generation.uuidString,
        ]))
    }

    mutating func remember(_ row: ProgressFile, key: String, now: Date) throws {
        let id = try Self.witness(row.target)
        if let existing = seen[id], now.timeIntervalSince(existing.date) < 86400,
           existing.outstanding == (row.state == .remaining)
        {
            return
        }
        guard let entry = entries[key] else { throw Access.stale }
        seen[id] = Seen(
            key: key,
            decisionEpoch: entry.decisionEpoch,
            date: now,
            outstanding: row.state == .remaining,
        )
    }

    mutating func open(_ target: ProgressTarget) throws -> Bool {
        guard let visit = try seen[Self.witness(target)], visit.outstanding,
              var entry = entries[visit.key],
              entry.decisionEpoch == visit.decisionEpoch else { return false }
        let before = entry.decision
        if entry.fingerprint != target
            .fingerprint || (before.opened != nil && before.opened != target.fingerprint)
        {
            entry.decision.interrupted = true
        }
        if !before.interrupted, entry.decision.interrupted {
            entry.generation = UUID()
        }
        entry.decision.opened = target.fingerprint
        entries[visit.key] = entry
        return entry.decision != before
    }

    mutating func bookmark(
        _ target: ProgressTarget,
        location: ProgressReview,
        sequence: Int64,
        device: String,
        now: Date,
    ) throws -> Bool {
        guard sequence >= 0, target.review.scope == location.scope,
              target.review.endpoint == location.endpoint,
              let visit = try seen[Self.witness(target)] else { throw Access.stale }
        if let last = bookmarks[device], last.sequence >= sequence {
            return false
        }
        switch location {
            case let .pull(pin):
                guard pin.fileID == target.fileID,
                      PullDestination(url: pin.url) == pin else { throw Access.invalid }
            case let .plan(page):
                guard page.pageID == target.fileID,
                      ReviewDestination(url: page.url) == page else { throw Access.invalid }
        }
        bookmarks[device] = Bookmark(
            target: target,
            key: visit.key,
            location: location,
            sequence: sequence,
            saved: now,
        )
        return true
    }

    mutating func decide(
        _ action: ProgressAction,
        key: String,
        target: ProgressTarget,
        evidence: [ProgressBlob]?,
    ) throws {
        guard var entry = entries[key], entry.generation == target.generation,
              entry.fingerprint == target.fingerprint else { throw Access.stale }
        let previous = entry.decision
        switch action {
            case .review, .skip:
                guard !entry.withdrawn, entry.item.issue == nil, let evidence,
                      !evidence.isEmpty else { throw Access.unavailable }
                let mark = Mark(
                    state: action == .review ? .reviewed : .skipped,
                    item: entry.item,
                    evidence: evidence,
                    pullComparison: target.review.pullComparison,
                )
                entry.decision = Decision(mark: mark)
            case .reset: entry.decision = Decision()
            case .acknowledge:
                guard entry.withdrawn else { throw Access.invalid }
                entry.decision.acknowledged = true
            case .undo:
                guard let undo, undo.key == key,
                      undo.fingerprint == entry.fingerprint else { throw Access.stale }
                entry.decision = undo.previous
            case .opened, .bookmark: throw Access.invalid
        }
        undo = action == .undo ? nil : Undo(
            key: key,
            fingerprint: entry.fingerprint,
            previous: previous,
        )
        entry.decisionEpoch = UUID()
        entry.generation = UUID()
        entries[key] = entry
    }
}

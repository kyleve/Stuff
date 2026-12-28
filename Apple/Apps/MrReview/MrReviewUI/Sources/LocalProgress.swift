import Foundation
import MrReviewAPI
import MrReviewCore
import SwiftUI

extension EnvironmentValues {
    @Entry var localProgress: LocalProgress?
}

/// Keep the mini's rows intact. A pending decision can change where the reader
/// goes next, but it cannot count as a confirmed review or enable Undo.
final class LocalProgress: Equatable {
    /// One index is shared by the strip, navigator and file menus. SwiftUI can
    /// compare it by identity even when thousands of rows read the environment.
    static func == (lhs: LocalProgress, rhs: LocalProgress) -> Bool {
        lhs === rhs
    }

    private let snapshot: ProgressSnapshot

    private enum Decision {
        case pending(ProgressAction)
        case accepted(ProgressAction)
    }

    private let byID: [String: ProgressFile]
    private var decisions = [String: Decision]()
    private var issues = Set<String>()
    private var rejected = Set<UUID>()

    init(
        snapshot: ProgressSnapshot,
        pending: [ProgressWrite],
        problems: [UUID: String],
        uncertain: Set<UUID>,
        accepted: [ProgressWrite],
        paths: [UUID: String],
    ) {
        self.snapshot = snapshot
        byID = Dictionary(uniqueKeysWithValues: snapshot.files.map { ($0.id, $0) })
        for write in accepted where byID[write.target.fileID]?.target == write.target {
            decisions[write.target.fileID] = .accepted(write.action)
        }
        for write in pending
            where write.isDecision && write.target.review.sameReview(as: snapshot.review)
        {
            if problems[write.id] != nil, !uncertain.contains(write.id) {
                rejected.insert(write.id)
                // GitHub file handles change with every comparison. A unique
                // prior path can locate an issue but never carries a decision.
                if let id = snapshot.locate(write.target, previousPath: paths[write.id])?.id {
                    issues.insert(id)
                }
            } else if byID[write.target.fileID]?.target == write.target {
                decisions[write.target.fileID] = .pending(write.action)
            }
        }
    }

    @MainActor convenience init(snapshot: ProgressSnapshot, session: ReviewSession) {
        self.init(
            snapshot: snapshot,
            pending: session.pendingProgress,
            problems: session.progressIssues,
            uncertain: session.uncertainProgress,
            accepted: session.acceptedProgress,
            paths: session.decisionPaths,
        )
    }

    func file(_ id: String) -> ProgressFile? {
        byID[id]
    }

    func waiting(_ id: String) -> Bool {
        decisions[id] != nil
    }

    func scrollTarget(_ id: String) -> ProgressTarget? {
        guard snapshot.current, !snapshot.review.page, let file = byID[id],
              file.target.review == snapshot.review, file.editable, file.state == .remaining,
              !file.withdrawn, file.issue == nil, !waiting(id), !needsAttention(id)
        else { return nil }
        return file.target
    }

    func covers(_ write: ProgressWrite) -> Bool {
        let target = write.target
        guard !rejected.contains(write.id), let row = byID[target.fileID],
              row.target.review == target.review,
              row.target.fingerprint == target.fingerprint else { return false }
        if waiting(row.id) {
            return row.target == target
        }
        // The mini rotates generation when it applies a decision. Its refresh
        // can arrive while the next patch is loading. Only the requested outcome
        // on the same bytes may finish that jump after rotation.
        switch write.action {
            case .review: return row.state == .reviewed
            case .skip: return row.state == .skipped
            case .acknowledge: return row.state == .acknowledged
            case .reset, .undo, .opened, .bookmark: return false
        }
    }

    var hasDecisions: Bool {
        !decisions.isEmpty
    }

    func status(_ id: String) -> String? {
        guard let file = byID[id] else { return nil }
        switch decisions[id] {
            case let .pending(action): return action.label + " · Pending"
            case let .accepted(action): return action.label + " · Awaiting refresh"
            case nil: return issues.contains(id) ? "Check decision · " + file.statusLabel : file
            .statusLabel
        }
    }

    func needsAttention(_ id: String) -> Bool {
        issues.contains(id) && !waiting(id)
    }

    @MainActor private(set) lazy var remaining: [ProgressFile] = snapshot.files
        .filter { $0.state == .remaining && !self.waiting($0.id) }

    @MainActor private(set) lazy var reviewedCount = snapshot.files.count {
        !$0.withdrawn && $0.state == .reviewed && !self.waiting($0.id)
    }

    @MainActor private(set) lazy var skippedCount = snapshot.files.count {
        $0.state == .skipped && !self.waiting($0.id)
    }

    @MainActor private(set) lazy var barSummary: String = {
        let files = snapshot.files.filter { !$0.withdrawn }
        let unit = snapshot.review
            .page ? (files.count == 1 ? "page" : "pages") : (files.count == 1 ? "file" : "files")
        return "\(reviewedCount) of \(files.count) \(unit) reviewed"
    }()

    @MainActor private(set) lazy var counts = makeCounts()

    @MainActor private func makeCounts() -> String {
        guard hasDecisions else { return snapshot.counts }
        let accepted = decisions.values.count {
            if case .accepted = $0 {
                true
            } else {
                false
            }
        }
        let pending = decisions.count - accepted
        var labels = ["\(reviewedCount) reviewed"]
        if skippedCount > 0 {
            labels.append("\(skippedCount) skipped")
        }
        if pending > 0 {
            labels.append("\(pending) pending")
        }
        if accepted > 0 {
            labels.append("\(accepted) accepted, awaiting refresh")
        }
        labels.append("\(remaining.count) left to read")
        return labels.joined(separator: " · ")
    }

    func next(
        after id: String?,
        deferring files: Set<String> = [],
    ) -> (file: ProgressFile, wrap: Bool)? {
        // Review visible work first. A collapsed revision still needs an explicit
        // decision once it is the only remaining work.
        let pending = Set(decisions.keys)
        if !files.isEmpty, let next = snapshot.next(after: id, excluding: pending.union(files)) {
            return next
        }
        return snapshot.next(after: id, excluding: pending)
    }
}

extension ProgressAction {
    fileprivate var label: String {
        switch self {
            case .review: "Mark reviewed"
            case .skip: "Skip"
            case .acknowledge: "Acknowledge withdrawal"
            case .undo: "Undo"
            case .reset: "Mark unreviewed"
            case .opened, .bookmark: "Reading position"
        }
    }
}

extension ProgressSnapshot {
    func locate(_ target: ProgressTarget, previousPath: String?) -> ProgressFile? {
        guard target.review.sameReview(as: review) else { return nil }
        if let exact = files.first(where: { $0.id == target.fileID }) {
            return exact
        }
        guard let previousPath else { return nil }
        let matches = files.filter { $0.path.utf8.elementsEqual(previousPath.utf8) }
        return matches.count == 1 ? matches.first : nil
    }
}

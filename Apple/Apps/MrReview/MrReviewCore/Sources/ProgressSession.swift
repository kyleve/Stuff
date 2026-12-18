import Foundation
import MrReviewAPI
import SwiftData

/// A queued mark always carries the observed fingerprint and reset generation.
/// Only the mini can confirm it. Keep rejected work visible until dismissed.
@Model
final class DeviceProgress {
    var scope: String
    var bytes: Data
    init(scope: String, bytes: Data) {
        self.scope = scope; self.bytes = bytes
    }
}

struct ProgressQueue: Codable, Sendable, Equatable {
    var sequence: Int64 = 0
    var writes = [ProgressWrite]()
    var problems = [UUID: String]()
    var snapshots = [ProgressSnapshot]()

    // Optional fields preserve already queued work when upgrading this device.
    // Receipts outlive the write until a read started after acceptance succeeds.
    var accepted: [ProgressWrite]?
    var uncertain: Set<UUID>?
    var paths: [UUID: String]?
    var revision: UInt64?

    mutating func settle(_ write: ProgressWrite, issue: String?, uncertainResult: Bool) {
        guard writes.contains(write) else { return }
        if let issue {
            problems[write.id] = issue
            if uncertainResult {
                uncertain = (uncertain ?? []).union([write.id])
            }
            return
        }
        writes.removeAll { $0.id == write.id }
        paths?[write.id] = nil
        switch write.action {
            case .opened, .bookmark: break
            case .review, .skip, .reset, .acknowledge, .undo:
                accepted = (accepted ?? []).filter { $0.target != write.target } + [write]
        }
    }
}

extension DeviceStore {
    private func progressRow(_ scope: String) throws -> DeviceProgress? {
        try modelContext
            .fetch(FetchDescriptor<DeviceProgress>(predicate: #Predicate { $0.scope == scope }))
            .first
    }

    func progressQueue(_ scope: String) throws -> ProgressQueue {
        guard let row = try progressRow(scope) else { return ProgressQueue() }
        return try JSONDecoder().decode(ProgressQueue.self, from: row.bytes)
    }

    func updateProgress(
        _ scope: String,
        _ edit: @Sendable (inout ProgressQueue) throws -> Void,
    ) throws -> ProgressQueue {
        let original = try progressQueue(scope)
        var queue = original
        try edit(&queue)
        guard queue != original else { return original }
        queue.revision = (queue.revision ?? 0) + 1
        let data = try JSONEncoder().encode(queue)
        try transaction(scope: scope) {
            if let row = try progressRow(scope) {
                row.bytes = data
            } else {
                modelContext.insert(DeviceProgress(scope: scope, bytes: data))
            }
        }
        return queue
    }
}

extension DeviceStore {
    /// Use the same read ordering as the pull cache. A suspended old window
    /// must never put a stale inventory back after a newer read cleared receipts.
    func saveProgress(
        _ result: ProgressSnapshot,
        scope: String,
        read: Int,
        previouslyAccepted: Set<UUID>,
    ) throws -> ProgressQueue {
        if let newer = recentProgressReads[result.review], newer > read {
            return try progressQueue(scope)
        }
        let queue = try updateProgress(scope) { state in
            state.snapshots.removeAll { $0.review == result.review }
            state.snapshots.append(result)
            state.snapshots = Array(state.snapshots.suffix(16))
            state.accepted?.removeAll {
                $0.target.review == result.review && previouslyAccepted.contains($0.id)
            }
        }
        recentProgressReads[result.review] = read
        return queue
    }
}

extension ProgressWrite {
    public var isDecision: Bool {
        switch action {
            case .opened, .bookmark: false
            case .review, .skip, .reset, .acknowledge, .undo: true
        }
    }
}

extension ProgressReview {
    var registration: UUID? {
        switch self {
            case let .pull(value): value.registration
            case let .plan(value): value.association?.registration
        }
    }

    func permitted(_ sources: Set<UUID>, plans: Set<String>) -> Bool {
        switch self {
            case let .pull(value): sources.contains(value.registration)
            case let .plan(value): plans
            .contains(value.reviewID) &&
            (value.association.map { sources.contains($0.registration) } ?? true)
        }
    }
}

/// All windows share one position per review. Order moves when observed,
/// before any debounce, so an older window cannot win by flushing last.
struct BookmarkMoves {
    private enum Scope: Hashable {
        case plan(String)
        case pull(UUID, PullID)
        init(_ review: ProgressReview) {
            switch review {
                case let .plan(plan): self = .plan(plan.reviewID)
                case let .pull(pull): self = .pull(pull.registration, pull.id)
            }
        }
    }

    private var latest: [Scope: UUID] = [:]
    mutating func reserve(_ review: ProgressReview) -> UUID {
        let id = UUID()
        latest[Scope(review)] = id
        return id
    }

    func current(_ id: UUID, for review: ProgressReview) -> Bool {
        latest[Scope(review)] == id
    }
}

extension ReviewSession {
    public func reserveBookmark(_ location: ProgressReview) -> UUID {
        bookmarkMoves.reserve(location)
    }

    private func checkProgress(_ review: ProgressReview, epoch: UUID) throws {
        guard generation == epoch, review.permitted(
            pullRegistrations ?? [],
            plans: Set(reviews.map(\.id)),
        ) else { throw ReviewClientError.superseded }
    }

    func displayProgress(_ queue: ProgressQueue, epoch: UUID) throws {
        guard generation == epoch else { throw ReviewClientError.superseded }
        let revision = queue.revision ?? 0
        guard displayedProgressRevision.map({ revision > $0 }) ?? true else { return }
        displayedProgressRevision = revision
        pendingProgress = queue.writes
        progressIssues = queue.problems
        acceptedProgress = queue.accepted ?? []
        uncertainProgress = queue.uncertain ?? []
        decisionPaths = queue.paths ?? [:]
        // All windows must switch to the authoritative rows in the same turn
        // that drops the receipt. Keep open editions usable after disk eviction.
        for snapshot in queue.snapshots where progressSnapshots[snapshot.review] != snapshot {
            progressSnapshots[snapshot.review] = snapshot
        }
    }

    public func savedProgress(_ review: ProgressReview) -> ProgressSnapshot? {
        guard review.permitted(pullRegistrations ?? [], plans: Set(reviews.map(\.id)))
        else { return nil }
        return progressSnapshots[review]
    }

    func refreshProgress(_ grant: Grant, epoch: UUID) async throws {
        let sources = pullRegistrations ?? []
        let plans = Set(reviews.map(\.id))
        progressSnapshots = progressSnapshots.filter { $0.key.permitted(sources, plans: plans) }
        let queue = try await store.updateProgress(grant.scope) { state in
            state.snapshots.removeAll { !$0.review.permitted(sources, plans: plans) }
            state.accepted?.removeAll { !$0.target.review.permitted(sources, plans: plans) }
            for write in state.writes where !write.target.review.permitted(sources, plans: plans) {
                state.paths?[write.id] = nil
            }
            let retries = state.uncertain ?? []
            state.problems = state.problems.filter { !retries.contains($0.key) }
            state.uncertain = nil
        }
        try displayProgress(queue, epoch: epoch)
        _ = try await flushProgress(grant, epoch: epoch)
        let data = try await pullBytes(.progress(.version), registration: nil)
        guard generation == epoch else { throw ReviewClientError.superseded }
        let serverVersion = try JSONDecoder().decode(UUID.self, from: data)
        // After an interrupted refresh the mini may still report the same
        // version. Give visible readers another chance to settle receipts.
        progressRefresh = acceptedProgress.isEmpty ? serverVersion : UUID()
    }

    public func progress(_ review: ProgressReview) async throws -> ProgressSnapshot {
        guard let grant else { throw ReviewClientError.unavailable }
        let epoch = generation
        try checkProgress(review, epoch: epoch)
        let read = await store.beginPullRead()
        defer { Task { await store.finishPullRead(read) } }
        try checkProgress(review, epoch: epoch)
        let accepted = Set(acceptedProgress.map(\.id))
        do {
            let bytes = try await pullBytes(
                .progress(.read(review)),
                registration: review.registration,
            )
            let result = try JSONDecoder().decode(ProgressSnapshot.self, from: bytes)
            try checkProgress(review, epoch: epoch)
            let queue = try await store.saveProgress(
                result,
                scope: grant.scope,
                read: read,
                previouslyAccepted: accepted,
            )
            try checkProgress(review, epoch: epoch)
            try displayProgress(queue, epoch: epoch)
            guard let newest = savedProgress(result.review)
            else { throw ReviewClientError.superseded }
            return newest
        } catch {
            guard offline(error),
                  let saved = try await store.progressQueue(grant.scope).snapshots
                      .last(where: { $0.review == review }) else { throw error }
            try checkProgress(review, epoch: epoch)
            return saved
        }
    }

    /// Only the initiating window observes this local completion. Replaying
    /// the queue on reconnect never asks a window to navigate.
    public func queueDecision(_ write: ProgressWrite) async throws -> UUID {
        guard let grant else { throw ReviewClientError.unavailable }
        let epoch = generation
        guard let file = savedProgress(write.target.review)?.files
            .first(where: { $0.target == write.target }),
            file.editable else { throw ReviewClientError.changed }
        switch write.action {
            case .review, .skip:
                guard !file.withdrawn, file.issue == nil,
                      file.state == .remaining else { throw ReviewClientError.changed }
            case .acknowledge:
                guard file.withdrawn, file.issue == nil else { throw ReviewClientError.changed }
            case .reset, .undo: break
            case .opened, .bookmark: throw ReviewClientError.changed
        }
        try await saveProgressWrite(write, grant: grant, epoch: epoch)
        Task {
            do { _ = try await flushProgress(grant, epoch: epoch) }
            catch {
                if generation == epoch {
                    await handle(error)
                }
            }
        }
        return write.id
    }

    public func mark(_ write: ProgressWrite) async throws -> ProgressReceipt? {
        guard let grant else { throw ReviewClientError.unavailable }
        let epoch = generation
        try await saveProgressWrite(write, grant: grant, epoch: epoch)
        return try await flushProgress(grant, epoch: epoch)[write.id]
    }

    private func saveProgressWrite(_ write: ProgressWrite, grant: Grant, epoch: UUID) async throws {
        try checkProgress(write.target.review, epoch: epoch)
        let path = write.isDecision ? savedProgress(write.target.review)?.files
            .first(where: { $0.target == write.target })?.path : nil
        let queue = try await store.updateProgress(grant.scope) { state in
            if let existing = state.writes.first(where: { $0.id == write.id }) {
                guard existing == write else { throw ReviewClientError.changed }
            } else {
                if write.isDecision {
                    guard !(state.accepted ?? []).contains(where: { $0.target == write.target }),
                          !state.writes.contains(where: {
                              $0.isDecision && $0.target == write.target &&
                                  (state.problems[$0.id] == nil || state.uncertain?
                                      .contains($0.id) == true)
                          }) else { throw ReviewClientError.changed }
                }
                if let path {
                    if state.paths == nil {
                        state.paths = [:]
                    }
                    state.paths?[write.id] = path
                }
                state.writes.append(write)
            }
        }
        try checkProgress(write.target.review, epoch: epoch)
        try displayProgress(queue, epoch: epoch)
    }

    public func bookmark(
        _ location: ProgressReview,
        target: ProgressTarget,
        move: UUID,
    ) async throws {
        guard bookmarkMoves.current(move, for: location) else { return }
        guard let grant else { throw ReviewClientError.unavailable }
        let epoch = generation
        try checkProgress(target.review, epoch: epoch)
        let queue = try await store.updateProgress(grant.scope) { state in
            state.sequence = max(state.sequence + 1, Int64(Date.now.timeIntervalSince1970 * 1000))
            state.writes.append(ProgressWrite(
                target: target,
                action: .bookmark(location, sequence: state.sequence),
            ))
        }
        try displayProgress(queue, epoch: epoch)
        _ = try await flushProgress(grant, epoch: epoch)
    }

    public func retryProgress(_ id: UUID) async throws {
        guard let grant else { throw ReviewClientError.unavailable }
        let epoch = generation
        let queue = try await store.updateProgress(grant.scope) { state in
            state.uncertain?.remove(id)
            guard state.problems.removeValue(forKey: id) != nil
            else { throw ReviewClientError.changed }
        }
        try displayProgress(queue, epoch: epoch)
        _ = try await flushProgress(grant, epoch: epoch)
    }

    public func dismissProgressIssue(_ id: UUID) async throws {
        guard let grant else { throw ReviewClientError.unavailable }
        let epoch = generation
        let queue = try await store.updateProgress(grant.scope) { state in
            state.uncertain?.remove(id)
            guard state.problems.removeValue(forKey: id) != nil
            else { throw ReviewClientError.changed }
            state.writes.removeAll { $0.id == id }
            state.paths?[id] = nil
        }
        try displayProgress(queue, epoch: epoch)
    }

    private func flushProgress(
        _ grant: Grant,
        epoch: UUID,
    ) async throws -> [UUID: ProgressReceipt] {
        guard generation == epoch else { throw ReviewClientError.superseded }
        guard sendingProgress == nil else { return [:] }
        sendingProgress = epoch
        defer {
            if sendingProgress == epoch {
                sendingProgress = nil
            }
        }
        var receipts = [UUID: ProgressReceipt]()
        while let write = pendingProgress.first(where: { progressIssues[$0.id] == nil }) {
            let review = write.target.review
            var problem: String?
            var uncertain = false
            do {
                try checkProgress(review, epoch: epoch)
                let bytes = try await pullBytes(
                    .progress(.write(write)),
                    registration: review.registration,
                )
                let receipt = try JSONDecoder().decode(ProgressReceipt.self, from: bytes)
                guard receipt.id == write.id else { throw ReviewClientError.invalidResponse }
                receipts[write.id] = receipt
                if !receipt.applied {
                    switch write.action {
                        case .opened, .bookmark:
                            // Another window may have recorded the visit or moved further ahead.
                            break
                        default:
                            problem = "This file or review changed. Inspect it again before marking it."
                    }
                }
                guard generation == epoch else { throw ReviewClientError.superseded }

            } catch {
                guard generation == epoch else { throw ReviewClientError.superseded }
                if offline(error) || Task.isCancelled {
                    break
                }
                switch error as? ReviewClientError {
                    case .rejected, .differentBuild, .replacedStore: throw error
                    case .changed, .unavailable, .superseded, .server(403), .server(400):
                        problem = "This review no longer accepts the saved action. Reopen the current version."
                    default:
                        // The mini may have saved this action before the reply failed.
                        // Keep its ID for retry and let other files sync independently.
                        uncertain = true
                        problem = "The mini could not confirm this action. Retry to check the same request."
                }
            }
            let issue = problem, unknown = uncertain
            let queue = try await store.updateProgress(grant.scope) { state in
                state.settle(write, issue: issue, uncertainResult: unknown)
            }
            try displayProgress(queue, epoch: epoch)
            if let receipt = receipts[write.id] {
                if write.isDecision {
                    latestDecisionReceipt = receipt.applied ? receipt : nil
                }
                // A socket hint can already have exposed this version before the
                // receipt was stored. Start a fresh read after retiring the write.
                progressRefresh = write.isDecision ? UUID() : receipt.version
            } else if issue != nil {
                progressRefresh = UUID()
            }
        }
        return receipts
    }

    public func compare(_ target: ProgressTarget) async throws -> ProgressComparison {
        let epoch = generation
        try checkProgress(target.review, epoch: epoch)
        let data = try await pullBytes(
            .progress(.compare(target)),
            registration: target.review.registration,
        )
        try checkProgress(target.review, epoch: epoch)
        return try JSONDecoder().decode(ProgressComparison.self, from: data)
    }

    public func progressSyntax(_ target: ProgressTarget, part: Int) async throws -> SyntaxPatch {
        let epoch = generation
        try checkProgress(target.review, epoch: epoch)
        let data = try await pullBytes(
            .syntax(.progress(target, part: part)),
            registration: target.review.registration,
        )
        let result = try await PullPayload.decodeSyntax(data)
        try checkProgress(target.review, epoch: epoch)
        return result
    }

    public func progressImage(
        _ target: ProgressTarget,
        part: Int,
        side: PullSide,
    ) async throws -> Data {
        let epoch = generation
        try checkProgress(target.review, epoch: epoch)
        let data = try await pullBytes(
            .progress(.image(target, part: part, side: side)),
            registration: target.review.registration,
        )
        try checkProgress(target.review, epoch: epoch)
        return data
    }
}

extension ReviewSession {
    public func savedForReading(
        _ review: PullReview,
        file: PullFile,
        context: Int,
    ) async throws -> Bool {
        guard let grant else { throw ReviewClientError.unavailable }
        let epoch = generation
        try validPull(review.repository.registration, epoch: epoch)
        let saved = try await store.savedForReading(
            review,
            file: file,
            context: context,
            scope: grant.scope,
        )
        try validPull(review.repository.registration, epoch: epoch)
        return saved
    }
}

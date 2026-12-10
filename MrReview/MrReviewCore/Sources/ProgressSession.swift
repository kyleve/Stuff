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

struct ProgressQueue: Codable, Sendable {
    var sequence: Int64 = 0
    var writes = [ProgressWrite]()
    var problems = [UUID: String]()
    var snapshots = [ProgressSnapshot]()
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
        var queue = try progressQueue(scope)
        try edit(&queue)
        let data = try JSONEncoder().encode(queue)
        if try progressRow(scope)?.bytes != data {
            try transaction(scope: scope) {
                if let row = try progressRow(scope) {
                    row.bytes = data
                } else {
                    modelContext.insert(DeviceProgress(scope: scope, bytes: data))
                }
            }
        }
        return queue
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

    private func displayProgress(_ queue: ProgressQueue, epoch: UUID) throws {
        guard generation == epoch else { throw ReviewClientError.superseded }
        pendingProgress = queue.writes
        progressIssues = queue.problems
    }

    func refreshProgress(_ grant: Grant, epoch: UUID) async throws {
        let sources = pullRegistrations ?? []
        let plans = Set(reviews.map(\.id))
        let queue = try await store.updateProgress(grant.scope) { state in
            state.snapshots.removeAll { !$0.review.permitted(sources, plans: plans) }
        }
        try displayProgress(queue, epoch: epoch)
        _ = try await flushProgress(grant, epoch: epoch)
        let data = try await pullBytes(.progress(.version), registration: nil)
        guard generation == epoch else { throw ReviewClientError.superseded }
        progressRefresh = try JSONDecoder().decode(UUID.self, from: data)
    }

    public func progress(_ review: ProgressReview) async throws -> ProgressSnapshot {
        guard let grant else { throw ReviewClientError.unavailable }
        let epoch = generation
        try checkProgress(review, epoch: epoch)
        do {
            let bytes = try await pullBytes(
                .progress(.read(review)),
                registration: review.registration,
            )
            let result = try JSONDecoder().decode(ProgressSnapshot.self, from: bytes)
            try checkProgress(review, epoch: epoch)
            _ = try await store.updateProgress(grant.scope) { queue in
                queue.snapshots.removeAll { $0.review == result.review }
                queue.snapshots.append(result)
                queue.snapshots = Array(queue.snapshots.suffix(16))
            }
            try checkProgress(review, epoch: epoch)
            return result
        } catch {
            guard offline(error),
                  let saved = try await store.progressQueue(grant.scope).snapshots
                      .last(where: { $0.review == review }) else { throw error }
            try checkProgress(review, epoch: epoch)
            return saved
        }
    }

    public func mark(_ write: ProgressWrite) async throws -> ProgressReceipt? {
        guard let grant else { throw ReviewClientError.unavailable }
        let epoch = generation
        try checkProgress(write.target.review, epoch: epoch)
        let queue = try await store.updateProgress(grant.scope) { state in
            if let existing = state.writes.first(where: { $0.id == write.id }) {
                guard existing == write else { throw ReviewClientError.changed }
            } else {
                state.writes.append(write)
            }
        }
        try displayProgress(queue, epoch: epoch)
        return try await flushProgress(grant, epoch: epoch)[write.id]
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
            guard state.problems.removeValue(forKey: id) != nil
            else { throw ReviewClientError.changed }
            state.writes.removeAll { $0.id == id }
        }
        try displayProgress(queue, epoch: epoch)
    }

    private func flushProgress(
        _ grant: Grant,
        epoch: UUID,
    ) async throws -> [UUID: ProgressReceipt] {
        guard !sendingProgress else { return [:] }
        sendingProgress = true
        defer { sendingProgress = false }
        var receipts = [UUID: ProgressReceipt]()
        while let write = pendingProgress.first(where: { progressIssues[$0.id] == nil }) {
            let review = write.target.review
            var problem: String?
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
                progressRefresh = receipt.version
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
                        problem = "The mini could not confirm this action. Retry to check the same request."
                }
            }
            let issue = problem
            let queue = try await store.updateProgress(grant.scope) { state in
                if let issue {
                    state.problems[write.id] = issue
                } else {
                    state.writes.removeAll { $0.id == write.id }
                }
            }
            try displayProgress(queue, epoch: epoch)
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

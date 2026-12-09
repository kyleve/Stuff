import Foundation
import MrReviewAPI
import MrReviewDocuments

struct PreparedPull: Sendable {
    let pin: PinnedPull
    let comparison: String
}

extension PullFiles {
    /// The index locates an immutable comparison for an exact Git input.
    /// Only the current inventory selects a head. A late capture can add an
    /// entry for an old commit without moving a reader back to it.
    private func index(_ summary: PullSummary) throws -> URL {
        let key = try JSONEncoder().encode([
            String(summary.id.number),
            summary.baseRef,
            summary.base,
            summary.head,
        ])
        return directory.appending(path: "git-" + digest(key))
    }

    func cached(_ metadata: PullMetadata) throws -> PreparedPull? {
        let summary = metadata.summary
        let url = try index(summary)
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        let comparison = try String(contentsOf: url, encoding: .utf8)
        let old = try read(comparison, id: summary.id)
        guard old.diff.base == summary.base, old.diff.head == summary.head,
              old.metadata.summary.baseRef == summary.baseRef else { throw Access.stale }
        if old.metadata == metadata {
            return PreparedPull(pin: old, comparison: comparison)
        }
        // Editing a title, description or sibling does not change the Git
        // objects. Only a description edit can change the focus ranges.
        let pin = old.metadata.body == metadata.body
            ? PinnedPull(metadata: metadata, diff: old.diff, focus: old.focus)
            : capture(metadata, diff: old.diff)
        let updated = try save(pin)
        try Data(updated.utf8).write(to: url, options: .atomic)
        return PreparedPull(pin: pin, comparison: updated)
    }

    func prepare(_ metadata: PullMetadata) throws -> PreparedPull {
        // A different description of these same commits may have finished
        // while this request waited for the serial transfer queue.
        if let existing = try cached(metadata) {
            return existing
        }
        let pin = try capture(metadata, diff: pin(metadata.summary))
        let comparison = try save(pin)
        try Data(comparison.utf8).write(to: index(metadata.summary), options: .atomic)
        return PreparedPull(pin: pin, comparison: comparison)
    }
}

struct PullPreparation {
    struct Request: Hashable, Sendable {
        let source: PullRepository
        let metadata: PullMetadata
    }

    // Fetch mutates shared incoming refs. Keep it serial, on a different
    // queue from reads of pinned objects so scrolling never queues behind it.
    let captures = PullWork()
    var ready = [Request: String]()
    var active = [Request: Task<PreparedPull, Error>]()
    var waiting = [Request]()
    var worker: Task<Void, Never>?

    mutating func retire(_ registration: UUID) {
        waiting.removeAll { $0.source.registration == registration }
        ready = ready.filter { $0.key.source.registration != registration }
        for (key, task) in active where key.source.registration == registration {
            task.cancel()
        }
    }
}

extension Library {
    func scheduleComparisons(_ source: PullRepository, inventory: [PullMetadata]) {
        let requests = inventory.map { PullPreparation.Request(source: source, metadata: $0) }
        let current = Set(requests)
        preparation.ready = preparation.ready
            .filter { $0.key.source != source || current.contains($0.key) }
        preparation.waiting.removeAll { $0.source == source && !current.contains($0) }
        let queued = Set(preparation.waiting)
        preparation.waiting += requests
            .filter { !queued.contains($0) && preparation.ready[$0] == nil }
        guard preparation.worker == nil, !preparation.waiting.isEmpty else { return }

        // Queue just one speculative transfer at a time. An interactive
        // miss can then jump ahead of the rest of a large repository.
        preparation.worker = Task(priority: .utility) {
            defer { preparation.worker = nil }
            while !Task.isCancelled, !isStopped, !preparation.waiting.isEmpty {
                let request = preparation.waiting.removeFirst()
                do {
                    _ = try await prepare(request)
                } catch {
                    // Keep the previous immutable comparison available by
                    // its own ID. The next observation retries this current one.
                    if !Task.isCancelled {
                        diagnostics.record(.scanFailed, .zero)
                    }
                }
            }
        }
    }

    /// Shared jobs never carry a device token. Each caller verifies its own
    /// grant and registration after waiting, including for a failed read.
    private func prepare(_ request: PullPreparation.Request) async throws -> PreparedPull {
        let id = request.metadata.summary.id
        guard try pullSource(id: id, token: nil) == request.source else { throw Access.stale }
        let files = files(request.source)
        if let comparison = preparation.ready[request] {
            return try await pullWork.run {
                try PreparedPull(pin: files.read(comparison, id: id), comparison: comparison)
            }
        }
        if let task = preparation.active[request] {
            return try await task.value
        }
        let reads = pullWork
        let queue = preparation.captures
        let task = Task {
            try Task.checkCancellation()
            if let prepared = try await reads.run({ try files.cached(request.metadata) }) {
                return prepared
            }
            try Task.checkCancellation()
            let result = try await queue.run { try files.prepare(request.metadata) }
            try Task.checkCancellation()
            return result
        }
        preparation.active[request] = task
        defer { preparation.active[request] = nil }
        let result = try await task.value
        if pullObservations[request.source.registration]?.metadata[id.number] == request.metadata {
            preparation.ready[request] = result.comparison
        }
        return result
    }

    /// For unlisted or incomplete stacks keep the targeted reader. An older
    /// observation must never become authoritative after a fetch suspends.
    func currentComparison(
        _ id: PullID,
        source: PullRepository,
        token: String?,
    ) async throws -> PreparedPull {
        try await discoverForRead(id, source: source, token: token)
        let observation = pullObservations[source.registration]
        let observed = observation?.comparisonMetadata(id.number)
        let metadata: PullMetadata = if let observed {
            observed
        } else {
            try await pullMetadata(id: id, token: token)
        }
        guard try pullSource(id: id, token: token) == source else { throw Access.stale }
        let result: Result<PreparedPull, Error>
        do {
            result = try await .success(prepare(.init(source: source, metadata: metadata)))
        } catch {
            result = .failure(error)
        }
        guard try pullSource(id: id, token: token) == source else { throw Access.stale }
        try Task.checkCancellation()
        if observed == nil {
            guard try await pullMetadata(id: id, token: token) == metadata
            else { throw Access.stale }
        }
        guard try await verifyPullAccess(id: id, token: token) == source else { throw Access.stale }
        let latest = pullObservations[source.registration]
        let current = latest?.comparisonMetadata(id.number)
        guard current == metadata ||
            (current == nil && observed == nil && latest?.generation == observation?.generation)
        else { throw Access.stale }
        let prepared = try result.get()
        if current == nil, latest?.latest?.issue == nil, metadata.issue == nil {
            pullObservations[source.registration]?.supplemental[id.number] = metadata
        }
        return prepared
    }
}

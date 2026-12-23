import Foundation
import MrReviewAPI
import MrReviewDocuments

struct PreparedPull: Sendable {
    let pin: PinnedPull
    let comparison: String
}

extension PullSummary {
    /// Both lanes must agree on which requests can write the same disk index.
    fileprivate var comparisonKey: [String] {
        [String(id.number), baseRef, base, head]
    }

    func indexName() throws -> String {
        let key = try JSONEncoder().encode(comparisonKey)
        return "git-" + digest(key)
    }
}

extension PullFiles {
    /// The index locates an immutable comparison for an exact Git input.
    /// Only the current inventory selects a head. A late capture can add an
    /// entry for an old commit without moving a reader back to it.
    private func index(_ summary: PullSummary) throws -> URL {
        try directory.appending(path: summary.indexName())
    }

    /// These hints are disposable. A missing, damaged or mismatched entry
    /// can only trigger a new capture from verified inputs. Explicit links
    /// still use the strict read path and never switch to another comparison.
    func cached(_ metadata: PullMetadata, comparison known: String? = nil) -> PreparedPull? {
        let summary = metadata.summary
        do {
            let comparison = try known ?? String(contentsOf: index(summary), encoding: .utf8)
            let old = try read(comparison, id: summary.id, includeStaged: true)
            guard old.diff.base == summary.base, old.diff.head == summary.head,
                  old.metadata.summary.baseRef == summary.baseRef else { return nil }
            return PreparedPull(pin: old, comparison: comparison)
        } catch {
            return nil
        }
    }

    func prepare(_ metadata: PullMetadata) throws -> PreparedPull {
        // Recheck after entering the transfer queue. Another request may
        // have captured these commits while we waited. A description edit
        // can change the focus ranges without changing any Git objects.
        let value: PinnedPull
        if let existing = cached(metadata) {
            let old = existing.pin
            if old.metadata == metadata {
                return existing
            }
            value = old.metadata.body == metadata.body
                ? PinnedPull(metadata: metadata, diff: old.diff, focus: old.focus)
                : capture(metadata, diff: old.diff)
        } else {
            value = try capture(metadata, diff: pin(metadata.summary))
        }
        let comparison = try stage(value)
        try Data(comparison.utf8).write(to: index(metadata.summary), options: .atomic)
        return PreparedPull(pin: value, comparison: comparison)
    }
}

/// Preserve the calling task while it waits for a capture lane.
/// An ordinary Dispatch closure loses task cancellation and could start a
/// queued transfer after the registration was retired or the service stopped.
actor PullCaptures {
    private nonisolated let queue: DispatchSerialQueue

    init(label: String) {
        queue = DispatchSerialQueue(label: "com.stuff.mrreview.captures." + label)
    }

    nonisolated var unownedExecutor: UnownedSerialExecutor {
        queue.asUnownedSerialExecutor()
    }

    func run<Value: Sendable>(_ capture: @Sendable () throws -> Value) throws -> Value {
        try Task.checkCancellation()
        return try capture()
    }
}

struct PullPreparation {
    struct Request: Hashable, Sendable {
        let source: PullRepository
        let metadata: PullMetadata
    }

    struct Transfer: Hashable {
        let registration: UUID
        let comparisonKey: [String]
    }

    // One transfer per lane. A slow speculative fetch leaves room for the
    // PR the reader picked, and pinned reads use their own queue.
    let foreground = PullCaptures(label: "foreground")
    let background = PullCaptures(label: "background")
    var ready = [Request: String]()
    var active = [Transfer: Task<PreparedPull, Error>]()
    var opening = [UUID: Int]()
    var waiting = [Request]()
    var worker: Task<Void, Never>?
    let retention = PullCaptures(label: "retention")
    var maintenance: Task<Void, Error>?
    var readersOpening = 0

    mutating func retire(_ registration: UUID) {
        opening[registration] = nil
        waiting.removeAll { $0.source.registration == registration }
        ready = ready.filter { $0.key.source.registration != registration }
        for (key, task) in active where key.registration == registration {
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
        // A direct open can trigger the initial discovery. Start with that
        // PR so both lanes share the first download into an empty repository.
        if let number = preparation.opening[source.registration],
           let index = preparation.waiting.firstIndex(where: {
               $0.source == source && $0.metadata.summary.id.number == number
           })
        {
            let selected = preparation.waiting.remove(at: index)
            preparation.waiting.insert(selected, at: 0)
        }
        guard preparation.worker == nil, !preparation.waiting.isEmpty else { return }

        // Warm at most one file before advancing to the next comparison.
        // Even on restart this fills the memory cache from a saved pin.
        // Readers join the capture only and never wait for speculative text.
        preparation.worker = Task(priority: .utility) {
            defer { preparation.worker = nil }
            while !Task.isCancelled, !isStopped, !preparation.waiting.isEmpty {
                let request = preparation.waiting.removeFirst()
                do {
                    let prepared = try await prepare(request, on: preparation.background)
                    guard preparation.ready[request] == prepared.comparison else { continue }
                    let storage = files(request.source)
                    try await preparation.background.run {
                        try storage.warmFirstPatch(
                            prepared,
                            registration: request.source.registration,
                        )
                    }
                } catch {
                    // Discovery retries missing comparisons. A failed warm
                    // leaves the comparison usable and the reader can retry.
                    if !Task.isCancelled {
                        diagnostics.record(.scanFailed, .zero)
                    }
                }
            }
        }
    }

    /// Shared jobs never carry a device token. Each caller verifies its own
    /// grant and registration after waiting, including for a failed read.
    private func prepare(
        _ request: PullPreparation.Request,
        on queue: PullCaptures,
    ) async throws -> PreparedPull {
        if let maintenance = preparation.maintenance {
            // A failed cleanup must not prevent a new capture. Its caller
            // receives the error. Readers only need to wait for Git to exit.
            _ = await maintenance.result
        }
        let summary = request.metadata.summary
        let transfer = PullPreparation.Transfer(
            registration: request.source.registration,
            comparisonKey: summary.comparisonKey,
        )
        while let active = preparation.active[transfer] {
            let result = try await active.value
            if result.pin.metadata == request.metadata {
                return result
            }
            // A description edit can arrive mid-fetch. Reuse the completed
            // Git input but capture the new focus and description separately.
        }
        try Task.checkCancellation()
        guard !isStopped, try pullSource(id: summary.id, token: nil) == request.source
        else { throw Access.stale }
        let files = files(request.source)
        let known = preparation.ready[request]
        let reads = pullWork
        let task = Task {
            defer { preparation.active[transfer] = nil }
            try Task.checkCancellation()
            let result: PreparedPull
            if let prepared = try await reads
                .run({ files.cached(request.metadata, comparison: known) }),
               prepared.pin.metadata == request.metadata
            {
                result = prepared
            } else {
                preparation.ready[request] = nil
                result = try await queue.run { try files.prepare(request.metadata) }
            }
            try Task.checkCancellation()
            let current = pullObservations[transfer.registration]?.metadata[summary.id.number]
            if current == request.metadata {
                preparation.ready[request] = result.comparison
            }
            return result
        }
        preparation.active[transfer] = task
        return try await task.value
    }

    /// For unlisted or incomplete stacks keep the targeted reader. An older
    /// observation must never become authoritative after a fetch suspends.
    func currentComparison(
        _ id: PullID,
        source: PullRepository,
        token: String?,
        fresh: Bool = false,
    ) async throws -> PreparedPull {
        preparation.readersOpening += 1
        preparation.opening[source.registration] = id.number
        defer {
            preparation.readersOpening -= 1
            if preparation.opening[source.registration] == id.number {
                preparation.opening[source.registration] = nil
            }
        }
        try await discoverForRead(id, source: source, token: token, fresh: fresh)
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
            let request = PullPreparation.Request(source: source, metadata: metadata)
            result = try await .success(prepare(request, on: preparation.foreground))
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
        try files(source).publish(prepared.comparison)
        if current == nil, latest?.latest?.issue == nil, metadata.issue == nil {
            pullObservations[source.registration]?.supplemental[id.number] = metadata
        }
        return prepared
    }
}

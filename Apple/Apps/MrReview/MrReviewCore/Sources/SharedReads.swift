import Foundation

/// Only side-effect-free reads may share a task. A disappearing window releases
/// its own waiter. The last waiter cancels the transport, and a late result cannot
/// satisfy a replacement read with the same key.
@MainActor
final class SharedReads<Key: Hashable & Sendable, Value: Sendable> {
    private struct Read {
        let id: UUID
        let task: Task<Void, Never>
        var waiters: [UUID: CheckedContinuation<Value, Error>]
    }

    private var active: [Key: Read] = [:]

    func value(
        _ key: Key,
        perform: @escaping @MainActor @Sendable () async throws -> Value,
    ) async throws -> Value {
        try Task.checkCancellation()
        let waiter = UUID()
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                if active[key] != nil {
                    active[key]?.waiters[waiter] = continuation
                    return
                }
                let id = UUID()
                let task = Task {
                    let result: Result<Value, Error>
                    do { result = try await .success(perform()) }
                    catch { result = .failure(error) }
                    guard active[key]?.id == id,
                          let read = active.removeValue(forKey: key) else { return }
                    for waiting in read.waiters.values {
                        waiting.resume(with: result)
                    }
                }
                active[key] = Read(id: id, task: task, waiters: [waiter: continuation])
            }
        } onCancel: {
            Task { @MainActor in
                guard let waiting = self.active[key]?.waiters.removeValue(forKey: waiter)
                else { return }
                waiting.resume(throwing: CancellationError())
                if self.active[key]?.waiters.isEmpty == true {
                    self.active.removeValue(forKey: key)?.task.cancel()
                }
            }
        }
    }

    func cancel() {
        let pending = active
        active.removeAll()
        for read in pending.values {
            read.task.cancel()
            for waiter in read.waiters.values {
                waiter.resume(throwing: CancellationError())
            }
        }
    }
}

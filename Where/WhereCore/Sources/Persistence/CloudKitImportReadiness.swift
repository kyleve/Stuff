import CoreData
import Foundation
import SwiftData

/// One observation belongs to one store opening. Region setup and recording discovery
/// can reuse its first successful import, even when it happened before either read.
@MainActor
public final class CloudKitImportReadiness: NSObject {
    public struct Timeout: LocalizedError {
        public init() {}

        public var errorDescription: String? {
            String(localized: .onboardingErrorCloudCheck)
        }
    }

    public enum Failure: LocalizedError {
        case unidentifiedStore
        case failedWithoutError

        public var errorDescription: String? {
            String(localized: .onboardingErrorCloudCheck)
        }
    }

    private typealias ImportResult = Result<Void, any Error>

    private struct StoreID: Hashable {
        let rawValue: String
    }

    /// A reader can leave while another reader still needs the same import.
    /// Only this reader's stream and timer end when it cancels or times out.
    @MainActor
    private final class ImportWait {
        private let stream: AsyncStream<ImportResult>
        private let continuation: AsyncStream<ImportResult>.Continuation

        init() {
            (stream, continuation) = AsyncStream.makeStream(
                of: ImportResult.self,
                bufferingPolicy: .bufferingOldest(1),
            )
        }

        func run(timeout: Duration) async -> ImportResult {
            let timer = Task { [continuation] in
                try await Task.sleep(for: timeout)
                continuation.finish()
            }
            defer {
                timer.cancel()
                continuation.finish()
            }
            var iterator = stream.makeAsyncIterator()
            return await iterator.next() ?? .failure(Timeout())
        }

        func resolve(_ result: ImportResult) {
            continuation.yield(result)
        }
    }

    private enum State {
        case idle
        case opening(since: Date, imports: [StoreID: ImportResult])
        case bound(since: Date, store: StoreID, pendingError: (any Error)?)
        case ready
        case invalidated
    }

    private var state = State.idle
    private var waiters: [ImportWait] = []
    private var timeout: Duration = .seconds(10)

    /// Start before opening the container. SwiftData can import while constructing it.
    public func start() {
        guard case .idle = state else { return }
        state = .opening(since: Date(), imports: [:])
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(eventChanged(_:)),
            name: NSPersistentCloudKitContainer.eventChangedNotification,
            object: nil,
        )
    }

    /// Where opens a single configuration. Its identifier comes from the actual
    /// container, so an event for another database in this process cannot release setup.
    public func bind(to store: SwiftDataStore) throws {
        let container = store.modelContainer
        guard case let .opening(since, imports) = state,
              container.configurations.count == 1,
              let configuration = container.configurations.first,
              let identifier = container.storeIdentifier(forConfigurationNamed: configuration.name),
              !identifier.isEmpty
        else {
            invalidate()
            throw Failure.unidentifiedStore
        }

        let storeID = StoreID(rawValue: identifier)
        switch imports[storeID] {
            case .success: markReady()
            case let .failure(error):
                state = .bound(since: since, store: storeID, pendingError: error)
            case nil:
                state = .bound(since: since, store: storeID, pendingError: nil)
        }
    }

    public func invalidate() {
        state = .invalidated
        NotificationCenter.default.removeObserver(self)
        resolveWaiters(.failure(CancellationError()))
    }

    /// Each reader can time out or cancel independently. Keep listening so a late
    /// import can satisfy Retry on this opening without waiting for another change.
    public func waitForImport() async throws {
        try Task.checkCancellation()
        switch state {
            case .ready: return
            case .idle, .opening: throw Failure.unidentifiedStore
            case .invalidated: throw CancellationError()
            case let .bound(since, store, pendingError):
                if let pendingError {
                    state = .bound(since: since, store: store, pendingError: nil)
                    throw pendingError
                }
        }

        let wait = ImportWait()
        waiters.append(wait)
        defer { waiters.removeAll { $0 === wait } }

        let result = await wait.run(timeout: timeout)
        try Task.checkCancellation()
        // The store can retire after queuing success but before this reader resumes.
        if case .invalidated = state {
            throw CancellationError()
        }
        try result.get()
    }

    @objc private nonisolated func eventChanged(_ notification: Notification) {
        guard let event = notification
            .userInfo?[NSPersistentCloudKitContainer.eventNotificationUserInfoKey]
            as? NSPersistentCloudKitContainer.Event
        else { return }
        Task { @MainActor [weak self] in
            self?.receive(
                type: event.type,
                storeIdentifier: event.storeIdentifier,
                startDate: event.startDate,
                endDate: event.endDate,
                succeeded: event.succeeded,
                error: event.error,
            )
        }
    }

    func receive(
        type: NSPersistentCloudKitContainer.EventType,
        storeIdentifier: String,
        startDate: Date,
        endDate: Date?,
        succeeded: Bool,
        error: (any Error)?,
    ) {
        guard type == .import, endDate != nil else { return }
        let result: ImportResult = succeeded ? .success(()) :
            .failure(error ?? Failure.failedWithoutError)
        let storeID = StoreID(rawValue: storeIdentifier)
        // Reopening the same file after an account change keeps the store identifier.
        // An import begun before this opening can finish after the new observer starts.
        switch state {
            case .idle, .ready, .invalidated: return
            case let .opening(since, imports):
                guard startDate >= since else { return }
                if case .success = imports[storeID] {
                    return
                }
                var imports = imports
                imports[storeID] = result
                state = .opening(since: since, imports: imports)
            case let .bound(since, store, _):
                guard startDate >= since, storeID == store else { return }
                switch result {
                    case .success: markReady()
                    case let .failure(error):
                        state = .bound(
                            since: since,
                            store: store,
                            pendingError: waiters.isEmpty ? error : nil,
                        )
                        resolveWaiters(result)
                }
        }
    }

    private func markReady() {
        state = .ready
        NotificationCenter.default.removeObserver(self)
        resolveWaiters(.success(()))
    }

    private func resolveWaiters(_ result: ImportResult) {
        for waiter in waiters {
            waiter.resolve(result)
        }
        waiters.removeAll()
    }

    #if DEBUG
        @_spi(Testing)
        public convenience init(testingTimeout: Duration) {
            self.init()
            timeout = testingTimeout
        }
    #endif
}

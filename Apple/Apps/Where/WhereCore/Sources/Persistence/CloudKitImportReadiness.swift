import CoreData
import Foundation
import Observation
import SwiftData

/// The latest attempts observed during this store opening. A completed operation
/// covers the store as a whole and says nothing about a particular edit.
public struct CloudSyncActivity: Sendable {
    public enum Attempt: Sendable {
        case started(Date)
        case completed(Date)
        case failed(Date, any Error)
    }

    public let download: Attempt?
    public let upload: Attempt?

    public init(download: Attempt?, upload: Attempt?) {
        self.download = download
        self.upload = upload
    }
}

/// Region setup and recording discovery share the first successful import.
/// Settings keeps following both directions until this opening retires.
@MainActor
@Observable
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

    private struct Event {
        struct ID: Hashable {
            let value: UUID
        }

        let id: ID
        let start: Date
        let attempt: CloudSyncActivity.Attempt

        var result: ImportResult? {
            switch attempt {
                case .started: nil
                case .completed: .success(())
                case let .failed(_, error): .failure(error)
            }
        }

        func supersedes(_ previous: Event?) -> Bool {
            guard let previous else { return true }
            if previous.id == id {
                return previous.result == nil && result != nil
            }
            // A slow failure can arrive after the retry has already succeeded.
            return start > previous.start
        }
    }

    private struct StoreProgress {
        var download: Event?
        var upload: Event?
        var readiness: ImportResult?

        @discardableResult
        mutating func record(
            _ event: Event,
            type: NSPersistentCloudKitContainer.EventType,
        ) -> ImportResult? {
            if type == .export {
                if event.supersedes(upload) {
                    upload = event
                }
                return nil
            }

            if event.supersedes(download) {
                download = event
            }
            // Settings shows a later failure. Discovery can still use the first
            // success, even if both arrived before we knew the store ID.
            if case .success = readiness {
                return nil
            }
            guard let result = event.result else { return nil }
            readiness = result
            return result
        }
    }

    private enum State {
        case idle
        case opening(since: Date, stores: [StoreID: StoreProgress])
        case bound(since: Date, store: StoreID, progress: StoreProgress)
        case invalidated
    }

    private var state = State.idle
    @ObservationIgnored private var waiters: [ImportWait] = []
    @ObservationIgnored private var timeout: Duration = .seconds(10)

    /// A matched store can have no attempts yet. Until we identify it, even
    /// the presence of an attempt in the opening buffer tells us nothing.
    public var activity: CloudSyncActivity? {
        guard case let .bound(_, _, progress) = state else { return nil }
        return CloudSyncActivity(
            download: progress.download?.attempt,
            upload: progress.upload?.attempt,
        )
    }

    /// Start before opening the container. SwiftData can import while constructing it.
    public func start() {
        guard case .idle = state else { return }
        state = .opening(since: Date(), stores: [:])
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
        guard case let .opening(since, stores) = state,
              container.configurations.count == 1,
              let configuration = container.configurations.first,
              let identifier = container.storeIdentifier(forConfigurationNamed: configuration.name),
              !identifier.isEmpty
        else {
            invalidate()
            throw Failure.unidentifiedStore
        }

        let storeID = StoreID(rawValue: identifier)
        state = .bound(since: since, store: storeID, progress: stores[storeID] ?? StoreProgress())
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
            case .idle, .opening: throw Failure.unidentifiedStore
            case .invalidated: throw CancellationError()
            case let .bound(since, store, progress):
                switch progress.readiness {
                    case .success: return
                    case let .failure(error):
                        var progress = progress
                        progress.readiness = nil
                        state = .bound(since: since, store: store, progress: progress)
                        throw error
                    case nil: break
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
                identifier: event.identifier,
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
        identifier: UUID,
        storeIdentifier: String,
        startDate: Date,
        endDate: Date?,
        succeeded: Bool,
        error: (any Error)?,
    ) {
        guard type == .import || type == .export else { return }
        let attempt: CloudSyncActivity.Attempt = if let endDate {
            succeeded ? .completed(endDate) :
                .failed(endDate, error ?? Failure.failedWithoutError)
        } else {
            .started(startDate)
        }
        let event = Event(id: .init(value: identifier), start: startDate, attempt: attempt)
        let storeID = StoreID(rawValue: storeIdentifier)
        // Reopening the same file after an account change keeps the store identifier.
        // An import begun before this opening can finish after the new observer starts.
        switch state {
            case .idle, .invalidated: return
            case let .opening(since, stores):
                guard startDate >= since else { return }
                var stores = stores
                stores[storeID, default: StoreProgress()].record(event, type: type)
                state = .opening(since: since, stores: stores)
            case let .bound(since, store, progress):
                guard startDate >= since, storeID == store else { return }
                var progress = progress
                let result = progress.record(event, type: type)
                if case .failure = result, !waiters.isEmpty {
                    progress.readiness = nil
                }
                state = .bound(since: since, store: store, progress: progress)
                if let result {
                    resolveWaiters(result)
                }
        }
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

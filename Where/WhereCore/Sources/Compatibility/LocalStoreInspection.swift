import Foundation
import Observation
import Synchronization

/// The caller has to establish each part independently. In particular, neither an
/// opening ID nor a path identifies the same copy of a file across launches.
struct LocalStoreBinding: Equatable, Sendable {
    struct StoreID: Equatable, Sendable {
        let value = UUID()
    }

    enum Environment: Hashable, Sendable {
        case development
        case production
    }

    struct Origin: Hashable {
        let domain: DataCompatibilityDomain
        let environment: Environment
    }

    let domain: DataCompatibilityDomain
    let installation: RecordingDeviceID
    let store: StoreID
    let environment: Environment
}

/// The caller must supply positive evidence of ownership, including withdrawal
/// status. The shipping App Group receipt alone cannot construct this evidence.
enum LocalStoreEvidence: Sendable {
    case unverified
    case withdrawn
    case verified(LocalStoreBinding, DataModelVersion)

    func validate(for expected: LocalStoreBinding, reader: DataModelVersion) throws {
        guard case let .verified(binding, minimum) = self,
              binding.domain.isValid, binding == expected
        else {
            throw DataCompatibilityFailure
                .verificationRequired(DataCompatibilityTransportError.accountChanged)
        }
        guard minimum <= reader else {
            throw DataCompatibilityFailure.updateRequired(minimum, reason: minimum.changeReason)
        }
    }
}

#if DEBUG
    /// One gate per isolated opening. A journal can retain its store across a
    /// rescan, so revocation must also reach calls already inside that store.
    final class LocalStoreAccess: Sendable {
        final class Attempt: Sendable {}

        private enum State {
            case suspended(Attempt)
            case active(Permit)
            case retired
        }

        final class Permit: Sendable {
            let snapshot: StoreCompatibilitySnapshot
            fileprivate init(snapshot: StoreCompatibilitySnapshot) {
                self.snapshot = snapshot
            }
        }

        private let state = Mutex(State.suspended(Attempt()))
        private let onFailure: @MainActor @Sendable (StoreRecordCompatibilityError) -> Void

        init(onFailure: @escaping @MainActor @Sendable (StoreRecordCompatibilityError) -> Void) {
            self.onFailure = onFailure
        }

        @discardableResult
        func suspend() -> Attempt {
            let attempt = Attempt()
            state.withLock {
                if case .retired = $0 {
                    return
                }
                $0 = .suspended(attempt)
            }
            return attempt
        }

        func isCurrent(_ attempt: Attempt) -> Bool {
            state.withLock {
                guard case let .suspended(pending) = $0 else { return false }
                return pending === attempt
            }
        }

        func activate(_ snapshot: StoreCompatibilitySnapshot, for attempt: Attempt) -> Bool {
            state.withLock {
                guard case let .suspended(pending) = $0, pending === attempt else { return false }
                $0 = .active(Permit(snapshot: snapshot))
                return true
            }
        }

        func retire() {
            state.withLock { $0 = .retired }
        }

        var isActive: Bool {
            state.withLock {
                switch $0 {
                    case .active: true
                    case .suspended, .retired: false
                }
            }
        }

        func capture(for openingID: WhereStoreOpeningID) throws -> Operation {
            try state.withLock {
                guard case let .active(permit) = $0, permit.snapshot.openingID == openingID else {
                    throw DataCompatibilityFailure.verificationRequired(
                        DataCompatibilityTransportError.accountChanged,
                    )
                }
                return Operation(access: self, permit: permit)
            }
        }

        struct Operation: Sendable {
            fileprivate let access: LocalStoreAccess
            fileprivate let permit: Permit

            func checkGeneration(_ generation: WhereDataGenerationID) throws {
                guard permit.snapshot.generationID == generation else {
                    throw RecordingPersistenceError.dataGenerationChanged
                }
            }

            func check() throws {
                guard try access.capture(for: permit.snapshot.openingID).permit === permit else {
                    throw DataCompatibilityFailure.verificationRequired(
                        DataCompatibilityTransportError.accountChanged,
                    )
                }
            }

            /// Close synchronously even if a feature catches the error. Never wait
            /// for session shutdown while the store's exclusive operation is held.
            func reject(_ error: any Error) {
                guard let incompatibility = error as? StoreRecordCompatibilityError else { return }
                let closed = access.state.withLock {
                    guard case let .active(current) = $0, current === permit else { return false }
                    $0 = .retired
                    return true
                }
                if closed {
                    // The notification must not inherit the writer's task-local
                    // transaction. A callback can run after its peer is gone.
                    Task.detached { await access.onFailure(incompatibility) }
                }
            }
        }
    }

    /// A process-owned candidate for synthetic stores only. No path here can
    /// choose a production opening, write a shared receipt or start a transfer.
    @MainActor
    @Observable
    final class LocalStoreInspection {
        let binding: LocalStoreBinding
        let evidence: LocalStoreEvidence
        let access: LocalStoreAccess
        private let allowTemporaryFile: Bool
        private let open: @MainActor () async throws -> SwiftDataStore
        private let afterScan: @MainActor () async throws -> Void
        private var store: SwiftDataStore?
        private(set) var retired = false
        private(set) var snapshot: StoreCompatibilitySnapshot?

        var isActive: Bool {
            snapshot != nil && access.isActive
        }

        init(
            binding: LocalStoreBinding,
            evidence: LocalStoreEvidence,
            allowTemporaryFile: Bool,
            open: @escaping @MainActor () async throws -> SwiftDataStore,
            afterScan: @escaping @MainActor () async throws -> Void,
            onFailure: @escaping @MainActor @Sendable (StoreRecordCompatibilityError) -> Void,
        ) {
            self.binding = binding
            self.evidence = evidence
            self.allowTemporaryFile = allowTemporaryFile
            self.open = open
            self.afterScan = afterScan
            access = LocalStoreAccess(onFailure: onFailure)
        }

        isolated deinit { access.retire() }

        func suspend() {
            access.suspend()
            snapshot = nil
        }

        func retire() {
            access.retire()
            retired = true
            store = nil
            snapshot = nil
        }

        /// Deliver the verdict synchronously with activation. A superseded
        /// attempt owns neither admission nor failure presentation.
        func inspect(
            reader: DataModelVersion,
            publish: (Result<Void, any Error>) -> Void,
        ) async {
            guard !retired else { return }
            let current = access.suspend()
            snapshot = nil
            do {
                try Task.checkCancellation()
                try evidence.validate(for: binding, reader: reader)
                let opening: SwiftDataStore
                if let store {
                    opening = store
                } else {
                    opening = try await open()
                    guard access.isCurrent(current) else { return }
                    try await opening.attachLocalAccess(
                        access,
                        allowTemporaryFile: allowTemporaryFile,
                    )
                    guard access.isCurrent(current) else { return }
                    store = opening
                }

                func scan() async throws -> StoreCompatibilitySnapshot {
                    try Task.checkCancellation()
                    let snapshot = try await opening.inspectCompatibility()
                    guard access.isCurrent(current) else { throw CancellationError() }
                    try await afterScan()
                    return snapshot
                }
                let result: StoreCompatibilitySnapshot
                do {
                    result = try await scan()
                } catch RecordingPersistenceError.dataGenerationChanged,
                   WhereStoreReadConflictError.changedDuringTransaction
                {
                    guard access.isCurrent(current) else { return }
                    result = try await scan()
                }
                try Task.checkCancellation()
                guard access.isCurrent(current), result.openingID == store?.openingID,
                      access.activate(result, for: current) else { return }
                snapshot = result
                publish(.success(()))
            } catch {
                guard access.isCurrent(current) else { return }
                publish(.failure(Task.isCancelled ? CancellationError() : error))
            }
        }
    }
#endif

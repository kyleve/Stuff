import Foundation
import LifecycleKit
import PeriscopeCore
@_spi(Testing) import WhereCore
@testable import WhereUI

@MainActor
final class CompatibilityWorkHold {
    private var continuation: CheckedContinuation<Void, Never>?
    var isWaiting: Bool {
        continuation != nil
    }

    func wait() async {
        await withCheckedContinuation { continuation = $0 }
    }

    func release() {
        continuation?.resume()
        continuation = nil
    }
}

@MainActor
final class CompatibilityPollClock {
    private var continuation: AsyncStream<Void>.Continuation?
    private(set) var intervals: [Duration] = []

    func wait(_ interval: Duration) async throws {
        // Cancelling a timer finishes its stream. Each replacement needs its own.
        let (stream, continuation) = AsyncStream<Void>.makeStream()
        self.continuation = continuation
        intervals.append(interval)
        for await _ in stream {
            try Task.checkCancellation()
            return
        }
        throw CancellationError()
    }

    func tick() {
        continuation?.yield()
    }
}

actor LaunchCompatibilityTransport: DataCompatibilityTransport {
    var version: DataModelVersion
    private var firstLookup: CompatibilityWorkHold?
    private var domainError: DataCompatibilityTransportError?
    private(set) var lookups = 0
    private(set) var reads = 0
    private(set) var advances = 0
    private var firstRead: CompatibilityWorkHold?
    private var readError: DataCompatibilityTransportError?
    static let originalDomain = DataCompatibilityDomain.cloud(.init(
        containerIdentifier: "iCloud.test",
        userRecordName: "launch-test",
    ))
    private var currentDomain = LaunchCompatibilityTransport.originalDomain
    private nonisolated let stream: AsyncStream<Void>
    private nonisolated let continuation: AsyncStream<Void>.Continuation

    init(version: Int, firstRead: CompatibilityWorkHold? = nil) {
        self.version = .init(rawValue: version)
        self.firstRead = firstRead
        (stream, continuation) = AsyncStream.makeStream(bufferingPolicy: .bufferingNewest(1))
    }

    func changeDomain(_ domain: DataCompatibilityDomain) {
        currentDomain = domain
        continuation.yield()
    }

    func setVersion(_ value: Int) {
        version = .init(rawValue: value)
    }

    func setReadError(_ error: DataCompatibilityTransportError?) {
        readError = error
    }

    func holdIdentity(_ hold: CompatibilityWorkHold, error: DataCompatibilityTransportError?) {
        firstLookup = hold
        domainError = error
    }

    func domain() async throws -> DataCompatibilityDomain {
        lookups += 1
        let captured = currentDomain
        let hold = firstLookup
        firstLookup = nil
        await hold?.wait()
        if let domainError {
            throw domainError
        }
        return captured
    }

    func read(domain _: DataCompatibilityDomain) async throws -> PersistedDataModelVersion? {
        reads += 1
        let hold = firstRead
        firstRead = nil
        await hold?.wait()
        if let readError {
            throw readError
        }
        return .init(version: version, revision: String(version.rawValue))
    }

    func advance(
        domain _: DataCompatibilityDomain,
        from _: PersistedDataModelVersion?,
        to version: DataModelVersion,
    ) async throws -> PersistedDataModelVersion {
        advances += 1
        self.version = max(self.version, version)
        return .init(version: self.version, revision: String(self.version.rawValue))
    }

    nonisolated func accountChanges() -> AsyncStream<Void> {
        stream
    }
}

/// Keeps the recovery drive alive after it publishes ready, including across cancellation.
@MainActor
final class CompatibilityRecoveryHold: LifecycleStep {
    // This teardown ID is unused in the launch plan to which the test appends this step.
    let id = LaunchStepID.suspendCompatibility
    private var runs = 0
    private var continuation: CheckedContinuation<Void, Never>?

    var isWaiting: Bool {
        continuation != nil
    }

    func run(_: WhereSession, _: LifecycleStepContext) async {
        runs += 1
        guard runs == 2 else { return }
        await withCheckedContinuation { continuation = $0 }
    }

    func release() {
        continuation?.resume()
        continuation = nil
    }
}

@MainActor
final class LaunchCompatibilityReceipt: DataCompatibilityReceiptStoring {
    var value: DataCompatibilityReceipt?
    private(set) var saves = 0
    func load() throws -> DataCompatibilityReceipt? {
        value
    }

    func save(_ receipt: DataCompatibilityReceipt) throws {
        saves += 1
        value = receipt
    }
}

/// A single synthetic history. Core owns the store being inspected. Preparing services over
/// another store would exercise the launch steps against a different view of the data.
@MainActor
final class LocalLaunchInspection {
    let remote = ScriptedStoreRemoteChangeSource()
    private(set) weak var coordinator: DataCompatibilityCoordinator?
    weak var store: SwiftDataStore?
    var seed: @MainActor (SwiftDataStore) async throws -> Void = { _ in }
    var afterScan: @MainActor () async throws -> Void = {}
    var scans = 0
    private(set) var requests = 0
    private var opening: Task<SwiftDataStore, any Error>?

    /// Two checks of this fixture must share the opening. Each scripted source
    /// has just one consumer, and a late opener must not replace the admitted store.
    private func prepare(_ harness: CompatibilityLaunchHarness) async throws -> SwiftDataStore {
        requests += 1
        if let store {
            return store
        }
        if let opening {
            return try await opening.value
        }
        let task = Task {
            let prepared = try await harness.openStore(inspecting: self)
            try await seed(prepared)
            store = prepared
            return prepared
        }
        opening = task
        defer { opening = nil }
        return try await task.value
    }

    func install(
        on coordinator: DataCompatibilityCoordinator,
        harness: CompatibilityLaunchHarness,
    ) {
        self.coordinator = coordinator
        harness.inspection = self
        coordinator.enableLocalInspection(
            domain: LaunchCompatibilityTransport.originalDomain,
            installation: InstallationRecordingContext.testing.currentDevice.id,
            minimum: .init(rawValue: 6),
            open: { try await self.prepare(harness) },
            afterScan: {
                self.scans += 1
                try await self.afterScan()
            },
        )
    }
}

/// Creates services only when the real launch asks, and retains only weak store references.
@MainActor
final class CompatibilityLaunchHarness {
    final class StoreReference {
        weak var store: SwiftDataStore?
        init(_ store: SwiftDataStore) {
            self.store = store
        }
    }

    var holdNextOpen = false
    private var opening: CheckedContinuation<Void, Never>?
    var isOpening: Bool {
        opening != nil
    }

    func releaseOpen() {
        opening?.resume(); opening = nil
    }

    var inspection: LocalLaunchInspection?
    var serviceCreations = 0
    var sessionStarts = 0
    var opens = 0
    var discoveries = 0
    var initialAuthorization = LocationAuthorizationStatus.always
    var stores: [StoreReference] = []
    var source = CompatibilityLocationSource()

    func makeLocationSource() -> CompatibilityLocationSource {
        source = CompatibilityLocationSource(status: initialAuthorization)
        return source
    }

    func openStore(inspecting local: LocalLaunchInspection? = nil) async throws -> SwiftDataStore {
        opens += 1
        let store: SwiftDataStore = if let local {
            try SwiftDataStore.inMemory(remoteChangeSource: local.remote)
        } else {
            try SwiftDataStore.inMemory()
        }
        stores.append(StoreReference(store))
        if holdNextOpen {
            holdNextOpen = false
            await withCheckedContinuation { opening = $0 }
        }
        return store
    }
}

@MainActor
final class CompatibilityLaunchBootstrap: WhereScopeAssembling {
    let harness: CompatibilityLaunchHarness
    let context: any InstallationRecordingContextStoring
    private let location: InstallationLocation?
    private var prepared: SwiftDataStore?

    init(
        harness: CompatibilityLaunchHarness,
        context: any InstallationRecordingContextStoring,
        location: InstallationLocation? = nil,
    ) {
        self.harness = harness
        self.context = context
        self.location = location
    }

    func discoverOnboardingRegions() async throws -> OnboardingRegionState {
        if let inspection = harness.inspection {
            guard let store = inspection.store else { throw CancellationError() }
            return try await store.onboardingRegionState()
        }
        if let prepared {
            return try await prepared.onboardingRegionState()
        }
        let store = try await harness.openStore()
        prepared = store
        return try await store.onboardingRegionState()
    }

    func makeServices() async throws -> WhereServices {
        let store: SwiftDataStore
        if let inspection = harness.inspection {
            guard let admitted = inspection.store else { throw CancellationError() }
            store = admitted
        } else if let prepared {
            store = prepared
            self.prepared = nil
        } else {
            store = try await harness.openStore()
        }
        harness.serviceCreations += 1
        let installation = try context.resolve()
        let coordinator = harness.inspection?.coordinator
        let admission = try coordinator?.requireAccess()
        return WhereServices.forTesting(
            store: store,
            locationSource: location?.source ?? harness.source,
            installationContext: installation,
            updateShareAuthor: { @MainActor generation in
                guard let coordinator, let admission else { return }
                try coordinator.updateShareAuthor(
                    deviceID: installation.currentDevice.id,
                    generationID: generation,
                    admission: admission,
                )
            },
        )
    }

    func discoverRecordingDevices() async throws -> [RecordingDevice] {
        harness.discoveries += 1
        return []
    }

    func makeLogStore() async throws -> PeriscopeStore? {
        nil
    }
}

/// Permission and physical acquisition are observable without using CoreLocation.
@MainActor
final class CompatibilityLocationSource: LocationSource {
    private let scripted: ScriptedLocationSource
    private(set) var starts = 0
    private(set) var stops = 0
    var holdNextStop: CompatibilityWorkHold?
    var polledAuthorization: LocationAuthorizationStatus?
    private(set) var permissionRequests = 0
    var nextPermissionDecision: (@MainActor () async -> LocationAuthorizationStatus)?

    init(status: LocationAuthorizationStatus = .always) {
        scripted = ScriptedLocationSource(authorizationStatus: status)
    }

    nonisolated var sampleStream: AsyncStream<LiveLocationObservation> {
        scripted.sampleStream
    }

    nonisolated var authorizationUpdates: AsyncStream<LocationAuthorizationStatus> {
        scripted.authorizationUpdates
    }

    func emit(_ sample: LocationSample) {
        scripted.emit(sample)
    }

    func start() async {
        starts += 1
    }

    func stop() async {
        stops += 1
        let hold = holdNextStop
        holdNextStop = nil
        await hold?.wait()
    }

    func requestCurrentLocation() async -> CurrentLocationResult {
        await scripted
            .requestCurrentLocation()
    }

    func currentAuthorization() async -> LocationAuthorizationStatus {
        if let polledAuthorization {
            return polledAuthorization
        }
        return await scripted.currentAuthorization()
    }

    func requestPermission() async throws {
        permissionRequests += 1
        let decision = nextPermissionDecision
        nextPermissionDecision = nil
        let status = await decision?() ?? .always
        scripted.emitAuthorization(status)
        if status.isDenied {
            throw LocationPermissionDeniedError(reason: status == .denied ? .denied : .restricted)
        }
    }
}

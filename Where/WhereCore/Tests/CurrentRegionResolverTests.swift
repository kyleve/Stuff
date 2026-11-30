import Foundation
import RegionKit
import Testing
@_spi(Testing) @testable import WhereCore

struct CurrentRegionResolverTests {
    private let now = Date(timeIntervalSinceReferenceDate: 10000)

    @Test func freshConfidentFixResolvesTrackedRegion() async throws {
        let services = try await authorizedServices(sample: sample())

        #expect(await services.currentRegion.resolve(now: now) == .resolved(.california))
    }

    @Test func preciseOffshoreFixResolvesUsingTheTrackingBoundary() async throws {
        let source = ScriptedLocationSource()
        source.setNextRequestedLocation(sample(
            accuracy: 30,
            coordinate: .init(latitude: 40.998, longitude: -73.066),
        ))
        let services = try WhereServices.forTesting(
            store: SwiftDataStore.inMemory(),
            locationSource: source,
            attributor: RegionAttributor(for: [.newYork]),
        )
        try await services.ingestor.authorizeRecording()
        #expect(await services.currentRegion.resolve(now: now) == .resolved(.newYork))
    }

    @Test(
        .timeLimit(.minutes(1)),
    ) func backgroundVisitConfirmsUntrackedOntarioAndKeepsItsCardForForeground() async throws {
        let source = ScriptedLocationSource()
        let preferences = WherePreferences(store: InMemoryKeyValueStore())
        preferences.locationWelcomeHistory = .init(lastRegion: .newYork)
        preferences.arrivalNotificationsEnabled = true
        let scheduler = CapturingWelcomeScheduler()
        let activity = RegionArrivalNotificationActivity()
        activity.update(.background)
        let clock = now
        let services = try WhereServices.forTesting(
            store: SwiftDataStore.inMemory(),
            locationSource: source,
            preferences: preferences,
            attributor: RegionAttributor(for: [.newYork]),
            arrivalScheduler: scheduler,
            arrivalActivity: activity,
            now: { clock },
        )
        let toronto = Coordinate(latitude: 43.65, longitude: -79.38)
        let current = sample(coordinate: toronto)
        source.setNextRequestedLocation(current)
        let visit = LocationSample(
            timestamp: now.addingTimeInterval(-90),
            coordinate: toronto,
            horizontalAccuracy: 25,
            source: .gpsVisit,
        )
        // The launch callback is buffered before profile registration opens recording.
        source.emit(visit, visit: .ongoing(arrival: visit.timestamp))
        try await services.recording.register(authorization: .always)
        source.emit(current) // Core Location also streams the reply to the bounded request.
        var submitted = scheduler.submissions.makeAsyncIterator()
        let arrival = try #require(await submitted.next())
        #expect(arrival.region == .ontario)
        let id = arrival.id
        activity.update(.active)
        #expect(await services.currentRegion.resolve(now: now) == .resolved(.ontario))
        #expect(await services.regionArrivals.pendingCard?.id == id)
        await services.regionArrivals.dismissCard(id: id)
        #expect(await services.regionArrivals.pendingCard == nil)
        await services.shutdown()
    }

    @Test func exactlyOneKilometerIsAccepted() async throws {
        let services = try await authorizedServices(
            sample: sample(accuracy: 1000),
            boundaryDistance: 1001,
        )

        #expect(await services.currentRegion.resolve(now: now) == .resolved(.california))
    }

    @Test func accuracyAboveOneKilometerIsRejected() async throws {
        let services = try await authorizedServices(sample: sample(accuracy: 1001))

        #expect(
            await services.currentRegion.resolve(now: now)
                == .unavailable(.excessiveUncertainty),
        )
    }

    @Test func negativeAccuracyIsInvalid() async throws {
        let services = try await authorizedServices(sample: sample(accuracy: -1))

        #expect(await services.currentRegion.resolve(now: now) == .unavailable(.invalidFix))
    }

    @Test func fixOlderThanSixtySecondsIsStale() async throws {
        let services = try await authorizedServices(
            sample: sample(timestamp: now.addingTimeInterval(-61)),
        )

        #expect(await services.currentRegion.resolve(now: now) == .unavailable(.staleFix))
    }

    @Test func fixExactlySixtySecondsOldIsAccepted() async throws {
        let services = try await authorizedServices(
            sample: sample(timestamp: now.addingTimeInterval(-60)),
        )

        #expect(await services.currentRegion.resolve(now: now) == .resolved(.california))
    }

    @Test func uncertaintyThatReachesBoundaryIsRejected() async throws {
        let services = try await authorizedServices(
            sample: sample(accuracy: 500),
            boundaryDistance: 500,
        )

        #expect(
            await services.currentRegion.resolve(now: now)
                == .unavailable(.boundaryUncertainty),
        )
    }

    @Test(arguments: [
        CanadianAttributionFixture.ontarioSide,
        CanadianAttributionFixture.quebecSide,
    ])
    func trackedProvinceEdgeIsUncertainOnEitherSide(nearEdge: Coordinate) async throws {
        let fixture = CanadianAttributionFixture.self
        let source = ScriptedLocationSource()
        source.setNextRequestedLocation(sample(accuracy: 200, coordinate: nearEdge))
        let services = try WhereServices.forTesting(
            store: SwiftDataStore.inMemory(),
            locationSource: source,
            attributor: fixture.bothProvinces,
        )
        try await services.ingestor.authorizeRecording()
        #expect(await services.currentRegion
            .resolve(now: now) == .unavailable(.boundaryUncertainty))
    }

    @Test func untrackedQuebecNearTheOntarioBorderRemainsUncertain() async throws {
        let fixture = CanadianAttributionFixture.self
        let source = ScriptedLocationSource()
        source.setNextRequestedLocation(sample(
            accuracy: 200,
            coordinate: fixture.quebecSide,
        ))
        let services = try WhereServices.forTesting(
            store: SwiftDataStore.inMemory(),
            locationSource: source,
            attributor: fixture.ontarioOnly,
        )
        try await services.ingestor.authorizeRecording()
        #expect(await services.currentRegion
            .resolve(now: now) == .unavailable(.boundaryUncertainty))
    }

    @Test func identifiedRegionOutsideTrackedRegionsIsResolved() async throws {
        let services = try await authorizedServices(sample: sample(), region: .other)

        #expect(
            await services.currentRegion.resolve(now: now) == .resolved(.california),
        )
    }

    @Test(
        arguments: [
            CurrentLocationResult.UnavailableReason.preciseLocationDisabled,
            .providerFailure,
            .timeout,
            .cancellation,
            .authorizationUnavailable(.denied),
        ],
    )
    func locationFailureIsPreserved(
        reason: CurrentLocationResult.UnavailableReason,
    ) async throws {
        let services = try await authorizedServices(result: .unavailable(reason))

        #expect(
            await services.currentRegion.resolve(now: now)
                == .unavailable(.location(reason)),
        )
    }

    @Test func inactiveRecordingDoesNotRequestAWelcomeRegion() async throws {
        let source = ScriptedLocationSource()
        source.setNextRequestedLocation(sample())
        let services = try WhereServices.forTesting(
            store: SwiftDataStore.inMemory(),
            locationSource: source,
            attributor: FixedRegionAttributor(),
        )

        #expect(
            await services.currentRegion.resolve(now: now)
                == .unavailable(.recordingInactive),
        )
    }

    @Test func authorizationRevokedDuringFixRequestDoesNotResolveARegion() async throws {
        let source = GatedWelcomeLocationSource()
        let services = try WhereServices.forTesting(
            store: SwiftDataStore.inMemory(),
            locationSource: source,
            attributor: FixedRegionAttributor(),
        )
        try await services.ingestor.authorizeRecording()
        let resolution = Task { await services.currentRegion.resolve(now: now) }
        await source.waitUntilRequested()

        await services.ingestor.revokeRecordingAuthorization()
        await source.resolve(with: .success(sample()))

        #expect(await resolution.value == .unavailable(.recordingInactive))
    }

    @Test func losingWhenInUsePermissionRejectsAnOutstandingForegroundFix() async throws {
        let source = GatedWelcomeLocationSource()
        let services = try WhereServices.forTesting(
            store: SwiftDataStore.inMemory(),
            locationSource: source,
            attributor: FixedRegionAttributor(),
        )
        try await services.recording.register(authorization: .whenInUse)
        let resolution = Task { await services.currentRegion.resolve(now: now) }
        await source.waitUntilRequested()
        try await services.recording.reconcile(authorization: .denied)
        await source.resolve(with: .success(sample()))
        #expect(await resolution.value == .unavailable(.location(.cancellation)))
        await services.shutdown()
    }

    private func authorizedServices(
        sample: LocationSample,
        boundaryDistance: Double = 10000,
        region: Region = .california,
    ) async throws -> WhereServices {
        try await authorizedServices(
            result: .success(sample),
            boundaryDistance: boundaryDistance,
            region: region,
        )
    }

    private func authorizedServices(
        result: CurrentLocationResult,
        boundaryDistance: Double = 10000,
        region: Region = .california,
    ) async throws -> WhereServices {
        let source = ScriptedLocationSource()
        source.setNextRequestedLocationResult(result)
        let services = try WhereServices.forTesting(
            store: SwiftDataStore.inMemory(),
            locationSource: source,
            attributor: FixedRegionAttributor(
                region: region,
                boundaryDistance: boundaryDistance,
            ),
        )
        try await services.ingestor.authorizeRecording()
        return services
    }

    private func sample(
        timestamp: Date? = nil,
        accuracy: Double = 5,
        coordinate: Coordinate = Coordinate(latitude: 37.7749, longitude: -122.4194),
    ) -> LocationSample {
        LocationSample(
            timestamp: timestamp ?? now,
            coordinate: coordinate,
            horizontalAccuracy: accuracy,
            source: .gpsSignificantChange,
        )
    }
}

private struct FixedRegionAttributor: RegionAttributing {
    let region: Region
    let boundaryDistance: Double?

    init(region: Region = .california, boundaryDistance: Double? = 10000) {
        self.region = region
        self.boundaryDistance = boundaryDistance
    }

    var loadedRegions: [Region] {
        region == .other ? [] : [region]
    }

    func region(at _: Coordinate) -> Region {
        region
    }

    func distanceToBoundary(of _: Region, from _: Coordinate) -> Double? {
        boundaryDistance
    }
}

private actor GatedWelcomeLocationSource: LocationSource {
    nonisolated let sampleStream = AsyncStream<LiveLocationObservation> { $0.finish() }
    nonisolated let authorizationUpdates = AsyncStream<LocationAuthorizationStatus> { $0.finish() }

    private var requestContinuation: CheckedContinuation<CurrentLocationResult, Never>?
    private var requestWaiters: [CheckedContinuation<Void, Never>] = []
    private var didRequest = false

    func start() async {}
    func stop() async {}

    func requestCurrentLocation() async -> CurrentLocationResult {
        didRequest = true
        for waiter in requestWaiters {
            waiter.resume()
        }
        requestWaiters.removeAll()
        return await withCheckedContinuation { requestContinuation = $0 }
    }

    func currentAuthorization() async -> LocationAuthorizationStatus {
        .always
    }

    func requestPermission() async throws {}

    func waitUntilRequested() async {
        guard didRequest == false else { return }
        await withCheckedContinuation { requestWaiters.append($0) }
    }

    func resolve(with result: CurrentLocationResult) {
        requestContinuation?.resume(returning: result)
        requestContinuation = nil
    }
}

private struct CapturingWelcomeScheduler: RegionArrivalNotificationScheduling {
    private let stream = AsyncStream<RegionArrival>.makeStream()
    var submissions: AsyncStream<RegionArrival> {
        stream.stream
    }

    func isAuthorized() async -> Bool {
        true
    }

    func postWelcome(_ arrival: RegionArrival) async throws {
        stream.continuation.yield(arrival)
    }
}

import Foundation
import RegionKit
import TestHostSupport
import Testing
@_spi(Testing) import WhereCore
@testable import WhereUI

@MainActor
struct LocationWelcomeModelTests {
    private static let now = Date(timeIntervalSinceReferenceDate: 10000)

    @Test func foregroundFixAloneCannotPresentACard() async throws {
        let source = ScriptedLocationSource()
        let preferences = WherePreferences(store: InMemoryKeyValueStore())
        preferences.locationWelcomeHistory = .init(lastRegion: .newYork)
        let fixture = try await fixture(source: source, preferences: preferences)
        try source.setNextRequestedLocation(Self.sample(region: .california))

        await fixture.model.resolve()

        #expect(fixture.model.state == .idle)
        #expect(await fixture.services.regionArrivals.pendingCard == nil)
    }

    @Test func pendingArrivalRequiresAMatchingForegroundFixAndDismissalConsumesOnlyItsCard(
    ) async throws {
        let source = ScriptedLocationSource()
        let preferences = WherePreferences(store: InMemoryKeyValueStore())
        preferences.locationWelcomeHistory = .init(lastRegion: .newYork)
        let fixture = try await fixture(source: source, preferences: preferences)
        let visit = try Self.sample(region: .california, secondsAgo: 10, source: .gpsVisit)
        source.emit(visit, visit: .ongoing(arrival: visit.timestamp))
        try await waitUntil {
            await fixture.services.ingestor.testingHasConsumedSample(id: visit.id)
        }
        try source.setNextRequestedLocation(Self.sample(region: .california))
        await fixture.model.resolve()
        #expect(fixture.model.presentation == .init(region: .california))

        source.setNextRequestedLocationResult(.unavailable(.timeout))
        await fixture.model.resolve()
        #expect(fixture.model.presentation == nil)
        #expect(await fixture.services.regionArrivals.pendingCard?.region == .california)

        try source.setNextRequestedLocation(Self.sample(region: .california))
        await fixture.model.resolve()
        #expect(fixture.model.presentation?.region == .california)
        fixture.model.dismiss()
        try await waitUntil { await fixture.services.regionArrivals.pendingCard == nil }
        await fixture.model.resolve()
        #expect(fixture.model.presentation == nil)
    }

    @Test func sceneStaysSubscribedWhenAStopIsConfirmedAfterOpening() async throws {
        let source = GatedCurrentLocationSource()
        let preferences = WherePreferences(store: InMemoryKeyValueStore())
        preferences.locationWelcomeHistory = .init(lastRegion: .newYork)
        let fixture = try await fixture(source: source, preferences: preferences)
        // Deliver the current place before independent evidence confirms the new stop.
        let active = Task { await fixture.model.activate(scopeChanged: { _ in }) }
        defer { active.cancel() }
        await source.waitUntilRequestCount(1)
        try await source.resolveRequest(at: 0, with: Self.sample(region: .newYork, secondsAgo: 20))
        try await waitUntil { fixture.model.state == .idle }
        let visit = try Self.sample(region: .california, secondsAgo: 10, source: .gpsVisit)
        await source.emit(visit, visit: .ongoing(arrival: visit.timestamp))
        await source.waitUntilRequestCount(1)
        let fresh = try Self.sample(region: .california)
        // Core Location supplies the same acquisition both to its waiter and to passive ingestion.
        await source.resolveRequest(at: 0, with: fresh)
        await source.emit(fresh)
        try await waitUntil {
            await fixture.services.ingestor.testingHasConsumedSample(id: fresh.id)
        }
        try await waitUntil { fixture.model.presentation?.region == .california }
        await fixture.services.regionArrivals.setScope(.none)
        try await waitUntil { fixture.model.presentation == nil }
    }

    @Test func newStopDuringFailedForegroundLookupStillPresents() async throws {
        let source = GatedCurrentLocationSource()
        let preferences = WherePreferences(store: InMemoryKeyValueStore())
        preferences.locationWelcomeHistory = .init(lastRegion: .newYork)
        let fixture = try await fixture(source: source, preferences: preferences)
        let active = Task { await fixture.model.activate(scopeChanged: { _ in }) }
        defer { active.cancel() }
        await source.waitUntilRequestCount(1)

        let visit = try Self.sample(region: .california, secondsAgo: 10, source: .gpsVisit)
        await source.emit(visit, visit: .ongoing(arrival: visit.timestamp))
        await source.waitUntilRequestCount(2)
        let fresh = try Self.sample(region: .california)
        await source.resolveRequest(at: 1, with: fresh)
        await source.emit(fresh)
        try await waitUntil {
            await fixture.services.regionArrivals.pendingCard?.region == .california
        }
        await source.resolveRequest(at: 0, with: .unavailable(.timeout))

        try await waitUntil { fixture.model.presentation?.region == .california }
    }

    @Test(arguments: [true, false])
    func reopeningRecordingAuthorityRechecksPendingCardWhileTheSceneStaysActive(
        suspendedBeforeActivation: Bool,
    ) async throws {
        let source = GatedCurrentLocationSource()
        let preferences = WherePreferences(store: InMemoryKeyValueStore())
        preferences.locationWelcomeHistory = .init(lastRegion: .newYork)
        let fixture = try await fixture(source: source, preferences: preferences)
        let ingestor = fixture.services.ingestor
        let visit = try Self.sample(region: .california, secondsAgo: 30, source: .gpsVisit)
        await source.emit(visit, visit: .ongoing(arrival: visit.timestamp))
        try await waitUntil { await source.waitingRequestCount == 1 }
        let fresh = try Self.sample(region: .california, secondsAgo: 20)
        await source.resolveRequest(at: 0, with: fresh)
        await source.emit(fresh)
        try await waitUntil {
            await fixture.services.regionArrivals.pendingCard?.region == .california
        }

        if suspendedBeforeActivation {
            await ingestor.revokeRecordingAuthorization()
        }
        var subscribed = false
        let active = Task { await fixture.model.activate { _ in subscribed = true } }
        defer { active.cancel() }
        try await waitUntil { subscribed }
        if !suspendedBeforeActivation {
            try await waitUntil { await source.waitingRequestCount == 1 }
            await ingestor.revokeRecordingAuthorization()
        }
        try await ingestor.authorizeRecording()
        if !suspendedBeforeActivation {
            // The held pre-suspension lookup cannot validate the restored card.
            await source.resolveRequest(at: 0, with: .unavailable(.timeout))
        }
        try await waitUntil { await source.waitingRequestCount == 1 }
        #expect(fixture.model.presentation == nil)
        try await source.resolveRequest(at: 0, with: Self.sample(region: .california))
        try await waitUntil { fixture.model.presentation?.region == .california }
    }

    @Test func disabledOrCancelledLookupCannotPublishALateCard() async throws {
        let source = GatedCurrentLocationSource()
        let preferences = WherePreferences(store: InMemoryKeyValueStore())
        let fixture = try await fixture(source: source, preferences: preferences)
        let task = Task { await fixture.model.resolve() }
        await source.waitUntilRequestCount(1)
        await fixture.services.regionArrivals.setScope(.none)
        task.cancel()
        try await source.resolveRequest(at: 0, with: Self.sample(region: .california))
        await task.value
        #expect(fixture.model.presentation == nil)
        #expect(await fixture.services.regionArrivals.pendingCard == nil)
    }

    @Test func delayedAcquisitionShowsLocatingAccessory() async throws {
        let source = GatedCurrentLocationSource()
        let preferences = WherePreferences(store: InMemoryKeyValueStore())
        let services = try Self.services(locationSource: source, preferences: preferences)
        try await services.ingestor.authorizeRecording()
        let model = LocationWelcomeModel(
            services: services,
            preferences: preferences,
            now: { Self.now },
            findingDelay: .zero,
        )
        let task = Task { await model.resolve() }
        await source.waitUntilRequestCount(1)
        try await waitUntil { model.accessory == .locating }

        #expect(model.state == .locating(showsProgress: true))

        task.cancel()
        await source.resolveRequest(at: 0, with: .unavailable(.cancellation))
        await task.value
    }

    @Test func preciseLocationFailureRequiresSettingsAction() async throws {
        let fixture = try await fixture(result: .unavailable(.preciseLocationDisabled))

        await fixture.model.resolve()

        #expect(fixture.model.accessory == .actionRequired(.preciseLocation))
    }

    @Test(arguments: [LocationAuthorizationStatus.denied, .restricted])
    func deniedOrRestrictedLocationRequiresSettingsAction(
        status: LocationAuthorizationStatus,
    ) async throws {
        let fixture = try await fixture(
            result: .unavailable(.authorizationUnavailable(status)),
        )

        await fixture.model.resolve()

        #expect(fixture.model.accessory == .actionRequired(.locationAccess))
    }

    @Test(
        arguments: [
            CurrentLocationResult.UnavailableReason.timeout,
            .providerFailure,
            .cancellation,
        ],
    )
    func transientFailuresReturnSilentlyToIdle(
        reason: CurrentLocationResult.UnavailableReason,
    ) async throws {
        let fixture = try await fixture(result: .unavailable(reason))

        await fixture.model.resolve()

        #expect(fixture.model.state == .idle)
        #expect(fixture.preferences.locationWelcomeHistory == nil)
    }

    private func fixture(result: CurrentLocationResult) async throws -> Fixture {
        let source = ScriptedLocationSource()
        source.setNextRequestedLocationResult(result)
        return try await fixture(
            source: source,
            preferences: WherePreferences(store: InMemoryKeyValueStore()),
        )
    }

    private func fixture(
        source: any LocationSource,
        preferences: WherePreferences,
    ) async throws -> Fixture {
        let services = try Self.services(locationSource: source, preferences: preferences)
        try await services.ingestor.start()
        return Fixture(
            model: LocationWelcomeModel(
                services: services,
                preferences: preferences,
                now: { Self.now },
            ),
            services: services,
            preferences: preferences,
        )
    }

    private func waitUntil(_ condition: @MainActor () async -> Bool) async throws {
        let deadline = ContinuousClock.now.advanced(by: .seconds(10))
        while await !condition() {
            guard ContinuousClock.now < deadline
            else { throw TestHostError("Timed out waiting for welcome state") }
            try await Task.sleep(for: .milliseconds(10))
        }
    }

    private static func services(
        locationSource: any LocationSource,
        preferences: WherePreferences,
    ) throws -> WhereServices {
        try WhereServices.forTesting(
            store: SwiftDataStore.inMemory(),
            locationSource: locationSource,
            preferences: preferences,
            now: { Self.now },
        )
    }

    private static func sample(
        region: Region,
        secondsAgo: TimeInterval = 0,
        source: SampleSource = .gpsSignificantChange,
    ) throws -> LocationSample {
        let coordinates = [
            Region.california: Coordinate(latitude: 37.7749, longitude: -122.4194),
            Region.newYork: Coordinate(latitude: 40.7128, longitude: -74.0060),
        ]
        let coordinate = try #require(coordinates[region])
        return LocationSample(
            timestamp: now.addingTimeInterval(-secondsAgo),
            coordinate: coordinate,
            horizontalAccuracy: 5,
            source: source,
        )
    }

    private struct Fixture {
        let model: LocationWelcomeModel
        let services: WhereServices
        let preferences: WherePreferences
    }
}

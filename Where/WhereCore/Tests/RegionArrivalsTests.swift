import Foundation
import RegionKit
import Testing
@testable import WhereCore

struct RegionArrivalsTests {
    private let device = RecordingDeviceID(rawValue: UUID())
    private let reference = Date(timeIntervalSince1970: 1_760_000_000)

    private func point(
        _ minute: Double,
        latitude: Double = 43.65,
        speed: LocationMotion.Speed? = nil,
        source: SampleSource = .gpsSignificantChange,
    ) -> LocationSample {
        LocationSample(
            timestamp: reference.addingTimeInterval(minute * 60),
            coordinate: Coordinate(latitude: latitude, longitude: -79.38),
            horizontalAccuracy: 20,
            source: source,
            recordingDeviceID: device,
            motion: speed.map { LocationMotion(speed: $0, altitude: nil) },
        )
    }

    private func makeActor(
        _ preferences: WherePreferences = .init(store: InMemoryKeyValueStore()),
    ) async -> RegionArrivals {
        let arrivals = RegionArrivals(
            preferences: preferences,
            deviceID: device,
            scheduler: NoopRegionArrivalScheduler(),
            activity: RegionArrivalNotificationActivity(),
        )
        await arrivals.activate(generation: .initial)
        return arrivals
    }

    @discardableResult
    private func observe(
        _ arrivals: RegionArrivals,
        _ sample: LocationSample,
        region: Region? = .ontario,
        visit: RegionVisitPhase? = nil,
        now: Date? = nil,
    ) async -> Bool {
        await arrivals.observe(
            sample: sample,
            region: region,
            isTracked: region == .newYork,
            visit: visit,
            generation: .initial,
            now: now ?? sample.timestamp,
        )
    }

    private func stop(_ arrivals: RegionArrivals, in region: Region, at minute: Double) async {
        for offset in [0.0, 5.0, 10.0] {
            await observe(arrivals, point(minute + offset), region: region)
        }
    }

    @Test(arguments: [RegionWelcomeScope.all, .tracked, .none])
    func confirmedStopsFollowScopeAndRecognizeTheReturn(scope: RegionWelcomeScope) async {
        let arrivals = await makeActor()
        await arrivals.setScope(scope)
        await stop(arrivals, in: .newYork, at: 0)
        #expect(await arrivals.pendingCard == nil)
        await stop(arrivals, in: .ontario, at: 60)
        #expect(await arrivals.pendingCard?.region == (scope == .all ? .ontario : nil))
        await stop(arrivals, in: .newYork, at: 120)
        #expect(await arrivals.pendingCard?.region == (scope == .none ? nil : .newYork))
    }

    @Test func sparseJitterConfirmsButSlowTravelAndMovingIntermediateFixDoNot() async {
        let arrivals = await makeActor()
        await stop(arrivals, in: .newYork, at: 0)
        // A slow drive covers a few hundred meters inside the nominal 2 km radius.
        for (minute, latitude) in [(20.0, 43.650), (25.0, 43.651), (30.0, 43.652)] {
            await observe(arrivals, point(minute, latitude: latitude))
        }
        #expect(await arrivals.pendingCard == nil)
        await observe(arrivals, point(40))
        await observe(arrivals, point(45))
        await observe(
            arrivals,
            point(45.2, speed: .init(metersPerSecond: 2, accuracyMetersPerSecond: 0.1)),
        )
        await observe(arrivals, point(50))
        #expect(await arrivals.pendingCard == nil)
        // Sparse stationary fixes with overlapping uncertainty circles support a stop.
        await observe(arrivals, point(68, latitude: 43.65005))
        #expect(await arrivals.pendingCard == nil)
        await observe(arrivals, point(85, latitude: 43.64995))
        #expect(await arrivals.pendingCard?.region == .ontario)
    }

    @Test func visitsNeedAnOpenArrivalAndAnIndependentFreshFixNearby() async {
        let arrivals = await makeActor()
        await stop(arrivals, in: .newYork, at: 0)
        let visit = point(30, source: .gpsVisit)
        #expect(await observe(arrivals, visit, visit: .ongoing(arrival: visit.timestamp)))
        // Same observation time is not independent. The later fix is far from the visit.
        await observe(arrivals, point(30))
        await observe(arrivals, point(31, latitude: 43.9))
        #expect(await arrivals.pendingCard == nil)

        let ended = point(40, source: .gpsVisit)
        await observe(arrivals, ended, visit: .ended(departure: point(45).timestamp))
        #expect(await observe(arrivals, ended, visit: .ongoing(arrival: ended.timestamp)) == false)
        await observe(arrivals, point(46))
        #expect(await arrivals.pendingCard == nil)

        let open = point(60, source: .gpsVisit)
        await observe(arrivals, point(61))
        await observe(
            arrivals,
            open,
            visit: .ongoing(arrival: open.timestamp),
            now: point(61).timestamp,
        )
        #expect(await arrivals.pendingCard?.region == .ontario)
    }

    @Test func staleUncertainAndRepeatedObservationsCannotFinishAStop() async {
        let arrivals = await makeActor()
        await stop(arrivals, in: .newYork, at: 0)
        let first = point(20)
        await observe(arrivals, first)
        await observe(arrivals, first)
        await observe(arrivals, point(30))
        #expect(await arrivals.pendingCard == nil)
        await observe(arrivals, point(31), region: nil)
        await observe(arrivals, point(40))
        await observe(arrivals, point(45))
        await observe(arrivals, point(50), now: point(52).timestamp)
        #expect(await arrivals.pendingCard == nil)
    }

    @Test func suspensionPreservesTheCardButDiscardsCandidatesAndRejectsLateCallbacks(
    ) async throws {
        let arrivals = await makeActor()
        await stop(arrivals, in: .newYork, at: 0)
        await stop(arrivals, in: .ontario, at: 30)
        let card = try #require(await arrivals.pendingCard)
        await observe(arrivals, point(60), region: .newYork)
        await observe(arrivals, point(65), region: .newYork)
        await arrivals.suspend()
        #expect(await arrivals.pendingCard == nil)
        await observe(arrivals, point(70), region: .newYork)
        await arrivals.activate(generation: .initial)
        await observe(arrivals, point(75), region: .newYork)
        #expect(await arrivals.pendingCard == card)
        await arrivals.setScope(.none)
        #expect(await arrivals.pendingCard == nil)
    }

    @Test func arrivalIDsPreserveThePersistedUUIDFormat() throws {
        let original = UUID()
        let encodedUUID = try JSONEncoder().encode(original)
        let restored = try JSONDecoder().decode(RegionArrival.ID.self, from: encodedUUID)
        #expect(restored.rawValue == original)

        let encodedID = try JSONEncoder().encode(restored)
        #expect(try JSONDecoder().decode(UUID.self, from: encodedID) == original)
    }

    @Test func restoredCardCanBeDismissedOnlyByItsOwnID() async throws {
        let prefs = WherePreferences(store: InMemoryKeyValueStore())
        prefs.locationWelcomeHistory = .init(lastRegion: .newYork)
        let arrivals = await makeActor(prefs)
        await stop(arrivals, in: .ontario, at: 0)
        let card = try #require(await arrivals.pendingCard)
        await arrivals.shutdown()

        let restored = await makeActor(prefs)
        var updates = await restored.updates().makeAsyncIterator()
        #expect(await updates.next() == .some(card))
        await restored.dismissCard(id: .init(rawValue: UUID()))
        #expect(await restored.pendingCard == card)
        await restored.dismissCard(id: card.id)
        #expect(await restored.pendingCard == nil)
        await stop(restored, in: .ontario, at: 60)
        #expect(await restored.pendingCard == nil)
        await stop(restored, in: .newYork, at: 120)
        #expect(await restored.pendingCard?.region == .newYork)
        await restored.shutdown()

        let otherDevice = RegionArrivals(
            preferences: prefs,
            deviceID: .init(rawValue: UUID()),
            scheduler: NoopRegionArrivalScheduler(),
            activity: RegionArrivalNotificationActivity(),
        )
        await otherDevice.activate(generation: .initial)
        #expect(await otherDevice.pendingCard == nil)
        await stop(otherDevice, in: .ontario, at: 180)
        #expect(await otherDevice.pendingCard == nil)
    }

    @Test func settingsAndRetirementInvalidateInFlightEvidence() async {
        let arrivals = await makeActor()
        await stop(arrivals, in: .newYork, at: 0)
        let obsolete = await arrivals.revision
        await observe(arrivals, point(20))
        await observe(arrivals, point(25))
        await arrivals.setTrackedRegions([.newYork])
        let last = point(30)
        await arrivals.observe(
            sample: last,
            region: .ontario,
            isTracked: false,
            generation: .initial,
            now: last.timestamp,
            expectedRevision: obsolete,
        )
        #expect(await arrivals.pendingCard == nil)
        await stop(arrivals, in: .ontario, at: 60)
        #expect(await arrivals.pendingCard?.region == .ontario)
        await arrivals.setScope(.tracked)
        #expect(await arrivals.pendingCard == nil)
        await arrivals.setTrackedRegions([.ontario])
        #expect(await arrivals.pendingCard == nil)
        await arrivals.setScope(.none)
        await arrivals.setScope(.all)
        await stop(arrivals, in: .newYork, at: 120)
        #expect(await arrivals.pendingCard == nil)
        await arrivals.activate(generation: .init(rawValue: UUID()))
        await stop(arrivals, in: .ontario, at: 180)
        #expect(await arrivals.pendingCard == nil)
        await arrivals.shutdown()
        await arrivals.activate(generation: .initial)
        #expect(await arrivals.isEnabled == false)
    }

    @Test func reconcilesOnlyCurrentCorrectionWinnersForCandidateAndPendingSupport() async throws {
        let store = try SwiftDataStore.inMemory()
        let arrivals = await makeActor()
        await stop(arrivals, in: .newYork, at: 0)
        let first = point(20)
        let second = point(25)
        await observe(arrivals, first)
        await observe(arrivals, second)
        let editor = RecordingDeviceID(rawValue: UUID())
        // An unrelated remote revision and a correction superseded by a reset leave the
        // two supporting fixes available. The next independent live fix confirms the stop.
        try await store.perform {
            for revision in [
                SampleAttributionRevision(
                    id: .init(rawValue: UUID()),
                    sampleID: UUID(),
                    updatedAt: first.timestamp,
                    changedByDeviceID: editor,
                    replacementRegions: [],
                ),
                SampleAttributionRevision(
                    id: .init(rawValue: UUID()),
                    sampleID: first.id,
                    updatedAt: first.timestamp,
                    changedByDeviceID: editor,
                    replacementRegions: [.newYork],
                ),
                SampleAttributionRevision(
                    id: .init(rawValue: UUID()),
                    sampleID: first.id,
                    updatedAt: second.timestamp,
                    changedByDeviceID: editor,
                    replacementRegions: nil,
                ),
            ] {
                try await store.addSampleAttributionRevision(revision)
            }
        }
        await arrivals.reconcileEvidence(using: store)
        await observe(arrivals, point(30))
        let card = try #require(await arrivals.pendingCard)
        await arrivals.reconcileEvidence(using: store)
        #expect(await arrivals.pendingCard == card)

        // New observations independently reaffirm Ontario. Invalidating the old card's
        // supporting sample removes that card while the newer baseline can recognize a return.
        await stop(arrivals, in: .ontario, at: 60)
        let excluded = SampleAttributionRevision(
            id: .init(rawValue: UUID()),
            sampleID: second.id,
            updatedAt: point(80).timestamp,
            changedByDeviceID: editor,
            replacementRegions: [],
        )
        try await store.perform { try await store.addSampleAttributionRevision(excluded) }
        await arrivals.reconcileEvidence(using: store)
        #expect(await arrivals.pendingCard == nil)
        await stop(arrivals, in: .newYork, at: 100)
        #expect(await arrivals.pendingCard?.region == .newYork)
    }

    @Test func aRemovalCutoffInvalidatesOnlyItsInstallationsSupportingFixes() async throws {
        let store = try SwiftDataStore.inMemory()
        let prefs = WherePreferences(store: InMemoryKeyValueStore())
        prefs.locationWelcomeHistory = .init(lastRegion: .newYork)
        let arrivals = await makeActor(prefs)
        await stop(arrivals, in: .ontario, at: 0)
        let card = try #require(await arrivals.pendingCard)
        let other = RecordingDeviceID(rawValue: UUID())
        let unrelated = RecordingDeviceRemoval(
            id: .init(rawValue: UUID()),
            deviceID: other,
            removedAt: reference,
            removedByDeviceID: other,
        )
        try await store.perform { try await store.addRecordingDeviceRemoval(unrelated) }
        await arrivals.reconcileEvidence(using: store)
        #expect(await arrivals.pendingCard == card)
        await arrivals.suspend()
        let own = RecordingDeviceRemoval(
            id: .init(rawValue: UUID()),
            deviceID: device,
            removedAt: point(5).timestamp,
            removedByDeviceID: other,
        )
        try await store.perform { try await store.addRecordingDeviceRemoval(own) }
        await arrivals.reconcileEvidence(using: store)
        await arrivals.activate(generation: .initial)
        #expect(await arrivals.pendingCard == nil)
    }
}

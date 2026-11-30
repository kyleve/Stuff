import Foundation
import RegionKit
import Synchronization
import Testing
@_spi(Testing) @testable import WhereCore

struct RegionArrivalHeartbeatTests {
    @Test(.timeLimit(
        .minutes(1),
    )) func recordingHeartbeatsPreserveSparseStopEvidence() async throws {
        let start = Date(timeIntervalSinceReferenceDate: 10000)
        let clock = Mutex(start)
        let store = try SwiftDataStore.inMemory()
        let source = ScriptedLocationSource(authorizationStatus: .always)
        let preferences = WherePreferences(store: InMemoryKeyValueStore())
        preferences.locationWelcomeHistory = .init(lastRegion: .newYork)
        let services = try WhereServices.forTesting(
            store: store,
            locationSource: source,
            preferences: preferences,
            attributor: RegionAttributor(for: [.newYork]),
            now: { clock.withLock { $0 } },
        )
        try await services.recording.register(authorization: .always)
        await services.recording.startMonitoringChanges()
        var heartbeats = services.recording.runtimeUpdates().makeAsyncIterator()
        let initialRevision = try #require(try await store.recordingDeviceCheckIns().first?
            .revision)

        for minute in [0, 18, 35] {
            let time = start.addingTimeInterval(Double(minute * 60))
            clock.withLock { $0 = time }
            let sample = LocationSample(
                timestamp: time,
                coordinate: Coordinate(latitude: 43.65, longitude: -79.38),
                horizontalAccuracy: 15,
                source: .gpsSignificantChange,
            )
            source.emit(sample)
            // Each subsequent live write makes the real store observer publish a due check-in.
            // Wait for both operations before advancing the injected clock to the next anchor.
            if minute > 0 {
                let update = try #require(await heartbeats.next())
                guard case let .applied(configuration) = update.state else {
                    Issue.record("Expected a recording heartbeat at minute \(minute).")
                    return
                }
                #expect(configuration.device.lastSeenAt == time)
            }
            while await !services.ingestor.testingHasConsumedSample(id: sample.id) {
                try Task.checkCancellation()
                await Task.yield()
            }
            #expect(await services.regionArrivals.pendingCard?
                .region == (minute == 35 ? .ontario : nil))
        }
        #expect(try await store.recordingDeviceCheckIns().first?.revision == initialRevision + 2)
        await services.shutdown()
    }
}

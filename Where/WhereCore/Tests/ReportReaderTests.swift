import Foundation
import RegionKit
import Testing
@_spi(Testing) @testable import WhereCore

/// Covers the standalone read path the controller (and, later, the reminder /
/// daily-summary reconcilers) delegate every report read to.
struct ReportReaderTests {
    private static func makeReader(attributor: RegionAttributor = .shared) throws
        -> (ReportReader, SwiftDataStore)
    {
        let store = try SwiftDataStore.inMemory()
        let aggregator = DayAggregator(
            calendar: WhereCoreTestSupport.calendar(),
            timeZone: WhereCoreTestSupport.pacific,
        )
        let reader = ReportReader(
            store: store,
            aggregator: aggregator,
            attributor: attributor,
        )
        return (reader, store)
    }

    @Test func yearReportAggregatesSamplesAndManualDays() async throws {
        let (reader, store) = try Self.makeReader()
        try await store.perform {
            try await store.add(sample: LocationSample(
                timestamp: WhereCoreTestSupport.iso("2026-01-10T12:00:00-08:00"),
                coordinate: Coordinate(latitude: 37.7749, longitude: -122.4194),
                horizontalAccuracy: 0,
                source: .gpsSignificantChange,
                recordingDeviceID: CurrentRecordingDevice.preview.id,
            ))
            try await store.setManualDay(DayPresence(
                date: WhereCoreTestSupport.iso("2026-02-01T00:00:00-08:00"),
                in: WhereCoreTestSupport.calendar(),
                regions: [.newYork],
                changedByDeviceID: CurrentRecordingDevice.preview.id,
            ))
        }

        let report = try await reader.yearReport(for: 2026)
        #expect(report.days.count == 2)
        #expect(report.totals == [.california: 1, .newYork: 1])
    }

    @Test func visitedRegionsIncludeEarlierYearsAndTheEntireLastLocalDay() async throws {
        let (reader, store) = try Self.makeReader()
        let lastDay = CalendarDay(year: 2026, month: 6, day: 1)
        let author = CurrentRecordingDevice.preview.id
        let primaryRegions = [
            PrimaryRegion(region: .newYork, appearance: nil, order: 0, changedByDeviceID: author),
            PrimaryRegion(
                region: .california,
                appearance: nil,
                order: 1,
                changedByDeviceID: author,
            ),
        ]
        try await store.perform {
            try await store.setPrimaryRegions(primaryRegions)
            try await store.setManualDay(DayPresence(
                day: CalendarDay(year: 2019, month: 12, day: 31),
                regions: [.ontario, .other],
                changedByDeviceID: author,
            ))
            try await store.add(sample: LocationSample(
                timestamp: WhereCoreTestSupport.iso("2026-06-01T23:59:59-07:00"),
                coordinate: ElsewhereTestSupport.vegas,
                horizontalAccuracy: 10,
                source: .gpsVisit,
                recordingDeviceID: CurrentRecordingDevice.preview.id,
            ))
            try await store.setManualDay(DayPresence(
                day: lastDay,
                regions: [.newYork],
                changedByDeviceID: author,
            ))
            try await store.setManualDay(DayPresence(
                day: lastDay.adding(days: 1),
                regions: [.california],
                changedByDeviceID: author,
            ))
            try await store.add(sample: ElsewhereTestSupport.sample(
                ElsewhereTestSupport.portland,
                day: 2,
            ))
        }

        let history = try await reader.regionVisitHistory(
            through: lastDay,
            resolvingWith: ElsewhereResolver(),
        )
        let nevada = try #require(Region(rawValue: "us-NV"))
        #expect(history.primaryRegions == primaryRegions)
        #expect(history.visitedRegions == [.ontario, .newYork, nevada])
    }

    @Test func visitedRegionsRespectDayOverridesAndExplicitGPSCorrections() async throws {
        let (reader, store) = try Self.makeReader()
        let corrected = ElsewhereTestSupport.sample(ElsewhereTestSupport.vegas)
        let overriddenDay = CalendarDay(year: 2026, month: 6, day: 2)
        try await store.perform {
            try await store.add(sample: corrected)
            try await store.addSampleAttributionRevision(SampleAttributionRevision(
                id: .init(rawValue: UUID()),
                sampleID: corrected.id,
                updatedAt: corrected.timestamp,
                changedByDeviceID: SampleCorrectionTestSupport.editingDevice.id,
                replacementRegions: [.other],
            ))
            try await store.add(sample: ElsewhereTestSupport.sample(
                ElsewhereTestSupport.portland,
                day: 2,
            ))
            try await store.setManualDay(DayPresence(
                day: overriddenDay,
                regions: [.ontario],
                isAuthoritative: true,
                changedByDeviceID: CurrentRecordingDevice.preview.id,
            ))
        }

        let history = try await reader.regionVisitHistory(
            through: overriddenDay,
            resolvingWith: ElsewhereResolver(),
        )
        #expect(history.visitedRegions == [.ontario])
    }

    @Test func yearReportAppliesDeviceRecordingCutoffs() async throws {
        let (reader, store) = try Self.makeReader()
        let deviceID = try RecordingDeviceID(
            rawValue: #require(UUID(uuidString: "AAAAAAAA-AAAA-AAAA-AAAA-AAAAAAAAAAAA")),
        )
        try await store.perform {
            try await store.add(sample: LocationSample(
                timestamp: WhereCoreTestSupport.iso("2026-01-10T12:00:00-08:00"),
                coordinate: Coordinate(latitude: 37.7749, longitude: -122.4194),
                horizontalAccuracy: 0,
                source: .gpsVisit,
                recordingDeviceID: deviceID,
            ))
            try await store.add(sample: LocationSample(
                timestamp: WhereCoreTestSupport.iso("2026-01-12T12:00:00-08:00"),
                coordinate: Coordinate(latitude: 40.7128, longitude: -74.0060),
                horizontalAccuracy: 0,
                source: .gpsVisit,
                recordingDeviceID: deviceID,
            ))
            try await store.addRecordingDeviceRemoval(RecordingDeviceRemoval(
                id: .init(
                    rawValue: UUID(uuidString: "BBBBBBBB-BBBB-BBBB-BBBB-BBBBBBBBBBBB")!,
                ),
                deviceID: deviceID,
                removedAt: WhereCoreTestSupport.iso("2026-01-11T00:00:00-08:00"),
                removedByDeviceID: deviceID,
            ))
        }

        let report = try await reader.yearReport(for: 2026)

        #expect(report.days.count == 1)
        #expect(report.totals == [.california: 1])
    }

    @Test func manualDaysReturnsOnlyTheRequestedYear() async throws {
        let (reader, store) = try Self.makeReader()
        try await store.perform {
            try await store.setManualDay(DayPresence(
                date: WhereCoreTestSupport.iso("2026-02-01T00:00:00-08:00"),
                in: WhereCoreTestSupport.calendar(),
                regions: [.newYork],
                changedByDeviceID: CurrentRecordingDevice.preview.id,
            ))
            // A day just before the requested year (Pacific) must be excluded.
            try await store.setManualDay(DayPresence(
                date: WhereCoreTestSupport.iso("2025-12-31T00:00:00-08:00"),
                in: WhereCoreTestSupport.calendar(),
                regions: [.california],
                changedByDeviceID: CurrentRecordingDevice.preview.id,
            ))
        }

        let days = try await reader.manualDays(inYear: 2026)
        #expect(days.count == 1)
        #expect(days.first?.regions == [.newYork])
    }

    @Test func locationsAndRepresentativeCoordinatesReadFromSamples() async throws {
        let (reader, store) = try Self.makeReader()
        let sf = Coordinate(latitude: 37.7749, longitude: -122.4194)
        try await store.perform {
            try await store.add(sample: LocationSample(
                timestamp: WhereCoreTestSupport.iso("2026-03-15T12:00:00-07:00"),
                coordinate: sf,
                horizontalAccuracy: 0,
                source: .gpsSignificantChange,
                recordingDeviceID: CurrentRecordingDevice.preview.id,
            ))
        }

        let locations = try await reader.locations(in: .california, year: 2026)
        #expect(!locations.isEmpty)

        let representative = try await reader.representativeCoordinates(for: 2026)
        #expect(representative[.california] != nil)
    }

    @Test func locationsReadSeveralRegionsAndOnlyTheRequestedYear() async throws {
        let (reader, store) = try Self.makeReader()
        try await store.perform {
            try await store.add(sample: LocationSample(
                timestamp: WhereCoreTestSupport.iso("2026-03-15T12:00:00-07:00"),
                coordinate: Coordinate(latitude: 37.7749, longitude: -122.4194),
                horizontalAccuracy: 15,
                source: .gpsSignificantChange,
                recordingDeviceID: CurrentRecordingDevice.preview.id,
            ))
            try await store.add(sample: LocationSample(
                timestamp: WhereCoreTestSupport.iso("2026-04-15T12:00:00-04:00"),
                coordinate: Coordinate(latitude: 40.7128, longitude: -74.0060),
                horizontalAccuracy: 25,
                source: .gpsSignificantChange,
                recordingDeviceID: CurrentRecordingDevice.preview.id,
            ))
            try await store.add(sample: LocationSample(
                timestamp: WhereCoreTestSupport.iso("2025-04-15T12:00:00-04:00"),
                coordinate: Coordinate(latitude: 40.7128, longitude: -74.0060),
                horizontalAccuracy: 35,
                source: .gpsSignificantChange,
                recordingDeviceID: CurrentRecordingDevice.preview.id,
            ))
        }

        let locations = try await reader.locations(
            in: [.california, .newYork],
            year: 2026,
        )

        #expect(locations[.california]?.flatMap(\.points).map(\.horizontalAccuracy) == [15])
        #expect(locations[.newYork]?.flatMap(\.points).map(\.horizontalAccuracy) == [25])
    }

    @Test func yearReportDetailsKeepsRawFixesThatDoNotChangeTheReport() async throws {
        let (reader, store) = try Self.makeReader()
        let first = LocationSample(
            timestamp: WhereCoreTestSupport.iso("2026-03-15T12:00:00-07:00"),
            coordinate: Coordinate(latitude: 37.7749, longitude: -122.4194),
            horizontalAccuracy: 15,
            source: .gpsSignificantChange,
            recordingDeviceID: CurrentRecordingDevice.preview.id,
        )
        let second = LocationSample(
            timestamp: WhereCoreTestSupport.iso("2026-03-15T13:00:00-07:00"),
            coordinate: Coordinate(latitude: 37.7751, longitude: -122.4196),
            horizontalAccuracy: 8,
            source: .gpsSignificantChange,
            recordingDeviceID: CurrentRecordingDevice.preview.id,
        )
        try await store.perform {
            try await store.add(sample: first)
        }
        let before = try await reader.yearReportDetails(for: 2026)

        try await store.perform {
            try await store.add(sample: second)
        }
        let after = try await reader.yearReportDetails(for: 2026)

        #expect(after.report == before.report)
        #expect(before.primaryRegionLocations[.california]?.flatMap(\.points).count == 1)
        #expect(after.primaryRegionLocations[.california]?.flatMap(\.points).count == 2)
        #expect(after != before)
    }

    @Test func yearReportDetailsAppliesDeviceRecordingCutoffs() async throws {
        let (reader, store) = try Self.makeReader()
        let deviceID = try RecordingDeviceID(
            rawValue: #require(UUID(uuidString: "AAAAAAAA-AAAA-AAAA-AAAA-AAAAAAAAAAAA")),
        )
        try await store.perform {
            try await store.add(sample: LocationSample(
                timestamp: WhereCoreTestSupport.iso("2026-01-10T12:00:00-08:00"),
                coordinate: Coordinate(latitude: 37.7749, longitude: -122.4194),
                horizontalAccuracy: 10,
                source: .gpsVisit,
                recordingDeviceID: deviceID,
            ))
            try await store.add(sample: LocationSample(
                timestamp: WhereCoreTestSupport.iso("2026-01-12T12:00:00-08:00"),
                coordinate: Coordinate(latitude: 40.7128, longitude: -74.0060),
                horizontalAccuracy: 20,
                source: .gpsVisit,
                recordingDeviceID: deviceID,
            ))
            try await store.addRecordingDeviceRemoval(RecordingDeviceRemoval(
                id: .init(
                    rawValue: #require(UUID(uuidString: "BBBBBBBB-BBBB-BBBB-BBBB-BBBBBBBBBBBB")),
                ),
                deviceID: deviceID,
                removedAt: WhereCoreTestSupport.iso("2026-01-11T00:00:00-08:00"),
                removedByDeviceID: deviceID,
            ))
        }

        let details = try await reader.yearReportDetails(for: 2026)

        #expect(details.report.days.count == 1)
        #expect(details.report.totals == [.california: 1])
        #expect(details.primaryRegionLocations[.california]?.flatMap(\.points).count == 1)
        #expect(details.primaryRegionLocations[.newYork] == nil)
        #expect(details.elsewhereInput.history.samples.count == 1)
        #expect(!details.elsewhereInput.hasVisits)
    }

    @Test func detailsReadConfiguredPrimaryMembershipAndAllItsLocations() async throws {
        let (reader, store) = try Self.makeReader(attributor: RegionAttributor(for: [
            .california,
            .newYork,
            .ontario,
        ]))
        try await store.perform {
            try await store.setPrimaryRegions([
                PrimaryRegion(region: .california, appearance: nil, order: 0),
                PrimaryRegion(region: .newYork, appearance: nil, order: 1),
                PrimaryRegion(region: .ontario, appearance: nil, order: 2),
            ], changedBy: WhereCoreTestSupport.authorID)
            for coordinate in [
                Coordinate(latitude: 37.7749, longitude: -122.4194),
                Coordinate(latitude: 40.7128, longitude: -74.0060),
                Coordinate(latitude: 43.6532, longitude: -79.3832),
            ] {
                try await store.add(sample: LocationSample(
                    timestamp: WhereCoreTestSupport.iso("2026-06-01T12:00:00-07:00"),
                    coordinate: coordinate,
                    horizontalAccuracy: 10,
                    source: .gpsVisit,
                    recordingDeviceID: CurrentRecordingDevice.preview.id,
                ))
            }
        }
        let details = try await reader.yearReportDetails(for: 2026)
        #expect(details.primaryRegions == [.california, .newYork, .ontario])
        #expect(Set(details.primaryRegionLocations.keys) == details.primaryRegions)
        #expect(!details.elsewhereInput.hasVisits)
    }

    @Test func elsewhereResolutionExcludesRemovedDeviceSamples() async throws {
        let (reader, store) = try Self.makeReader()
        let device = RecordingDeviceID(rawValue: UUID())
        try await store.perform {
            try await store.add(sample: LocationSample(
                timestamp: WhereCoreTestSupport.iso("2026-06-01T12:00:00-07:00"),
                coordinate: ElsewhereTestSupport.vegas,
                horizontalAccuracy: 10,
                source: .gpsVisit,
                recordingDeviceID: device,
            ))
            try await store.add(sample: LocationSample(
                timestamp: WhereCoreTestSupport.iso("2026-06-03T12:00:00-07:00"),
                coordinate: ElsewhereTestSupport.portland,
                horizontalAccuracy: 10,
                source: .gpsVisit,
                recordingDeviceID: device,
            ))
            try await store.addRecordingDeviceRemoval(RecordingDeviceRemoval(
                id: .init(rawValue: UUID()),
                deviceID: device,
                removedAt: WhereCoreTestSupport.iso("2026-06-02T00:00:00-07:00"),
                removedByDeviceID: device,
            ))
        }
        let details = try await reader.yearReportDetails(for: 2026)
        let resolved = try await ElsewhereResolver().resolve(details.elsewhereInput)
        #expect(try resolved.regions.map(\.region) == [#require(Region(rawValue: "us-NV"))])
        #expect(resolved.regions.first?.days.count == 1)
        #expect(resolved.regions.first?.locations.flatMap(\.points).count == 1)
        #expect(details.report.totals == [.other: 1])
        let history = try await reader.regionVisitHistory(
            through: CalendarDay(year: 2026, month: 6, day: 4),
            resolvingWith: ElsewhereResolver(),
        )
        #expect(history.visitedRegions == Set(resolved.regions.map(\.region)))
    }

    @Test func elsewhereCoordinatesAndCorrectionsShareTheReportSnapshot() async throws {
        let (reader, store) = try Self.makeReader()
        let first = ElsewhereTestSupport.sample(ElsewhereTestSupport.vegas)
        try await store.perform { try await store.add(sample: first) }
        let before = try await reader.yearReportDetails(for: 2026)
        try await store.perform {
            try await store.add(sample: ElsewhereTestSupport.sample(ElsewhereTestSupport.portland))
        }
        let after = try await reader.yearReportDetails(for: 2026)
        #expect(before.report == after.report)
        #expect(before.elsewhereInput != after.elsewhereInput)
        #expect(try await ElsewhereResolver().resolve(after.elsewhereInput).regions.count == 2)
        #expect(try await reader.yearReport(for: 2026) == before.report)

        try await store.perform {
            try await store.addSampleAttributionRevision(SampleAttributionRevision(
                id: .init(rawValue: UUID()),
                sampleID: first.id,
                updatedAt: first.timestamp,
                changedByDeviceID: SampleCorrectionTestSupport.editingDevice.id,
                replacementRegions: [],
            ))
        }
        let corrected = try await reader.yearReportDetails(for: 2026)
        let resolved = try await ElsewhereResolver().resolve(corrected.elsewhereInput)
        #expect(try resolved.regions.map(\.region) == [#require(Region(rawValue: "us-OR"))])
    }

    /// The scan's one-read bundle: `report`, `.other` day coordinates, and the
    /// GPS `daySamples` all come from a single year-samples read and stay
    /// consistent — and the GPS-only `daySamples` drops a manual coordinate.
    @Test func dataIssueReadsBuildsAllProjectionsFromOneRead() async throws {
        let (reader, store) = try Self.makeReader()
        let sf = Coordinate(latitude: 37.7749, longitude: -122.4194) // California
        let midOcean = Coordinate(latitude: 0, longitude: -160) // .other
        try await store.perform {
            try await store.add(sample: LocationSample(
                timestamp: WhereCoreTestSupport.iso("2026-03-15T12:00:00-07:00"),
                coordinate: sf,
                horizontalAccuracy: 0,
                source: .gpsSignificantChange,
                recordingDeviceID: CurrentRecordingDevice.preview.id,
            ))
            try await store.add(sample: LocationSample(
                timestamp: WhereCoreTestSupport.iso("2026-03-16T12:00:00-07:00"),
                coordinate: midOcean,
                horizontalAccuracy: 0,
                source: .gpsSignificantChange,
                recordingDeviceID: CurrentRecordingDevice.preview.id,
            ))
            // A manual coordinate must not feed the speed-based day samples.
            try await store.add(sample: LocationSample(
                timestamp: WhereCoreTestSupport.iso("2026-03-15T18:00:00-07:00"),
                coordinate: sf,
                horizontalAccuracy: 0,
                source: .manual,
                assertedByDeviceID: CurrentRecordingDevice.preview.id,
            ))
        }

        let reads = try await reader.dataIssueReads(for: 2026)

        #expect(reads.report.totals[.california] == 1)
        #expect(reads.report.totals[.other] == 1)

        let march16 = CalendarDay(year: 2026, month: 3, day: 16)
        #expect(reads.otherDayCoordinates[march16]?.isEmpty == false)

        // March 15 had a GPS fix and a manual one; only the GPS fix is kept.
        let march15 = CalendarDay(year: 2026, month: 3, day: 15)
        let day15 = reads.daySamples.samples(on: march15)
        #expect(day15.count == 1)
        #expect(day15.first?.source == .gpsSignificantChange)
    }

    @Test func yearIntervalCoversTheRequestedYear() throws {
        let (reader, _) = try Self.makeReader()
        let interval = reader.yearInterval(year: 2026)
        #expect(WhereCoreTestSupport.calendar().component(.year, from: interval.start) == 2026)
    }
}

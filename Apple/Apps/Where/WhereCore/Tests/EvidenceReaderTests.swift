import Foundation
import Testing
@_spi(Testing) @testable import WhereCore

struct EvidenceReaderTests {
    private static let aggregator = DayAggregator()

    private static func evidence(on date: Date, note: String) -> Evidence {
        Evidence(
            kind: .document,
            capturedAt: date,
            note: note,
            contentType: .pdf,
            addedByDeviceID: CurrentRecordingDevice.preview.id,
        )
    }

    private static func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 12) -> Date {
        aggregator.calendar.date(
            from: DateComponents(year: year, month: month, day: day, hour: hour),
        )!
    }

    @Test func list_returnsEvidenceInSelectedYearOnly() async throws {
        let store = try SwiftDataStore.inMemory()
        let reader = EvidenceReader(store: store, aggregator: Self.aggregator)
        let inYear = Self.evidence(on: Self.date(2026, 3, 4), note: "in")
        let priorYear = Self.evidence(on: Self.date(2025, 12, 31), note: "out")
        try await store.perform {
            try await store.write(evidence: inYear, blob: nil)
            try await store.write(evidence: priorYear, blob: nil)
        }

        let list = try await reader.list(for: 2026)
        #expect(list.map(\.id) == [inYear.id])
    }

    @Test func dayKeys_collapsesMultipleEvidencePerDay() async throws {
        let store = try SwiftDataStore.inMemory()
        let reader = EvidenceReader(store: store, aggregator: Self.aggregator)
        // Two on the same day, one on another — expect two distinct day keys.
        let morning = Self.evidence(on: Self.date(2026, 3, 4, hour: 8), note: "am")
        let evening = Self.evidence(on: Self.date(2026, 3, 4, hour: 20), note: "pm")
        let otherDay = Self.evidence(on: Self.date(2026, 7, 9), note: "other")
        try await store.perform {
            try await store.write(evidence: morning, blob: nil)
            try await store.write(evidence: evening, blob: nil)
            try await store.write(evidence: otherDay, blob: nil)
        }

        let keys = try await reader.dayKeys(for: 2026)
        let expected: Set<CalendarDay> = [
            CalendarDay(year: 2026, month: 3, day: 4),
            CalendarDay(year: 2026, month: 7, day: 9),
        ]
        #expect(keys == expected)
    }

    @Test func blob_returnsStoredBytes() async throws {
        let store = try SwiftDataStore.inMemory()
        let reader = EvidenceReader(store: store, aggregator: Self.aggregator)
        let blob = Data("%PDF-1.7".utf8)
        let item = Self.evidence(on: Self.date(2026, 3, 4), note: "with blob")
        try await store.perform { try await store.write(evidence: item, blob: blob) }

        #expect(try await reader.blob(for: item.id) == blob)
    }

    @Test func groupedRecordsFollowCaptureOrderAcrossMidnightAndRepeatedHour() async throws {
        let store = try SwiftDataStore.inMemory()
        let reader = EvidenceReader(
            store: store,
            aggregator: DayAggregator(timeZone: WhereCoreTestSupport.pacific),
        )
        let earlier = Self.evidence(
            on: WhereCoreTestSupport.iso("2026-11-01T01:30:00-07:00"),
            note: "PDT",
        )
        let later = Self.evidence(
            on: WhereCoreTestSupport.iso("2026-11-01T01:15:00-08:00"),
            note: "PST",
        )
        let tied = Self.evidence(on: later.capturedAt, note: "also PST")
        let last = Self.evidence(
            on: WhereCoreTestSupport.iso("2026-12-31T23:59:59-08:00"),
            note: "last",
        )
        let next = Self.evidence(
            on: WhereCoreTestSupport.iso("2027-01-01T00:00:00-08:00"),
            note: "next",
        )
        try await store.perform {
            for item in [next, last, later, tied, earlier] {
                try await store.write(evidence: item, blob: nil)
            }
        }

        let days = try await reader.groupedByDay(for: 2026)
        let repeated = CalendarDay(year: 2026, month: 11, day: 1)
        let expected = [earlier] + [later, tied].sorted { $0.id.uuidString < $1.id.uuidString }
        #expect(days == [repeated: expected, CalendarDay.lastDay(ofYear: 2026): [last]])
        #expect(try await reader.dayKeys(for: 2026) == Set(days.keys))
    }

    @Test func detailDistinguishesNoteReplacementAndMissingRecord() async throws {
        let store = try SwiftDataStore.inMemory()
        let reader = EvidenceReader(store: store, aggregator: Self.aggregator)
        let day = CalendarDay(year: 2026, month: 10, day: 14)
        let item = Self.evidence(on: Self.date(2026, 10, 14), note: "Note")
        try await store.perform { try await store.write(evidence: item, blob: nil) }
        let note = try #require(try await reader.detail(for: item.id, on: day))
        #expect(note.evidence == item)
        #expect(note.blob == nil)

        let replacement = Data("Attachment".utf8)
        try await store.perform { try await store.write(evidence: item, blob: replacement) }
        #expect(try await reader.detail(for: item.id, on: day)?.blob == replacement)
        #expect(try await reader.detail(for: item.id, on: day.adding(days: 1)) == nil)
        try await store.perform {
            try await store.clear(
                in: Self.aggregator.yearInterval(year: 2026),
                manualDays: day ... day,
                changedBy: CurrentRecordingDevice.preview.id,
            )
        }
        #expect(try await reader.detail(for: item.id, on: day) == nil)
    }
}

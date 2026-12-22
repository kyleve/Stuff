import Foundation

/// The pure read path over user-attached `Evidence`, parallel to `ReportReader`
/// for day/region reports. Turns the store's `capturedAt`-indexed evidence into
/// the per-year list, per-day keys, and attachment bytes the evidence viewer and
/// the calendar day badge consume.
///
/// Reads only — evidence *writes* go through `DayJournal.addEvidence`. Holds no
/// mutable state (just the store + the calendar policy), so it's a cheap
/// `Sendable` value each collaborator that needs reads can keep its own copy of.
public struct EvidenceReader: Sendable {
    let store: any WhereStore
    let aggregator: DayAggregator

    /// Use this calendar for the capture dates displayed alongside the calendar badges.
    public var calendar: Calendar {
        aggregator.calendar
    }

    /// Every piece of evidence captured in `year`, sorted ascending by
    /// `capturedAt` (the store's sort order).
    public func list(for year: Int) async throws -> [Evidence] {
        try await store.evidence(in: aggregator.yearInterval(year: year))
    }

    /// A synced batch can contain several items with identical capture times.
    /// Break ties by identifier so the same rows are stable across refreshes.
    public func groupedByDay(for year: Int) async throws -> [CalendarDay: [Evidence]] {
        let records = try await list(for: year).sorted { lhs, rhs in
            if lhs.capturedAt == rhs.capturedAt {
                return lhs.id.uuidString < rhs.id.uuidString
            }
            return lhs.capturedAt < rhs.capturedAt
        }
        return Dictionary(grouping: records) { CalendarDay(from: $0.capturedAt, in: calendar) }
    }

    public func dayKeys(for year: Int) async throws -> Set<CalendarDay> {
        try await Set(groupedByDay(for: year).keys)
    }

    public struct Detail: Sendable, Equatable {
        public let evidence: Evidence
        public let blob: Data?
    }

    /// An item can move or disappear before the scene refreshes its list.
    /// Return nil only for a missing or moved item. A note is a valid detail
    /// with no bytes. A commit crossing the two reads invalidates the pair.
    public func detail(for id: Evidence.ID, on day: CalendarDay) async throws -> Detail? {
        try await store.readSnapshot {
            guard let item = try await store.evidence(withID: id),
                  CalendarDay(from: item.capturedAt, in: calendar) == day
            else { return nil }
            return try await Detail(evidence: item, blob: store.evidenceBlob(for: id))
        }
    }

    /// The attachment bytes for a single evidence record, or `nil` when it has
    /// no stored blob.
    public func blob(for id: UUID) async throws -> Data? {
        try await store.evidenceBlob(for: id)
    }
}

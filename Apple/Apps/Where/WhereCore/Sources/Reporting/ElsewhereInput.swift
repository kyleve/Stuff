import Foundation
import RegionKit

/// A coherent, policy-filtered year snapshot for the optional Elsewhere projection.
/// Raw evidence revisions remain part of equality even when day totals do not change.
public struct ElsewhereInput: Hashable, Sendable {
    public let report: YearReport
    public let primaryRegions: Set<Region>
    public let history: LocationHistoryProjection
    public let manualDays: [DayPresence]
    public let calendar: Calendar
    /// Distinct days with any non-primary presence, including days also spent in a primary region.
    public let dayCount: Int

    public init(
        report: YearReport,
        primaryRegions: Set<Region>,
        history: LocationHistoryProjection,
        manualDays: [DayPresence],
        calendar: Calendar,
    ) {
        self.report = report
        self.primaryRegions = primaryRegions
        self.history = history
        self.manualDays = manualDays
        self.calendar = calendar
        // A day can appear on multiple cards. Count it once in the report before resolving names.
        dayCount = report.days.count { !$0.regions.isSubset(of: primaryRegions) }
    }

    public var hasVisits: Bool {
        dayCount > 0
    }
}

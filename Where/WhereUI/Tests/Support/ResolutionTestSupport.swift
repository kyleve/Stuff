import Foundation
import RegionKit
import WhereCore

enum ResolutionTestSupport {
    static let change = AbruptChangeIssue(
        earlierDay: DayPresence(
            day: CalendarDay(year: 2026, month: 1, day: 1),
            regions: [.california],
        ),
        laterDay: DayPresence(
            day: CalendarDay(year: 2026, month: 1, day: 2),
            regions: [.newYork],
        ),
    )

    static func scan(
        issues: [any DataIssue] = [],
        reviews: [GPSCorrectionReview] = [],
        history: [FlightAssessment] = [],
    ) -> DataIssueScanResult {
        DataIssueScanResult(
            revision: UUID(),
            issues: issues,
            reviews: reviews,
            completedFlights: history,
            nextReassessmentAt: nil,
        )
    }
}

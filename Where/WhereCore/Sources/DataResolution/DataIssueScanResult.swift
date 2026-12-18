import Foundation

/// One coherent scan publication for badges, live flight notices, and reviews.
public struct DataIssueScanResult: Sendable {
    public let revision: UUID
    public let issues: [any DataIssue]
    public let reviews: [GPSCorrectionReview]
    /// Historical flights remain visible after a correction proposal is dismissed.
    public let completedFlights: [FlightAssessment]
    /// Groups and original reviews always travel together under one revision.
    public let journeys: [FlightJourney]
    public let nextReassessmentAt: Date?

    public init(
        revision: UUID,
        issues: [any DataIssue],
        reviews: [GPSCorrectionReview],
        completedFlights: [FlightAssessment],
        journeys: [FlightJourney],
        nextReassessmentAt: Date?,
    ) {
        self.revision = revision
        self.issues = issues
        self.reviews = reviews
        self.completedFlights = completedFlights
        self.journeys = journeys
        self.nextReassessmentAt = nextReassessmentAt
    }

    public func journeys(for review: GPSCorrectionReview) -> [FlightJourney] {
        let recordings = Set(review.flights.map(FlightJourney.MemberID.init))
        return journeys.filter { journey in
            journey.members.contains { recordings.contains(FlightJourney.MemberID($0)) }
        }
    }
}

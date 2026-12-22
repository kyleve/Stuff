import Testing
@testable import WhereCore

struct PlannedStayEditTests {
    private let day = PlanningTestSupport.day(10, 1)

    @Test func onlyOriginalExactBoundariesIdentifyNeighbors() throws {
        let original = try PlannedStayTestSupport.stay(arrival: day, departure: day.adding(days: 4))
        let edited = try PlannedStayTestSupport.stay(
            id: original.id,
            arrival: day,
            departure: day.adding(days: 7),
        )
        let flexible = try PlanningTestSupport.stay(
            region: .california,
            arrival: original.departure.earliest,
            latestArrival: day.adding(days: 5),
            departure: day.adding(days: 10),
        )
        let overlapping = try PlannedStayTestSupport.stay(
            arrival: day.adding(days: 6),
            departure: day.adding(days: 12),
        )
        let edit = try PlannedStayEdit(
            replacing: original,
            with: edited,
            in: [flexible, overlapping, original],
        )
        #expect(edit.changes == [edited])

        let exact = try PlannedStayTestSupport.stay(
            arrival: original.departure.earliest,
            departure: day.adding(days: 10),
        )
        let flexibleEnd = try PlanningTestSupport.stay(
            region: original.region,
            arrival: day,
            departure: day.adding(days: 5),
            latestDeparture: edited.departure.latest,
            stayID: original.id,
        )
        let flexibleEdit = try PlannedStayEdit(
            replacing: original,
            with: flexibleEnd,
            in: [original, exact],
        )
        #expect(flexibleEdit.changes == [flexibleEnd])
    }

    @Test func anAmbiguousOrInvalidMoveLeavesTheOtherPlansAlone() throws {
        let shared = day.adding(days: 4)
        let original = try PlannedStayTestSupport.stay(arrival: day, departure: shared)
        let short = try PlannedStayTestSupport.stay(arrival: shared, departure: day.adding(days: 5))
        let long = try PlannedStayTestSupport.stay(arrival: shared, departure: day.adding(days: 9))
        let edited = try PlannedStayTestSupport.stay(
            id: original.id,
            arrival: day,
            departure: day.adding(days: 6),
        )
        let ambiguous = try PlannedStayEdit(
            replacing: original,
            with: edited,
            in: [long, original, short],
        )
        #expect(ambiguous.next == nil)
        let inverted = try PlannedStayEdit(replacing: original, with: edited, in: [original, short])
        #expect(inverted.next == nil)
    }
}

import Testing
@testable import WhereCore

struct PlannedStayOverlapTests {
    @Test func exactChangeOfDestinationKeepsTheDayInBothRegions() throws {
        let shared = PlanningTestSupport.day(10, 5)
        let first = try PlanningTestSupport.stay(
            region: .newYork,
            arrival: shared.adding(days: -5),
            latestArrival: shared.adding(days: -3),
            departure: shared,
        )
        let next = try PlanningTestSupport.stay(
            region: .california,
            arrival: shared,
            departure: shared.adding(days: 4),
        )
        let planning = PlanningSnapshot(stays: [next, first], homeRegion: nil)
        let today = shared.adding(days: -1)
        let overlap = try #require(planning.overlaps(asOf: today).first)
        #expect(overlap.kind == .travelDay(shared))
        #expect(overlap.certainRange == shared ... shared)
        #expect(planning.plannedPresence(on: shared, asOf: today).certainRegions == [
            first.region,
            next.region,
        ])
    }

    @Test func oneVisibleDayDoesNotByItselfMeanTravel() throws {
        let day = PlanningTestSupport.day(10, 5)
        let first = try PlanningTestSupport.stay(
            region: .newYork,
            arrival: day.adding(days: -5),
            departure: day,
        )
        let clipped = try PlanningTestSupport.stay(
            region: .california,
            arrival: day.adding(days: -3),
            departure: day.adding(days: 1),
        )
        let duplicateRegion = try PlanningTestSupport.stay(
            region: .newYork,
            arrival: day,
            departure: day.adding(days: 5),
        )
        let oneDay = try PlanningTestSupport.stay(
            region: .ontario,
            arrival: day,
            departure: day,
        )
        let sameDay = try PlanningTestSupport.stay(
            region: .newYork,
            arrival: day,
            departure: day,
        )
        let flexible = try PlanningTestSupport.stay(
            region: .california,
            arrival: day.adding(days: -1),
            latestArrival: day,
            departure: day.adding(days: 5),
        )
        for pair in [
            [first, clipped],
            [first, duplicateRegion],
            [clipped, oneDay],
            [oneDay, sameDay],
            [first, flexible],
        ] {
            let planning = PlanningSnapshot(stays: pair, homeRegion: nil)
            let overlap = try #require(planning.overlaps(asOf: day.adding(days: -1)).first)
            #expect(overlap.kind == .definite(day ... day))
        }
    }

    @Test func flagsPossibleSharedDatesWithoutClaimingTheyAreCertain() throws {
        let first = try PlanningTestSupport.stay(
            region: .newYork,
            arrival: PlanningTestSupport.day(10, 15),
            latestArrival: PlanningTestSupport.day(10, 17),
            departure: PlanningTestSupport.day(10, 30),
            latestDeparture: PlanningTestSupport.day(11, 4),
        )
        let second = try PlanningTestSupport.stay(
            region: .california,
            arrival: PlanningTestSupport.day(11, 1),
            latestArrival: PlanningTestSupport.day(11, 3),
            departure: PlanningTestSupport.day(11, 5),
            latestDeparture: PlanningTestSupport.day(11, 8),
        )
        let planning = PlanningSnapshot(stays: [first, second], homeRegion: nil)
        let overlap = try #require(planning.overlaps(asOf: PlanningTestSupport.day(9, 13)).first)
        #expect(Set([overlap.firstStayID, overlap.secondStayID]) == [first.id, second.id])
        #expect(overlap.possibleRange == PlanningTestSupport.day(11, 1) ... PlanningTestSupport.day(
            11,
            4,
        ))
        #expect(overlap.certainRange == nil)
        #expect(overlap.kind == .possible)
        #expect(planning.overlaps(asOf: PlanningTestSupport.day(11, 8)).isEmpty)
    }

    @Test func keepsSameRegionOverlapVisibleAndClipsPastSharedDays() throws {
        let first = try PlanningTestSupport.stay(
            region: .newYork,
            arrival: PlanningTestSupport.day(10, 1),
            departure: PlanningTestSupport.day(10, 10),
        )
        let second = try PlanningTestSupport.stay(
            region: .newYork,
            arrival: PlanningTestSupport.day(10, 5),
            departure: PlanningTestSupport.day(10, 15),
        )
        let overlap = try #require(PlanningSnapshot(stays: [first, second], homeRegion: nil)
            .overlaps(asOf: PlanningTestSupport.day(10, 7)).first)
        #expect(overlap.possibleRange == PlanningTestSupport.day(10, 8) ... PlanningTestSupport.day(
            10,
            10,
        ))
        #expect(overlap.certainRange == overlap.possibleRange)
    }
}

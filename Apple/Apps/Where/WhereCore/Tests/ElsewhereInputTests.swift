import RegionKit
import Testing
@testable import WhereCore

struct ElsewhereInputTests {
    @Test func eligibilityUsesConfiguredRegionsAndRecordedPresence() {
        let day = CalendarDay(year: 2026, month: 6, day: 1)
        let input = ElsewhereTestSupport.input(
            manualDays: [DayPresence(day: day, regions: [.california, .newYork, .ontario])],
            primaryRegions: [.california, .newYork, .ontario],
        )
        #expect(!input.hasVisits)
        #expect(!ElsewhereTestSupport.input().hasVisits)
        #expect(ElsewhereTestSupport.input(manualDays: [DayPresence(day: day, regions: [.other])])
            .hasVisits)
    }

    @Test func dayCountIncludesSharedDaysOnceAndHonorsCorrections() {
        let input = ElsewhereTestSupport.input(
            samples: [
                ElsewhereTestSupport.sample(ElsewhereTestSupport.vegas, day: 2),
                ElsewhereTestSupport.sample(ElsewhereTestSupport.portland, day: 2),
                ElsewhereTestSupport.sample(ElsewhereTestSupport.vegas, day: 3),
            ],
            manualDays: [
                DayPresence(
                    day: .init(year: 2026, month: 6, day: 1),
                    regions: [.california, .ontario, .france],
                ),
                DayPresence(
                    day: .init(year: 2026, month: 6, day: 3),
                    regions: [.newYork],
                    isAuthoritative: true,
                ),
                DayPresence(day: .init(year: 2026, month: 6, day: 4), regions: []),
            ],
        )

        #expect(input.dayCount == 2)
    }

    @Test func newCoordinatesChangeIdentityWithoutChangingAnnualTotals() {
        let first = ElsewhereTestSupport.sample(ElsewhereTestSupport.vegas)
        let before = ElsewhereTestSupport.input(samples: [first])
        let after = ElsewhereTestSupport.input(samples: [
            first,
            ElsewhereTestSupport.sample(ElsewhereTestSupport.portland),
        ])
        #expect(before.report == after.report)
        #expect(before != after)
    }
}

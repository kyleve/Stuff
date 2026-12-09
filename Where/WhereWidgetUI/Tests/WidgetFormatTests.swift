import Foundation
import RegionKit
import Testing
import WherePresentation
@testable import WhereWidgetUI

struct WidgetFormatTests {
    @Test func widgetYearTitleFormatsWithoutGrouping() {
        #expect(WidgetFormat.yearTitle(year: 2026) == "Days in 2026")
    }

    @Test func widgetAccessibilitySummariesUseExplicitLabelsAndVisibleRows() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/Los_Angeles"))
        let date = try #require(calendar.date(from: DateComponents(
            year: 2026,
            month: 7,
            day: 15,
            hour: 12,
        )))

        #expect(WidgetFormat.todayAccessibilityLabel(date: date) == "Today, July 15")
        #expect(
            WidgetFormat.todayAccessibilityValue(regions: [.california, .newYork])
                == "California and New York",
        )
        #expect(
            WidgetFormat.todayAccessibilityValue(regions: []) == "Nothing logged yet",
        )
        #expect(
            WidgetFormat.yearAccessibilityValue(entries: [
                RegionDays(region: .california, days: 132),
                RegionDays(region: .newYork, days: 1),
            ]) == "California: 132 days and New York: 1 day",
        )
        #expect(WidgetFormat.yearAccessibilityValue(entries: []) == "No days logged")
    }
}

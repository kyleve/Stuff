import Foundation
import RegionKit
import WhereCore
import WherePresentation

enum WidgetFormat {
    static func yearTitle(year: Int) -> String {
        String(localized: .widgetYearTitle(year.formatted(.number.grouping(.never))))
    }

    static func todayAccessibilityLabel(date: Date) -> String {
        String(localized: .widgetTodayAccessibilityLabel(
            date.formatted(.dateTime.month(.wide).day()),
        ))
    }

    static func todayAccessibilityValue(regions: [Region]) -> String {
        guard !regions.isEmpty else { return WherePresenceFormat.todayEmpty }
        return regions.map(\.localizedName).formatted(.list(type: .and))
    }

    static func yearAccessibilityValue(entries: [RegionDays]) -> String {
        guard !entries.isEmpty else { return String(localized: .widgetYearEmpty) }
        return entries.map {
            WherePresenceFormat.regionDaysAccessibility(
                region: $0.region.localizedName,
                days: WherePresenceFormat.dayCount($0.days),
            )
        }.formatted(.list(type: .and))
    }
}

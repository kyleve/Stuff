import Foundation

/// Localized presence copy used by the calendar, App Intents, and widgets.
public enum WherePresenceFormat {
    public static var todayTitle: String {
        String(localized: .widgetTodayTitle)
    }

    public static var todayEmpty: String {
        String(localized: .widgetTodayEmpty)
    }

    public static func dayCount(_ count: Int) -> String {
        String(localized: .commonDayCount(count))
    }

    public static func regionDaysAccessibility(region: String, days: String) -> String {
        String(localized: .commonRegionDaysAccessibility(region, days))
    }
}

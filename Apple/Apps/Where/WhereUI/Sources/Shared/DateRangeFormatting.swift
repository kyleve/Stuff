import Foundation
import WhereCore

enum DateRangeFormatting {
    /// The year ribbon supplies the year only for dates in the selected year.
    static func timeline(
        _ dates: ClosedRange<CalendarDay>,
        selectedYear: Int,
        calendar: Calendar,
    ) -> String {
        let start = dates.lowerBound.startOfDay(in: calendar)
        let end = dates.upperBound.startOfDay(in: calendar)
        if dates.lowerBound.year == selectedYear, dates.upperBound.year == selectedYear {
            return abbreviated(start: start, end: end, calendar: calendar)
        }
        let format = Date.IntervalFormatStyle(
            date: .abbreviated,
            time: .omitted,
            calendar: calendar,
            timeZone: calendar.timeZone,
        )
        return format.format(start ..< end)
    }

    /// Abbreviated month/day span, e.g. "Jan 3" or "Jan 3 – Jan 7".
    static func abbreviated(start: Date, end: Date, calendar: Calendar = .current) -> String {
        let format = Date.FormatStyle(calendar: calendar, timeZone: calendar.timeZone)
            .month(.abbreviated).day()
        if calendar.isDate(start, inSameDayAs: end) {
            return start.formatted(format)
        }
        return "\(start.formatted(format)) – \(end.formatted(format))"
    }

    /// Abbreviated month/day span for a `CalendarDay` range, resolved in
    /// `calendar` for display.
    static func abbreviated(
        start: CalendarDay,
        end: CalendarDay,
        calendar: Calendar = .current,
    ) -> String {
        abbreviated(
            start: start.startOfDay(in: calendar),
            end: end.startOfDay(in: calendar),
            calendar: calendar,
        )
    }
}

extension CalendarDay {
    /// A `Date` for display formatting, resolved in the current calendar.
    /// Presentation only — identity and logic use `CalendarDay` directly.
    var displayDate: Date {
        startOfDay(in: .current)
    }
}

extension DayPresence {
    /// The presence's day as a `Date` for display formatting (see
    /// `CalendarDay.displayDate`).
    var displayDate: Date {
        day.displayDate
    }
}

import Foundation
import WhereCore

/// All days in a range share the first day's display facts. Flights, attachments
/// and attention belong to a particular date and therefore always get one row.
struct CalendarInspectionRange: Identifiable {
    let first: CalendarDayInspection
    private(set) var end: CalendarDay

    var id: CalendarDay {
        first.id
    }

    var dates: ClosedRange<CalendarDay> {
        first.id ... end
    }

    static func grouped(_ days: [CalendarDayInspection]) -> [Self] {
        var rows: [Self] = []
        for day in days {
            if let previous = rows.last,
               !previous.first.hasEvent, !day.hasEvent,
               previous.first.presence == day.presence,
               previous.end.month == day.id.month,
               previous.end.adding(days: 1) == day.id
            {
                rows[rows.count - 1].end = day.id
            } else {
                rows.append(Self(first: day, end: day.id))
            }
        }
        return rows
    }
}

extension CalendarDayInspection {
    fileprivate var hasEvent: Bool {
        needsAttention || attachmentCount > 0 || !flights.isEmpty
    }
}

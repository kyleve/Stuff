import RegionKit
import SwiftUI
import WhereCore

struct CalendarDayTooltip: View {
    let day: CalendarDay
    let month: CalendarMonth
    let report: YearReportModel
    let focusedRegion: Region?
    let previous: (() -> Void)?
    let next: (() -> Void)?
    let openAttachments: (CalendarDay) -> Void
    let close: () -> Void
    @Environment(\.stylesheet) private var stylesheet

    var body: some View {
        if let cell = month.days.first(where: { $0.dayOfMonth == day.day }),
           day.year == month.year, day.month == month.month
        {
            let heading = CalendarInspectionHeading(
                day: day,
                calendar: report.calendar,
                previous: previous,
                next: next,
                close: close,
            )
            let details = CalendarInspectionFacts(
                facts: CalendarDayInspection(
                    cell: cell,
                    report: report,
                    focusedRegion: focusedRegion,
                ),
                report: report,
                focusedRegion: focusedRegion,
                openAttachments: openAttachments,
            )
            let stack = CalendarInspectionStack(heading: heading, details: details)
            let rowHeight = stylesheet.calendar.day.minHeight
            // Pin the heading when the viewport can fit it above one row of details.
            ViewThatFits(in: .vertical) {
                stack.fixedSize(horizontal: false, vertical: true)
                CalendarInspectionStack(
                    heading: heading,
                    details: ScrollView { details }
                        .frame(minHeight: rowHeight, idealHeight: 2 * rowHeight),
                )
                ScrollView { stack }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .scrollBounceBehavior(.basedOnSize)
            .padding(.horizontal, stylesheet.spacing.xxLarge)
            .padding(.vertical, stylesheet.spacing.large)
            // Reset internal scrolling and announce only changes of date. The
            // containing shell keeps animating as the drag moves within a day.
            .id(day)
        }
    }
}

private struct CalendarInspectionStack<Details: View>: View {
    let heading: CalendarInspectionHeading
    let details: Details
    @Environment(\.stylesheet) private var stylesheet

    var body: some View {
        VStack(alignment: .leading, spacing: stylesheet.spacing.medium) {
            heading
            details
        }
    }
}

#if DEBUG
    #Preview {
        let report = PreviewSupport.loadedYearReportModel()
        let month = PreviewSupport.calendarAccessibilityMonth(calendar: report.calendar)
        CalendarDayTooltip(
            day: month.firstCalendarDay,
            month: month,
            report: report,
            focusedRegion: nil,
            previous: nil,
            next: {},
            openAttachments: { _ in },
            close: {},
        )
        .whereBroadwayRoot()
    }
#endif

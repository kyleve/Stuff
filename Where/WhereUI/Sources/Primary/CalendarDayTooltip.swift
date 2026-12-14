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
            let facts = CalendarDayInspection(
                cell: cell,
                report: report,
                focusedRegion: focusedRegion,
            )
            CalendarInspectionPanel(
                heading: CalendarInspectionHeading(
                    title: WhereFormat.calendarInspectionDay(day, calendar: report.calendar),
                    abbreviatedTitle: WhereFormat.calendarInspectionDay(
                        day,
                        calendar: report.calendar,
                        abbreviated: true,
                    ),
                    previous: previous,
                    next: next,
                    close: close,
                ),
            ) {
                VStack(alignment: .leading, spacing: stylesheet.spacing.medium) {
                    CalendarInspectionFacts(
                        facts: facts,
                        report: report,
                        focusedRegion: focusedRegion,
                        openAttachments: openAttachments,
                    )
                    CalendarInspectionStatus(
                        report: report,
                        focusedRegion: focusedRegion,
                        hasAttachments: facts.attachmentCount > 0,
                        hasFlights: !facts.flights.isEmpty,
                    )
                }
            } footer: {
                EmptyView()
            }
            // Reset internal scrolling and announce only changes of date. The
            // containing shell keeps animating as the drag moves within a day.
            .id(day)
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

import RegionKit
import SwiftUI
import WhereCore

struct CalendarMonthRanges: View {
    let rows: [CalendarInspectionRange]
    let report: YearReportModel
    let focusedRegion: Region?
    let openAttachments: (CalendarDay) -> Void
    @Environment(\.stylesheet) private var stylesheet

    var body: some View {
        Grid(
            alignment: .topLeading,
            horizontalSpacing: stylesheet.spacing.large,
            verticalSpacing: stylesheet.spacing.regular,
        ) {
            ForEach(rows) { row in
                let dates = CalendarRangeDates(row: row, calendar: report.calendar)
                let details = CalendarInspectionFacts(
                    facts: row.first,
                    report: report,
                    focusedRegion: focusedRegion,
                    openAttachments: openAttachments,
                )
                Divider().gridCellUnsizedAxes(.horizontal)
                if stylesheet.calendar.month.stacksFooter {
                    dates
                    details
                } else {
                    GridRow {
                        dates
                        details
                    }
                }
            }
        }
    }
}

private struct CalendarRangeDates: View {
    let row: CalendarInspectionRange
    let calendar: Calendar

    var body: some View {
        Text(WhereFormat.calendarInspectionRange(row.dates))
            .font(.subheadline.weight(.semibold))
            .monospacedDigit()
            .fixedSize()
            .accessibilityLabel(WhereFormat.calendarDateRange(row.dates, calendar: calendar))
    }
}

#if DEBUG
    #Preview {
        let report = PreviewSupport.loadedYearReportModel()
        let month = PreviewSupport.calendarAccessibilityMonth(calendar: report.calendar)
        CalendarMonthRanges(
            rows: CalendarInspectionRange.grouped(month.days.map {
                CalendarDayInspection(cell: $0, report: report, focusedRegion: nil)
            }),
            report: report,
            focusedRegion: nil,
            openAttachments: { _ in },
        )
        .whereBroadwayRoot()
    }
#endif

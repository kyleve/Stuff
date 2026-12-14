import RegionKit
import SwiftUI
import WhereCore

struct CalendarMonthTooltip: View {
    let month: CalendarMonth
    let report: YearReportModel
    let focusedRegion: Region?
    let isAvailable: Bool
    let showMonth: () -> Void
    let openAttachments: (CalendarDay) -> Void
    let close: () -> Void
    @Environment(\.stylesheet) private var stylesheet

    var body: some View {
        let days = month.days.map {
            CalendarDayInspection(cell: $0, report: report, focusedRegion: focusedRegion)
        }
        CalendarInspectionPanel(
            heading: CalendarInspectionHeading(
                title: WhereFormat.calendarMonthAndYear(
                    month.startOfMonth,
                    calendar: report.calendar,
                ),
                abbreviatedTitle: WhereFormat.calendarMonthAndYear(
                    month.startOfMonth,
                    calendar: report.calendar,
                    abbreviated: true,
                ),
                previous: nil,
                next: nil,
                close: close,
            ),
        ) {
            VStack(alignment: .leading, spacing: stylesheet.spacing.large) {
                CalendarInspectionStatus(
                    report: report,
                    focusedRegion: focusedRegion,
                    hasAttachments: days.contains { $0.attachmentCount > 0 },
                    hasFlights: days.contains { !$0.flights.isEmpty },
                )
                CalendarMonthRanges(
                    rows: CalendarInspectionRange.grouped(days),
                    report: report,
                    focusedRegion: focusedRegion,
                    openAttachments: openAttachments,
                )
            }
        } footer: {
            CalendarInspectionZoom(isAvailable: isAvailable, showMonth: showMonth)
        }
        // A refresh can change any range while preserving the user's place.
        // Reset the scroll view and move focus only when changing months.
        .id(month.firstCalendarDay)
    }
}

private struct CalendarInspectionZoom: View {
    let isAvailable: Bool
    let showMonth: () -> Void
    @Environment(\.stylesheet) private var stylesheet

    var body: some View {
        VStack(alignment: .leading, spacing: stylesheet.spacing.medium) {
            if !isAvailable {
                Text(.calendarTooltipUnavailable)
                    .font(.footnote)
            }
            CalendarShowMonthButton(showMonth: showMonth)
        }
    }
}

private struct CalendarShowMonthButton: View {
    let showMonth: () -> Void

    var body: some View {
        Button(action: showMonth) {
            Text(.calendarTooltipShowMonth)
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .accessibilityIdentifier("calendar.tooltip.showMonth")
    }
}

#if DEBUG
    #Preview {
        let report = PreviewSupport.loadedYearReportModel()
        CalendarMonthTooltip(
            month: PreviewSupport.calendarAccessibilityMonth(calendar: report.calendar),
            report: report,
            focusedRegion: nil,
            isAvailable: true,
            showMonth: {},
            openAttachments: { _ in },
            close: {},
        )
        .whereBroadwayRoot()
    }
#endif

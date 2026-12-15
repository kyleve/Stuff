import BroadwayUI
import RegionKit
import SwiftUI
import WhereCore

struct CalendarInspectionTooltip: ViewModifier {
    @Bindable var inspection: CalendarInspection
    let months: [CalendarMonth]
    let report: YearReportModel
    let focusedRegion: Region?
    let onReveal: (CalendarDay) -> Void
    @Environment(\.calendarActive) private var active
    @Environment(\.openCalendarAttachments) private var open

    func body(content: Content) -> some View {
        content.tooltip(target: $inspection.target) { day in
            if let month = months.first(where: { $0.year == day.year && $0.month == day.month }),
               let cell = month.days.first(where: { $0.dayOfMonth == day.day })
            {
                CalendarDayTooltip(
                    facts: CalendarDayInspection(
                        cell: cell,
                        report: report,
                        focusedRegion: focusedRegion,
                    ),
                    report: report,
                    focusedRegion: focusedRegion,
                    previous: inspection.previousDay.map { day in { onReveal(day) } },
                    next: inspection.nextDay.map { day in { onReveal(day) } },
                    openAttachments: openAttachments,
                    close: { inspection.target = nil },
                )
            }
        }
    }

    private func openAttachments(_ day: CalendarDay) {
        guard active, day.year == report.selectedYear, let open else { return }
        open(day)
        inspection.dismiss()
    }
}

private struct CalendarAttachmentRoute: Identifiable {
    let day: CalendarDay
    var id: CalendarDay {
        day
    }
}

extension EnvironmentValues {
    @Entry var calendarActive = true
    @Entry var calendarAttachmentsPresented = false
    @Entry fileprivate var openCalendarAttachments: (@MainActor (CalendarDay) -> Void)?
}

/// Keep the sheet above the compact/expanded navigation branches. A fold
/// replaces the day grid but retains the current calendar opening.
struct CalendarAttachmentPresenter<Owner: Equatable>: ViewModifier {
    let report: YearReportModel
    let owner: Owner
    @Environment(\.openCalendarAttachments) private var inheritedAction
    @State private var route: CalendarAttachmentRoute?

    func body(content: Content) -> some View {
        // Standalone calendars own the presentation only when no navigation host does.
        if inheritedAction != nil {
            content
        } else {
            content
                .environment(\.calendarAttachmentsPresented, route != nil)
                .environment(\.openCalendarAttachments) { day in
                    route = CalendarAttachmentRoute(day: day)
                }
                .sheet(item: $route) { item in
                    CalendarAttachmentsView(day: item.day, report: report)
                }
                .onChange(of: owner) { route = nil }
                .onChange(of: report.selectedYear) { route = nil }
        }
    }
}

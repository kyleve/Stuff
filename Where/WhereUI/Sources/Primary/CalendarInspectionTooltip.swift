import BroadwayUI
import RegionKit
import SwiftUI
import WhereCore

struct CalendarInspectionTooltip: ViewModifier {
    @Bindable var inspection: CalendarInspection
    let months: [CalendarMonth]
    let report: YearReportModel
    let focusedRegion: Region?
    let presentation: CalendarPresentationState
    let onExpand: (CalendarPresentationState.Target) -> Void
    let onReveal: (CalendarDay) -> Void
    @Environment(\.calendarActive) private var active
    @Environment(\.openCalendarAttachments) private var open
    @State private var localRoute: CalendarAttachmentRoute?

    func body(content: Content) -> some View {
        content
            .tooltip(target: $inspection.target) { selection in
                if let month = months.first(where: { $0.firstCalendarDay == selection.month }) {
                    card(selection, in: month)
                }
            }
            .sheet(item: $localRoute) { route in
                CalendarAttachmentsView(day: route.day, report: report)
            }
            .onChange(of: report.selectedYear) { localRoute = nil }
    }

    @ViewBuilder
    private func card(
        _ selection: CalendarInspection.Selection,
        in month: CalendarMonth,
    ) -> some View {
        switch selection {
            case let .day(day):
                CalendarDayTooltip(
                    day: day,
                    month: month,
                    report: report,
                    focusedRegion: focusedRegion,
                    previous: inspection.previousDay.map { day in { onReveal(day) } },
                    next: inspection.nextDay.map { day in { onReveal(day) } },
                    openAttachments: openAttachments,
                    close: { inspection.target = nil },
                )
            case let .month(first):
                let destination = CalendarPresentationState.Target.month(first)
                CalendarMonthTooltip(
                    month: month,
                    report: report,
                    focusedRegion: focusedRegion,
                    isAvailable: presentation.isAvailable(destination),
                    showMonth: {
                        guard active else { return }
                        if presentation.isAvailable(destination) {
                            inspection.dismiss()
                        }
                        onExpand(destination)
                    },
                    openAttachments: openAttachments,
                    close: { inspection.target = nil },
                )
        }
    }

    private func openAttachments(_ day: CalendarDay) {
        guard active, day.year == report.selectedYear else { return }
        if let open {
            open(day)
        } else {
            localRoute = CalendarAttachmentRoute(day: day)
        }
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
    @State private var route: CalendarAttachmentRoute?

    func body(content: Content) -> some View {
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

import BroadwayUI
import SFSafeSymbols
import SwiftUI
import WhereCore

struct CalendarInspectionHeading: View {
    let day: CalendarDay
    let calendar: Calendar
    let previous: (() -> Void)?
    let next: (() -> Void)?
    let close: () -> Void
    @AccessibilityFocusState private var focused: Bool
    @Environment(\.isTooltipPresented) private var isPresented
    @Environment(\.stylesheet) private var stylesheet

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: stylesheet.spacing.medium) {
            Text(WhereFormat.calendarInspectionDay(
                day,
                calendar: calendar,
                abbreviated: stylesheet.calendar.month.stacksFooter,
            ))
            .font(.headline)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityLabel(WhereFormat.calendarInspectionDay(day, calendar: calendar))
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("calendar.tooltip.heading")
            .accessibilityFocused($focused)
            .accessibilityActions {
                if let previous {
                    Button(String(localized: .calendarTooltipPreviousDay), action: previous)
                }
                if let next {
                    Button(String(localized: .calendarTooltipNextDay), action: next)
                }
            }
            CalendarInspectionCloseButton(close: close)
        }
        .onChange(of: isPresented, initial: true) { _, visible in focused = visible }
    }
}

private struct CalendarInspectionCloseButton: View {
    let close: () -> Void

    var body: some View {
        Button(action: close) {
            Label(String(localized: .calendarTooltipClose), systemSymbol: .xmarkCircleFill)
                .labelStyle(.iconOnly)
                .font(.title2)
                .foregroundStyle(.secondary)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("calendar.tooltip.close")
    }
}

#if DEBUG
    #Preview {
        CalendarInspectionHeading(
            day: CalendarDay(year: 2026, month: 10, day: 14),
            calendar: PreviewSupport.loadedYearReportModel().calendar,
            previous: {},
            next: {},
            close: {},
        )
        .whereBroadwayRoot()
    }
#endif

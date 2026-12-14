import SwiftUI
import WhereCore

/// Keep the full date readable when the one-day controls need their own line.
struct PlannedStayDateRow: View {
    let boundaryTitle: String
    let title: String
    @Binding var selection: Date
    let earliest: Date?
    @Environment(\.stylesheet) private var stylesheet

    var body: some View {
        let field = String(localized: .plannedStayEditorBoundaryAccessibility(boundaryTitle, title))
        let picker = WhereDatePicker(
            title,
            selection: $selection,
            earliest: earliest,
            accessibilityTitle: field,
            displayedComponents: .date,
        )
        .datePickerStyle(.compact)
        let stepper = PlannedStayDayStepper(
            field: field,
            selection: $selection,
            earliest: earliest,
        )
        ViewThatFits(in: .horizontal) {
            HStack(spacing: stylesheet.spacing.small) {
                picker
                stepper
            }
            VStack(alignment: .trailing) {
                picker
                stepper
            }
        }
    }
}

private struct PlannedStayDayStepper: View {
    let field: String
    @Binding var selection: Date
    let earliest: Date?
    @Environment(\.calendar) private var calendar

    private var day: CalendarDay {
        CalendarDay(from: selection, in: calendar)
    }

    private var canDecrement: Bool {
        guard let earliest else { return true }
        return day > CalendarDay(from: earliest, in: calendar)
    }

    var body: some View {
        let decrease: (() -> Void)? = canDecrement ? { decrement() } : nil
        let value = WhereFormat.plannedStayWindow(.init(exact: day), calendar: calendar)
        Stepper(
            label: { Text(String(localized: .plannedStayEditorAdjustDay(field))) },
            onIncrement: { selection = day.adding(days: 1).startOfDay(in: calendar) },
            onDecrement: decrease,
        )
        .labelsHidden()
        .accessibilityValue(value)
    }

    private func decrement() {
        // Holding minus can repeat before the stepper renders its disabled state.
        guard canDecrement else { return }
        selection = day.adding(days: -1).startOfDay(in: calendar)
    }
}

#if DEBUG
    #Preview {
        Form {
            PlannedStayDateRow(
                boundaryTitle: String(localized: .plannedStayEditorArrival),
                title: String(localized: .plannedStayEditorExactDate),
                selection: .constant(PreviewSupport.referenceNow),
                earliest: nil,
            )
        }
        .whereBroadwayRoot()
    }
#endif

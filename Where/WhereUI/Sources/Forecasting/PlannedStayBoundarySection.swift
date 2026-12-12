import SwiftUI

/// The same exact/flexible controls for arrival and inclusive departure.
struct PlannedStayBoundarySection: View {
    let title: String
    @Binding var boundary: PlannedStayEditorModel.Boundary
    let adjustment: String?

    var body: some View {
        Section {
            FlexibleStayDatesToggle(title: title, isFlexible: $boundary.isFlexible)

            WhereDatePicker(
                String(localized: boundary.isFlexible
                    ? .plannedStayEditorEarliest
                    : .plannedStayEditorExactDate),
                selection: $boundary.earliest,
                accessibilityTitle: String(localized: .plannedStayEditorBoundaryAccessibility(
                    title,
                    String(localized: boundary.isFlexible
                        ? .plannedStayEditorEarliest
                        : .plannedStayEditorExactDate),
                )),
                displayedComponents: .date,
            )
            if boundary.isFlexible {
                WhereDatePicker(
                    String(localized: .plannedStayEditorLatest),
                    selection: $boundary.latest,
                    earliest: boundary.earliest,
                    accessibilityTitle: String(localized: .plannedStayEditorBoundaryAccessibility(
                        title,
                        String(localized: .plannedStayEditorLatest),
                    )),
                    displayedComponents: .date,
                )
            }
        } header: {
            Text(title)
        } footer: {
            if let adjustment {
                Text(adjustment)
            }
        }
    }
}

private struct FlexibleStayDatesToggle: View {
    let title: String
    @Binding var isFlexible: Bool

    var body: some View {
        Toggle(String(localized: .plannedStayEditorFlexibleDates), isOn: $isFlexible)
            .accessibilityLabel(String(localized: .plannedStayEditorBoundaryAccessibility(
                title,
                String(localized: .plannedStayEditorFlexibleDates),
            )))
    }
}

#if DEBUG
    #Preview {
        Form {
            PlannedStayBoundarySection(
                title: String(localized: .plannedStayEditorArrival),
                boundary: .constant(.init(date: PreviewSupport.referenceNow)),
                adjustment: nil,
            )
        }
        .whereBroadwayRoot()
    }
#endif

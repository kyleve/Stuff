import SwiftUI

/// Shrink-wrap a short card. Keep the heading and primary action pinned when
/// possible. At very large text sizes even those two can exceed the viewport.
struct CalendarInspectionPanel<Details: View, Footer: View>: View {
    let heading: CalendarInspectionHeading
    @ViewBuilder let details: Details
    @ViewBuilder let footer: Footer
    @Environment(\.stylesheet) private var stylesheet

    var body: some View {
        let stack = CalendarInspectionStack(heading: heading, details: details, footer: footer)
        let rowHeight = stylesheet.calendar.day.minHeight
        ViewThatFits(in: .vertical) {
            stack.fixedSize(horizontal: false, vertical: true)
            CalendarInspectionStack(
                heading: heading,
                details: ScrollView { details }
                    .frame(minHeight: rowHeight, idealHeight: 2 * rowHeight),
                footer: footer,
            )
            ScrollView { stack }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .scrollBounceBehavior(.basedOnSize)
        .padding(.horizontal, stylesheet.spacing.xxLarge)
        .padding(.vertical, stylesheet.spacing.large)
    }
}

private struct CalendarInspectionStack<Details: View, Footer: View>: View {
    let heading: CalendarInspectionHeading
    let details: Details
    let footer: Footer
    @Environment(\.stylesheet) private var stylesheet

    var body: some View {
        VStack(alignment: .leading, spacing: stylesheet.spacing.medium) {
            heading
            details
            footer
        }
    }
}

#if DEBUG
    #Preview {
        CalendarInspectionPanel(
            heading: CalendarInspectionHeading(
                title: WhereFormat.calendarMonthAndYear(
                    PreviewSupport.referenceNow,
                    calendar: PreviewSupport.loadedYearReportModel().calendar,
                ),
                previous: nil,
                next: nil,
                close: {},
            ),
            details: { Text(.calendarSpanNeedsLocationAccessibility) },
            footer: { EmptyView() },
        )
        .whereBroadwayRoot()
    }
#endif

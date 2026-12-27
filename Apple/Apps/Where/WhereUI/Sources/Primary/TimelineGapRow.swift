import SwiftUI
import WhereCore

/// Keep the rail and dates visible without assigning an unplanned day to a region.
struct TimelineGapRow: View {
    let dates: ClosedRange<CalendarDay>
    let calendar: Calendar
    let selectedYear: Int
    let isFirst: Bool
    let isLast: Bool
    @Environment(\.stylesheet) private var stylesheet

    var body: some View {
        let rail = stylesheet.timeline.rail
        let row = stylesheet.timeline.row
        let days = dates.lowerBound.dayCount(through: dates.upperBound)
        let dateRange = DateRangeFormatting.timeline(
            dates,
            selectedYear: selectedYear,
            calendar: calendar,
        )
        let sizing = row.sizing(for: days)
        let height = sizing.baseHeight
            + row.yearScaleHeight * CGFloat(days) / CGFloat(calendar.dayCount(ofYear: selectedYear))
        let layout = row.stacksDayCount
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: row.labelSpacing))
            : AnyLayout(HStackLayout(alignment: .center, spacing: row.spacing))

        layout {
            Text(dateRange)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(WhereFormat.dayCount(days))
                .monospacedDigit()
        }
        .font(.subheadline)
        .foregroundStyle(.secondary)
        .frame(minHeight: height)
        .padding(.horizontal, row.horizontalPadding)
        .padding(.leading, rail.nodeSize + rail.toCardSpacing)
        .padding(.vertical, sizing.verticalPadding + row.gap / 2)
        .background(alignment: .leading) {
            PresenceJourneyRail(
                tint: .secondary,
                marker: .gap,
                isFirst: isFirst,
                isLast: isLast,
            )
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(WhereFormat.timelineGapAccessibility(range: dateRange, days: days))
    }
}

#if DEBUG
    #Preview("Between stays") {
        let year = PreviewSupport.year
        TimelineGapRow(
            dates: CalendarDay(year: year, month: 12, day: 29)
                ... CalendarDay(year: year + 1, month: 1, day: 5),
            calendar: Calendar(identifier: .gregorian),
            selectedYear: year,
            isFirst: false,
            isLast: false,
        )
        .padding()
        .whereBroadwayRoot()
    }
#endif

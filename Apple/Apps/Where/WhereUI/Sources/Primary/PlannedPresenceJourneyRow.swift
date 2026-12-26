import RegionKit
import SwiftUI
import WhereCore
import WherePresentation

/// A lighter hatched journey row for the future slice of a planned stay.
struct PlannedPresenceJourneyRow: View {
    let item: PlanningTimelineItem
    let calendar: Calendar
    let selectedYear: Int
    let isFirst: Bool
    let isLast: Bool
    let cardPosition: PresenceJourneyCardPosition

    @Environment(\.stylesheet) private var stylesheet
    @Environment(\.regionStyles) private var regionStyles

    var body: some View {
        let timeline = stylesheet.timeline
        let rail = timeline.rail
        let row = timeline.row
        let planned = timeline.planned
        let style = regionStyles.style(for: item.region)
        let dateRange = DateRangeFormatting.timeline(
            item.start ... item.end,
            selectedYear: selectedYear,
            calendar: calendar,
        )
        HStack(spacing: rail.toCardSpacing) {
            Color.clear
                .frame(width: rail.nodeSize)

            PlannedPresenceJourneyCardContent(
                regionName: item.region.localizedName,
                dateRange: dateRange,
                dayCount: item.dayCount,
                detailLabel: WhereFormat.planningMembership(item.membership),
                daysInYear: calendar.dayCount(ofYear: selectedYear),
                position: cardPosition,
                tint: style.tint,
            )
            .background {
                PlannedPresenceJourneyBackground(
                    position: cardPosition,
                    tint: style.tint,
                )
            }
            .overlay {
                PresenceJourneyCardBorder(
                    position: cardPosition,
                    cornerRadius: row.cornerRadius,
                    color: style.tint.opacity(planned.borderOpacity),
                    lineWidth: row.borderWidth,
                )
            }
        }
        .padding(cardPosition.gapEdges, row.gap / 2)
        .background(alignment: .leading) {
            PresenceJourneyRail(
                tint: style.tint.opacity(planned.labelOpacity),
                marker: .region(style.emoji),
                isFirst: isFirst,
                isLast: isLast,
            )
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(WhereFormat.planningRowAccessibility(
            region: item.region.localizedName,
            range: dateRange,
            days: item.dayCount,
            membership: item.membership,
        ))
    }
}

#if DEBUG
    #Preview {
        let report = PreviewSupport.plannedStayYearReportModel()
        if let item = PlanningTimelineItem.items(
            planning: report.forecasts.planning,
            in: CalendarDay.yearRange(PreviewSupport.year),
            today: report.forecasts.today,
        ).first {
            PlannedPresenceJourneyRow(
                item: item,
                calendar: report.calendar,
                selectedYear: report.selectedYear,
                isFirst: true,
                isLast: true,
                cardPosition: .standalone,
            )
            .padding()
            .whereBroadwayRoot()
        }
    }
#endif

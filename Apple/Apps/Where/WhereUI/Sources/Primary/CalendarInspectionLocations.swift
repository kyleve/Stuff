import RegionKit
import SFSafeSymbols
import SwiftUI
import WhereCore

struct CalendarInspectionLocations: View {
    let facts: CalendarDayInspection
    let focusedRegion: Region?
    @Environment(\.stylesheet) private var stylesheet

    var body: some View {
        let regions = facts.presence.regions
        VStack(alignment: .leading, spacing: stylesheet.spacing.xSmall) {
            ForEach(regions, id: \.self) { region in
                CalendarInspectionLocation(
                    region: region,
                    membership: facts.presence.memberships[region],
                )
            }
            if facts.needsAttention {
                Label(
                    String(localized: .calendarSpanNeedsLocationAccessibility),
                    systemSymbol: .exclamationmarkCircle,
                )
            } else if regions.isEmpty {
                Text(emptyDescription)
            }
        }
        .font(.subheadline)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }

    private var emptyDescription: String {
        if let focusedRegion {
            return String(localized: .calendarTooltipEmptyRegion(focusedRegion.localizedName))
        }
        return String(localized: .calendarTooltipEmpty)
    }
}

private struct CalendarInspectionLocation: View {
    let region: Region
    let membership: PlanningDayPresence.Membership?
    @Environment(\.stylesheet) private var stylesheet
    @Environment(\.regionStyles) private var regionStyles

    var body: some View {
        let diameter = stylesheet.calendar.dotSize
        HStack(spacing: stylesheet.spacing.medium) {
            Circle()
                .fill(regionStyles.style(for: region).tint)
                .frame(width: diameter, height: diameter)
                .accessibilityHidden(true)
            if let membership {
                Text(String(localized: .planningCalendarMonthSummary(
                    region.localizedName,
                    WhereFormat.planningMembership(membership),
                )))
            } else {
                Text(region.localizedName)
            }
        }
    }
}

#if DEBUG
    #Preview {
        let report = PreviewSupport.loadedYearReportModel()
        let month = PreviewSupport.calendarAccessibilityMonth(calendar: report.calendar)
        CalendarInspectionLocations(
            facts: CalendarDayInspection(cell: month.days[9], report: report, focusedRegion: nil),
            focusedRegion: nil,
        )
        .whereBroadwayRoot()
    }
#endif

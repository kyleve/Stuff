import RegionKit
import SwiftUI

struct CalendarInspectionStatus: View {
    let facts: CalendarDayInspection
    let report: YearReportModel
    let focusedRegion: Region?
    @Environment(\.stylesheet) private var stylesheet

    var body: some View {
        let hasAttachments = facts.attachmentCount > 0
        VStack(alignment: .leading, spacing: stylesheet.spacing.xSmall) {
            if focusedRegion != nil, !facts.flights.isEmpty || hasAttachments {
                Text(.calendarTooltipAllRegions)
            }
            if hasAttachments {
                Text(.calendarTooltipNotes)
            }
            if report.hasCalendarInspectionFailure {
                Text(.calendarTooltipError)
                Button(String(localized: .commonRetry)) {
                    Task { await report.retryCalendarInspection() }
                }
            } else if report.isLoadingEvidence || report.dataIssueScan == nil
                || (report.showsEstimatedTimeAndPlanning && !report.forecasts.hasLoaded)
            {
                Text(.primaryLoading)
            }
        }
        .font(.footnote)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

#if DEBUG
    #Preview {
        let fixture = CalendarInspectionFixture()
        CalendarInspectionStatus(
            facts: fixture.facts(focusedRegion: .california),
            report: fixture.report,
            focusedRegion: .california,
        )
        .whereBroadwayRoot()
    }
#endif

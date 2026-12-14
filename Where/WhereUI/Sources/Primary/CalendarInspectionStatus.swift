import RegionKit
import SwiftUI

struct CalendarInspectionStatus: View {
    let report: YearReportModel
    let focusedRegion: Region?
    let hasAttachments: Bool
    let hasFlights: Bool
    @Environment(\.stylesheet) private var stylesheet

    var body: some View {
        VStack(alignment: .leading, spacing: stylesheet.spacing.xSmall) {
            if focusedRegion != nil, hasFlights || hasAttachments {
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
        CalendarInspectionStatus(
            report: PreviewSupport.loadedYearReportModel(),
            focusedRegion: .california,
            hasAttachments: true,
            hasFlights: true,
        )
        .whereBroadwayRoot()
    }
#endif

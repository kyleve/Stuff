import SFSafeSymbols
import SwiftUI
import WhereCore

/// The selected calendar and its empty state share the Locations toolbar.
struct LocationsDetailContent: View {
    let report: YearReportModel
    let navigation: LocationsView.Navigation
    let arrangement: AdaptivePaneArrangement

    var body: some View {
        Group {
            if case .columns = arrangement {
                LocationDetailPaneContainer(report: report, navigation: navigation)
            } else if let calendar = navigation.calendar {
                LocationsRegionCalendar(
                    report: report,
                    navigation: navigation,
                    calendar: calendar,
                    showsEstimateCard: true,
                )
                .id(calendar.id)
            } else {
                LocationsNoRegion(showsDescription: !report.locationRegions.isEmpty)
            }
        }
        .toolbar { LocationsToolbar(report: report, navigation: navigation) }
    }
}

struct LocationsRegionCalendar: View {
    let report: YearReportModel
    @Bindable var navigation: LocationsView.Navigation
    let calendar: LocationsView.CalendarOpening
    let showsEstimateCard: Bool
    var showsZoomAction = true
    var onPresentationReady: (() -> Void)?

    var body: some View {
        CalendarContentView(
            focusedRegion: calendar.selection.region,
            report: report,
            showsEstimateCard: showsEstimateCard,
            showsPlanningAction: false,
            showsZoomAction: showsZoomAction,
            presentationState: calendar.zoom,
            persistenceKey: .region(calendar.selection.region),
            scrollRole: LocationsView.ScrollRole.calendar,
            planningDestination: $navigation.planningDestination,
            onPresentationReady: onPresentationReady,
        )
        .transformEnvironment(\.calendarActive) { active in
            active = active && navigation.calendar?.id == calendar.id &&
                navigation.flightReview == nil && !navigation.showingResolution &&
                navigation.planningDestination == nil
        }
    }
}

struct LocationsNoRegion: View {
    let showsDescription: Bool

    var body: some View {
        ContentUnavailableView {
            Label(String(localized: .locationsNoRegionTitle), systemSymbol: .calendar)
        } description: {
            if showsDescription {
                Text(String(localized: .locationsNoRegionDescription))
            }
        }
    }
}

#if DEBUG
    #Preview {
        let report = PreviewSupport.loadedYearReportModel()
        let navigation = LocationsView.Navigation(report: report)
        let _ = navigation.select(region: .california)
        NavigationStack {
            LocationsDetailContent(
                report: report,
                navigation: navigation,
                arrangement: .compact,
            )
        }
        .whereTooltipContainer()
        .whereBroadwayRoot()
    }
#endif

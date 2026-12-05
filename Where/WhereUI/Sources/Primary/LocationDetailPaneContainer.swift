import SwiftUI

/// Navigation selects the live calendar. SwiftUI retains the outgoing view for its
/// removal transition, so an interrupted exit cannot change the current selection.
struct LocationDetailPaneContainer: View {
    let report: YearReportModel
    let navigation: LocationsView.Navigation
    @State private var revealedID: LocationsView.CalendarSelection.ID?
    @Environment(\.stylesheet.locationsDetail) private var motion

    init(report: YearReportModel, navigation: LocationsView.Navigation) {
        self.report = report
        self.navigation = navigation
        // A calendar already selected before the pane mounts needs no entrance.
        _revealedID = State(initialValue: navigation.calendar?.id)
    }

    var body: some View {
        let current = navigation.calendar
        let pendingID = current?.id == revealedID ? nil : current?.id
        ZStack {
            if let calendar = current {
                LocationsPaneCalendar(
                    report: report,
                    navigation: navigation,
                    calendar: calendar,
                    isVisible: calendar.id == revealedID,
                    onReady: { reveal(calendar.id) },
                )
                .id(calendar.id)
                .transition(.asymmetric(insertion: .identity, removal: removal))
            } else {
                LocationsNoRegion(showsDescription: !report.locationRegions.isEmpty)
                    .transition(.opacity)
            }
        }
        .animation(motion.animation, value: current?.id)
        .task(id: pendingID) {
            guard let pendingID else { return }
            // Normally the first measured viewport starts the entrance. A missing
            // measurement must not leave the selected pane invisible and untappable.
            let maximumLayoutWait = Duration.seconds(1)
            do {
                try await Task.sleep(for: maximumLayoutWait)
            } catch {
                return
            }
            guard !Task.isCancelled else { return }
            reveal(pendingID)
        }
    }

    private var removal: AnyTransition {
        guard let scale = motion.calendarScale else { return .opacity }
        return .scale(scale: scale).combined(with: .opacity)
    }

    private func reveal(_ id: LocationsView.CalendarSelection.ID) {
        guard navigation.calendar?.id == id, revealedID != id else { return }
        withAnimation(motion.animation) {
            revealedID = id
        }
    }
}

private struct LocationsPaneCalendar: View {
    let report: YearReportModel
    let navigation: LocationsView.Navigation
    let calendar: LocationsView.CalendarOpening
    let isVisible: Bool
    let onReady: () -> Void
    @Environment(\.stylesheet.locationsDetail) private var motion

    var body: some View {
        LocationsRegionCalendar(
            report: report,
            navigation: navigation,
            calendar: calendar,
            showsEstimateCard: false,
            showsZoomAction: isVisible,
            onPresentationReady: onReady,
        )
        .scaleEffect(isVisible ? 1 : motion.calendarScale ?? 1)
        .opacity(isVisible ? 1 : 0)
        .allowsHitTesting(isVisible)
        .accessibilityHidden(!isVisible)
    }
}

#if DEBUG
    #Preview {
        let report = PreviewSupport.loadedYearReportModel()
        let navigation = LocationsView.Navigation(report: report)
        let _ = navigation.select(region: .california)
        LocationDetailPaneContainer(report: report, navigation: navigation)
            .whereBroadwayRoot()
    }
#endif

import SwiftUI

/// Animates region changes in the side-by-side Locations detail pane.
///
/// When switching regions, `current` updates immediately. The outgoing calendar stays
/// mounted for its exit animation, while the incoming calendar mounts with zero opacity.
/// Once its content has laid out, `reveal(_:)` sets `revealedID` and animates it into view.
/// Reveal and removal use each opening's ID because the user can reopen the same region
/// before its previous exit animation finishes.
struct LocationDetailPaneContainer: View {
    @MainActor @Observable
    fileprivate final class Presentation {
        var current: LocationsView.CalendarOpening?
        var revealedID: LocationsView.CalendarSelection.ID?
        var calendars: [LocationsView.CalendarOpening]

        init(current: LocationsView.CalendarOpening?) {
            self.current = current
            revealedID = current?.id
            calendars = current.map { [$0] } ?? []
        }
    }

    let report: YearReportModel
    let navigation: LocationsView.Navigation
    @State private var presentation: Presentation
    @Environment(\.stylesheet) private var stylesheet

    init(report: YearReportModel, navigation: LocationsView.Navigation) {
        self.report = report
        self.navigation = navigation
        _presentation = State(initialValue: Presentation(current: navigation.calendar))
    }

    var body: some View {
        let motion = stylesheet.locationsDetail
        let currentID = presentation.current?.id
        let revealedID = presentation.revealedID
        ZStack {
            if currentID == nil {
                LocationsNoRegion(showsDescription: !report.locationRegions.isEmpty)
                    .transition(.opacity)
            }
            ForEach(presentation.calendars) { calendar in
                let isVisible = calendar.id == revealedID
                LocationsPaneCalendar(
                    report: report,
                    navigation: navigation,
                    calendar: calendar,
                    isVisible: isVisible,
                    isCurrent: calendar.id == currentID,
                    scale: motion.calendarScale,
                    onReady: { reveal(calendar.id) },
                )
            }
        }
        .onChange(of: navigation.calendar?.id, initial: true) { updateSelection() }
        .onDisappear {
            presentation.calendars.removeAll { $0.id != presentation.current?.id }
        }
    }

    private func updateSelection() {
        let incoming = navigation.calendar
        let outgoingID = presentation.current?.id
        guard outgoingID != incoming?.id else { return }
        withAnimation(stylesheet.locationsDetail.animation, completionCriteria: .removed) {
            presentation.current = incoming
            presentation.revealedID = nil
            if let incoming {
                // A region can only have one calendar attached to its scroll position.
                presentation.calendars
                    .removeAll { $0.selection.region == incoming.selection.region }
                presentation.calendars.append(incoming)
            }
        } completion: {
            guard let outgoingID else { return }
            presentation.calendars.removeAll { $0.id == outgoingID }
        }
    }

    private func reveal(_ id: LocationsView.CalendarSelection.ID) {
        guard presentation.current?.id == id, navigation.calendar?.id == id,
              presentation.revealedID != id
        else { return }
        withAnimation(stylesheet.locationsDetail.animation) {
            presentation.revealedID = id
        }
    }
}

private struct LocationsPaneCalendar: View {
    let report: YearReportModel
    let navigation: LocationsView.Navigation
    let calendar: LocationsView.CalendarOpening
    let isVisible: Bool
    let isCurrent: Bool
    let scale: CGFloat?
    let onReady: () -> Void

    var body: some View {
        LocationsRegionCalendar(
            report: report,
            navigation: navigation,
            calendar: calendar,
            showsEstimateCard: false,
            showsZoomAction: isVisible,
            onPresentationReady: onReady,
        )
        .scaleEffect(isVisible ? 1 : scale ?? 1)
        .opacity(isVisible ? 1 : 0)
        .allowsHitTesting(isVisible)
        .accessibilityHidden(!isVisible)
        .zIndex(isCurrent ? 2 : 1)
        .transition(.identity)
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

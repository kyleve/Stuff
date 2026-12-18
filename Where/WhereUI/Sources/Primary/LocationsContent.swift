import PeriscopeCore
import SwiftUI
import WhereCore

/// Primary cards and the Elsewhere disclosure share the Locations browse pane.
struct LocationsContent: View {
    let report: YearReportModel
    let navigation: LocationsView.Navigation
    let cardPresentation: LocationCardsPresentationModel
    let tilt: TiltProvider
    let calendarTransition: Namespace.ID
    var cardVariant: WhereStylesheet.CardStyle.Variant = .regular
    var showsSelection = false
    var showsToolbarActions = true

    @State private var isCardSurfaceVisible = false
    @Environment(\.stylesheet.card.regular.surface) private var cardSurface
    @Environment(\.calendarAttachmentsPresented) private var calendarAttachmentsPresented

    private var isCardSurfaceUncovered: Bool {
        isCardSurfaceVisible
            && !navigation.isElsewhereExpanded
            && !calendarAttachmentsPresented
            && navigation.flightReview == nil
            && !navigation.showingResolution
            && navigation.planningDestination == nil
    }

    var body: some View {
        LocationsScreen(
            report: report,
            navigation: navigation,
            cardPresentation: cardPresentation,
            tilt: tilt,
            calendarTransition: calendarTransition,
            cardVariant: cardVariant,
            showsSelection: showsSelection,
            isCardSurfaceUncovered: isCardSurfaceUncovered,
            isCardSurfaceVisible: $isCardSurfaceVisible,
            openPlanning: openPlanning,
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .modifier(LocationsElsewherePanel(report: report, navigation: navigation))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if showsToolbarActions, !navigation.isElsewhereExpanded {
                LocationsToolbar(report: report, navigation: navigation)
            }
        }
        .observesTilt(tilt, enabled: isCardSurfaceUncovered && cardSurface.usesReflection)
        .debugLogInspectable(WhereLog.session(YearReportModelLog.self))
    }

    private func openPlanning() {
        navigation.planningDestination = .list
    }
}

#if DEBUG
    #Preview("Locations") {
        LocationsView(report: PreviewSupport.loadedYearReportModel())
            .whereTooltipContainer()
            .whereBroadwayRoot()
    }
#endif

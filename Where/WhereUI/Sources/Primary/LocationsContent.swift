import PeriscopeCore
import SwiftUI
import WhereCore

/// Locations tab: the regions you spend the most days in for the selected year,
/// shown as prominent Liquid Glass cards, with the Elsewhere summary folded in
/// at the bottom (only when there are secondary regions), plus toolbar actions
/// for planned stays and any data issues that need resolution.
struct LocationsContent: View {
    let report: YearReportModel
    let navigation: LocationsView.Navigation
    let cardPresentation: LocationCardsPresentationModel
    let tilt: TiltProvider
    let calendarTransition: Namespace.ID
    var cardVariant: WhereStylesheet.CardStyle.Variant = .regular
    var showsSelection = false
    var showsToolbarActions = true
    var openElsewhere: (() -> Void)?

    @State private var isCardSurfaceVisible = false
    @Environment(\.stylesheet.card.regular.surface) private var cardSurface
    @Environment(\.calendarAttachmentsPresented) private var calendarAttachmentsPresented

    private var isCardSurfaceUncovered: Bool {
        isCardSurfaceVisible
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
            openElsewhere: openElsewhere,
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if showsToolbarActions {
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

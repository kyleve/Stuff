import BroadwayCore
import BroadwayUI
import Observation
import PeriscopeCore
import RegionKit
import SFSafeSymbols
import SnapshotKit
import SwiftUI
import WhereCore

/// Stable selection and sheet ownership around the adaptive Locations layouts.
struct LocationsView: View {
    @MainActor @Observable
    final class Navigation {
        private let report: YearReportModel
        private(set) var calendar: CalendarOpening?
        var selectedRegion: Region? {
            calendar?.selection.region
        }

        var compactColumn = NavigationSplitViewColumn.sidebar
        var flightReview: GPSCorrectionReview?
        var showingResolution = false
        var planningDestination: PlannedStaysDestination?
        var isElsewhereExpanded = false
        var elsewhereRegion: ElsewhereRegion?

        func closeElsewhere() {
            elsewhereRegion = nil
            isElsewhereExpanded = false
        }

        init(report: YearReportModel) {
            self.report = report
        }

        func select(region: Region) {
            if selectedRegion != region {
                calendar = CalendarOpening(region: region, report: report)
            }
            if compactColumn != .detail {
                compactColumn = .detail
            }
        }

        func toggleSelection(of region: Region) {
            if selectedRegion == region {
                calendar = nil
                compactColumn = .sidebar
            } else {
                select(region: region)
            }
        }
    }

    enum ScrollRole: Hashable {
        case calendar
    }

    /// Each opening has a distinct ID because an earlier opening may still be animating.
    struct CalendarSelection: Identifiable, Hashable {
        let id = PresentationID<CalendarSelection>()
        let region: Region
    }

    /// Navigation owns the current opening. An outgoing pane keeps its zoom state until its exit
    /// ends.
    final class CalendarOpening: Identifiable {
        let selection: CalendarSelection
        let zoom: CalendarPresentationState
        var id: CalendarSelection.ID {
            selection.id
        }

        @MainActor
        init(region: Region, report: YearReportModel) {
            selection = CalendarSelection(region: region)
            let overview = CalendarModel(report: report, persistenceKey: .region(region))
                .isOverview(fallback: false)
            zoom = CalendarPresentationState(mode: overview ? .overview : .detail)
        }
    }

    let report: YearReportModel
    @State private var navigation: Navigation
    @State private var cardPresentation: LocationCardsPresentationModel
    @State private var tilt = TiltProvider()
    @Namespace private var calendarTransition

    init(
        report: YearReportModel,
        initialNavigation: Navigation? = nil,
        initialRegion: Region? = nil,
        initiallyShowingElsewhere: Bool = false,
    ) {
        self.report = report
        let navigation = initialNavigation ?? Navigation(report: report)
        if let initialRegion {
            navigation.select(region: initialRegion)
        }
        if initiallyShowingElsewhere {
            navigation.isElsewhereExpanded = true
        }
        _navigation = State(initialValue: navigation)
        _cardPresentation = State(initialValue: LocationCardsPresentationModel(
            preferences: report.preferences,
            year: report.selectedYear,
        ))
    }

    var body: some View {
        @Bindable var navigation = navigation
        let calendarTitle = selectedCalendarTitle
        AdaptivePaneContainer { arrangement in
            if report.report == nil {
                browsePane
            } else if case let .columns(browseWidth, spacing) = arrangement {
                LocationsExpandedNavigation(
                    browse: expandedBrowseContent,
                    detail: detailContent(arrangement: arrangement),
                    browseWidth: browseWidth,
                    spacing: spacing,
                    title: calendarTitle ?? "",
                )
            } else {
                LocationsCompactNavigation(
                    browse: browsePane,
                    detail: detailContent(arrangement: .compact),
                    report: report,
                    navigation: navigation,
                    title: calendarTitle ?? String(localized: .primaryCalendar),
                    calendarTransition: calendarTransition,
                )
            }
        }
        .visitedRegionsBackground(report)
        .onChange(of: report.selectedYear) { navigation.closeElsewhere() }
        .onChange(of: report.hasElsewhere) {
            if !report.hasElsewhere {
                navigation.closeElsewhere()
            }
        }
        .modifier(CalendarAttachmentPresenter(report: report, owner: navigation.calendar?.id))
        .sheet(item: $navigation.elsewhereRegion) { selection in
            ElsewhereDaysSheet(region: selection.region, report: report, model: report.elsewhere)
        }
        .sheet(item: $navigation.flightReview) { review in
            LocationsFlightReviewSheet(review: review, report: report) {
                navigation.flightReview = nil
            }
        }
        .sheet(isPresented: $navigation.showingResolution) {
            ResolutionView(report: report)
        }
        .modifier(PlanningPresentation(
            report: report,
            destination: $navigation.planningDestination,
        ))
    }

    private var selectedCalendarTitle: String? {
        navigation.selectedRegion.map {
            WhereFormat.calendarRegionTitle(region: $0, year: report.selectedYear)
        }
    }

    private var browsePane: LocationsBrowsePane {
        LocationsBrowsePane(content: LocationsContent(
            report: report,
            navigation: navigation,
            cardPresentation: cardPresentation,
            tilt: tilt,
            calendarTransition: calendarTransition,
        ))
    }

    private var expandedBrowseContent: LocationsContent {
        LocationsContent(
            report: report,
            navigation: navigation,
            cardPresentation: cardPresentation,
            tilt: tilt,
            calendarTransition: calendarTransition,
            cardVariant: .column,
            showsSelection: true,
            showsToolbarActions: false,
        )
    }

    private func detailContent(arrangement: AdaptivePaneArrangement) -> LocationsDetailContent {
        LocationsDetailContent(
            report: report,
            navigation: navigation,
            arrangement: arrangement,
        )
    }
}

private struct LocationsColumns<Browse: View, Detail: View>: View {
    let browseWidth: CGFloat
    let spacing: CGFloat
    @ViewBuilder let browse: () -> Browse
    @ViewBuilder let detail: () -> Detail

    var body: some View {
        HStack(spacing: spacing) {
            browse()
                .frame(width: browseWidth)
                // Draw the card halos above the neighboring calendar edge.
                .zIndex(1)
            detail()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

struct LocationsBrowsePane: View {
    let content: LocationsContent

    var body: some View {
        NavigationStack {
            content.containerBackground(.clear, for: .navigation)
        }
    }
}

/// Measures one bounded destination. Navigation and presentation owners stay outside it.
struct AdaptivePaneContainer<Content: View>: View {
    @Environment(\.stylesheet.adaptivePane) private var paneStyle
    @ViewBuilder var content: (AdaptivePaneArrangement) -> Content

    var body: some View {
        AdaptivePaneGeometryReader { geometry in
            content(AdaptivePaneArrangement.resolve(
                geometry: geometry,
                style: paneStyle,
            ))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

private struct LocationsExpandedNavigation: View {
    let browse: LocationsContent
    let detail: LocationsDetailContent
    let browseWidth: CGFloat
    let spacing: CGFloat
    let title: String

    var body: some View {
        NavigationStack {
            LocationsColumns(browseWidth: browseWidth, spacing: spacing) {
                browse
            } detail: {
                detail
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .containerBackground(.clear, for: .navigation)
        }
    }
}

private struct LocationsFlightReviewSheet: View {
    let review: GPSCorrectionReview
    let report: YearReportModel
    let dismiss: () -> Void

    var body: some View {
        NavigationStack {
            FlightDayDetailView(review: review, report: report)
                .toolbar { ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: .commonDone)) { dismiss() }
                } }
        }
    }
}

/// The Locations toolbar's Resolve affordance: the checklist icon with a count
/// badge for actionable issues. Pending reviews keep the unbadged icon available.
private struct ResolveToolbarLabel: View {
    let count: Int

    var body: some View {
        Image(systemSymbol: .checklist)
            .overlay(alignment: .topTrailing) {
                if count > 0 {
                    ResolveIssueCountBadge(count: count)
                }
            }
            .accessibilityLabel(String(localized: .tabResolution))
            .accessibilityValue(count > 0 ? Text(count, format: .number) : Text(""))
    }
}

private struct ResolveIssueCountBadge: View {
    let count: Int
    @Environment(\.stylesheet.spacing) private var spacing

    var body: some View {
        Text(count, format: .number)
            .font(.caption2.weight(.bold))
            .foregroundStyle(.white)
            .padding(.horizontal, spacing.xSmall)
            .padding(.vertical, spacing.xxSmall)
            .background(.red, in: Capsule())
            .offset(x: spacing.small, y: -spacing.small)
            .accessibilityHidden(true)
    }
}

#if DEBUG
    /// Standalone captures and scroll tests have no adaptive layout to own these resources.
    struct LocationsBrowseFixture: View {
        let report: YearReportModel
        let navigation: LocationsView.Navigation
        let cardVariant: WhereStylesheet.CardStyle.Variant
        @State private var cardPresentation: LocationCardsPresentationModel
        @State private var tilt = TiltProvider()
        @Namespace private var calendarTransition

        init(
            report: YearReportModel,
            navigation: LocationsView.Navigation,
            cardVariant: WhereStylesheet.CardStyle.Variant = .regular,
        ) {
            self.report = report
            self.navigation = navigation
            self.cardVariant = cardVariant
            _cardPresentation = State(initialValue: LocationCardsPresentationModel(
                preferences: report.preferences,
                year: report.selectedYear,
            ))
        }

        var body: some View {
            LocationsBrowsePane(content: LocationsContent(
                report: report,
                navigation: navigation,
                cardPresentation: cardPresentation,
                tilt: tilt,
                calendarTransition: calendarTransition,
                cardVariant: cardVariant,
            ))
        }
    }

    extension LocationsView: SnapshotProviding {
        /// Allow native glass adaptation and the background artwork to settle before capture.
        static var snapshots: [SnapshotCase] {
            for theme in WhereTheme.allCases where theme != .standard {
                artworkSnapshot(
                    name: "\(theme.snapshotReferenceGroup!.rawValue.capitalized)Loaded",
                    report: PreviewSupport.loadedYearReportModel(),
                    configurations: .fullContentScreenRepresentative,
                    theme: theme,
                )
                artworkSnapshot(
                    name: "\(theme.snapshotReferenceGroup!.rawValue.capitalized)ReduceTransparency",
                    report: PreviewSupport.loadedYearReportModel(),
                    configurations: .fullContentPhoneLightDark,
                    theme: theme,
                    reduceTransparency: true,
                )
            }
            artworkSnapshot(
                name: "BrowseColumn",
                report: PreviewSupport.loadedYearReportModel(),
                configurations: [SnapshotConfiguration(device: DuoLayoutSnapshotFixture
                        .browseColumn)],
                cardVariant: .column,
            )
            artworkSnapshot(
                name: "Itinerary",
                report: PreviewSupport.itineraryYearReportModel(),
                configurations: .fullContentPhoneLightDark,
            )
            artworkSnapshot(
                name: "Loaded",
                report: PreviewSupport.loadedYearReportModel(),
                configurations: .fullContentScreenRepresentative,
            )
            // A full-content capture grows past the cards and hides the overlap with the footer.
            whereSnapshot(
                name: "ElsewhereFooter",
                configurations: [.init(device: .duoOuterPortrait)],
                settle: .settledAtLeast(minDuration: 0.25),
                prepareForCapture: {
                    await PreviewSupport.loadCardArtwork(
                        for: PreviewSupport.spread.map(\.region),
                        cache: PreviewSupport.snapshotArtworkCache,
                    )
                },
            ) {
                LocationsView(report: PreviewSupport
                    .flightYearReportModel(state: .uncertainArrival))
            }
            artworkSnapshot(
                name: "Flight-SharedArrival",
                report: PreviewSupport.pairedFlightReport(),
                configurations: .fullContentPhoneLightDark,
            )
            for state in [FlightReviewPreviewState.flightLikely, .stale, .ready, .completed] {
                artworkSnapshot(
                    name: "Flight-" + state.rawValue,
                    report: PreviewSupport.flightYearReportModel(state: state),
                    configurations: .fullContentPhoneLightDark,
                )
            }
            whereSnapshot(
                name: "PlannedStay",
                configurations: .fullContentPhoneLightDark,
                measurementReadiness: .immediate,
                settle: .settledAtLeast(minDuration: 1.0),
            ) {
                browsePane(report: PreviewSupport.plannedStayYearReportModel())
            }
            whereSnapshot(
                name: "ForecastsHidden",
                configurations: .fullContentPhoneLightDark,
                measurementReadiness: .immediate,
                settle: .settledAtLeast(minDuration: 1.0),
            ) {
                browsePane(report: forecastsHiddenReport())
            }
            whereSnapshot(
                name: "Empty",
                configurations: .phoneLightDark,
                measurementReadiness: .immediate,
                settle: .settledAtLeast(minDuration: 1.0),
            ) {
                browsePane(report: PreviewSupport.emptyYearReportModel())
            }
            whereSnapshot(
                name: "MissingDays",
                configurations: .fullContentPhoneLightDark,
                measurementReadiness: .immediate,
                settle: .settledAtLeast(minDuration: 1.0),
            ) {
                browsePane(report: PreviewSupport.missingDaysYearReportModel())
            }
            whereSnapshot(
                name: "ElsewhereOnly",
                configurations: .phoneLightDark,
                measurementReadiness: .immediate,
                settle: .settledAtLeast(minDuration: 1.0),
            ) {
                LocationsView(
                    report: PreviewSupport.elsewhereOnlyYearReportModel(),
                )
            }
            whereSnapshot(
                name: "ElsewhereWithHome",
                configurations: .fullContentPhoneLightDark,
                measurementReadiness: .immediate,
            ) {
                let report = PreviewSupport.elsewhereOnlyYearReportModel()
                report.forecasts.setPlanning(PlanningSnapshot(stays: [], homeRegion: .california))
                return LocationsView(report: report)
            }
            whereSnapshot(
                name: "DotsHidden",
                configurations: .fullContentPhoneLightDark,
                measurementReadiness: .immediate,
                settle: .settledAtLeast(minDuration: 1.0),
            ) {
                browsePane(
                    report: PreviewSupport.loadedYearReportModelWithLocationDotsHidden(),
                )
            }
            // Multiple primary cards retain tablet baseline and large-type layout coverage.
            artworkSnapshot(
                name: "ThreePrimaryRegions",
                report: PreviewSupport.multiplePrimaryYearReportModel(),
                configurations: .fullContentPhoneLightDark + [
                    .init(device: .iPadFullContent),
                    .init(dynamicType: .accessibility5, device: .iPadFullContent),
                ],
            )
        }

        private static func artworkSnapshot(
            name: String,
            report: YearReportModel,
            configurations: [SnapshotConfiguration],
            theme: WhereTheme = .standard,
            reduceTransparency: Bool = false,
            cardVariant: WhereStylesheet.CardStyle.Variant = .regular,
        ) -> SnapshotCase {
            let cache = PreviewSupport.snapshotArtworkCache
            let regions = LocationsBackgroundArtwork.regions(in: report.ranking)
            return whereSnapshot(
                name: name,
                configurations: configurations,
                theme: theme,
                measurementReadiness: .immediate,
                // Prepared fixtures remeasured on Xcode 27.2 / iOS 27.2 (2026-11-16).
                // Keep this mode so annotations still settle between their two parses.
                settle: .settledAtLeast(minDuration: 0.25),
                prepareForCapture: {
                    // Keep geometry ready across the accessibility renderer's reparenting.
                    // Pixel stability alone can settle on the unloaded symbol fallback.
                    for region in regions {
                        _ = await cache.path(for: region, resolution: .small)
                        _ = await cache.path(for: region, resolution: .medium)
                        _ = await cache.path(for: region, resolution: .micro)
                    }
                },
            ) {
                browsePane(
                    report: report,
                    cardVariant: cardVariant,
                )
                .environment(\.regionOutlinePathCache, cache)
                .bTraitOverrides { traits, overrides in
                    if reduceTransparency {
                        var accessibility = traits.accessibility
                        accessibility.isReduceTransparencyEnabled = true
                        overrides.accessibility = accessibility
                    }
                }
            }
        }

        private static func browsePane(
            report: YearReportModel,
            cardVariant: WhereStylesheet.CardStyle.Variant = .regular,
        ) -> some View {
            LocationsBrowseFixture(
                report: report,
                navigation: Navigation(report: report),
                cardVariant: cardVariant,
            )
            .visitedRegionsBackground(report)
        }

        private static func forecastsHiddenReport() -> YearReportModel {
            PreviewSupport.loadedYearReportModelWithEstimatedTimeHidden()
        }
    }

    #Preview {
        LocationsView.snapshotPreviews
    }
#endif

#if DEBUG
    extension LocationsView: WhereFlyoverProviding {
        static let flyoverData = WhereFlyoverData(
            LocationsView.self,
            routes: [
                .push(to: CalendarContentView.flyoverID),
                .modal(to: RegionDaysView.flyoverID),
                .modal(to: ResolutionView.flyoverID),
                .modal(to: PlannedStaysView.flyoverID),
                .modal(to: PlannedStayEditor.flyoverID),
            ],
        ) { id, world in
            let state = WhereFlyoverLocationsState(report: world.report)
            return .init(
                id: id,
                title: "Locations",
                navigationContainer: .none,
                variants: [
                    WhereFlyoverData.hostedVariant(
                        id: "demo",
                        title: "Demo data",
                        world: world,
                    ) {
                        LocationsView(report: state.report)
                            .whereTooltipContainer()
                    },
                    WhereFlyoverData.hostedVariant(
                        id: "empty",
                        title: "Empty",
                        world: world,
                    ) {
                        LocationsView(report: PreviewSupport.emptyYearReportModel())
                            .whereTooltipContainer()
                    },
                ],
                reset: state.reset,
            ) {
                WhereFlyoverLocationsControls(state: state)
            }
        }
    }
#endif

/// Shared actions for the expanded toolbar or the visible compact screen.
struct LocationsToolbar: ToolbarContent {
    let report: YearReportModel
    let navigation: LocationsView.Navigation

    var body: some ToolbarContent {
        ToolbarItemGroup(placement: .topBarTrailing) {
            // Pending reviews remain accessible without increasing
            // the actionable issue badge.
            if report.dataIssueCount > 0 || report.hasCorrectionReviews {
                LocationsResolveButton(count: report.dataIssueCount) {
                    navigation.showingResolution = true
                }
            }

            if report.showsEstimatedTimeAndPlanning {
                LocationsPlanningButton { navigation.planningDestination = .list }
            }
        }
    }
}

private struct LocationsResolveButton: View {
    let count: Int
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ResolveToolbarLabel(count: count)
        }
        .accessibilityIdentifier("where_resolution_button")
    }
}

private struct LocationsPlanningButton: View {
    let action: () -> Void

    var body: some View {
        Button(
            String(localized: .plannedStaysTitle),
            systemSymbol: .calendarBadgeClock,
        ) {
            action()
        }
        .accessibilityIdentifier("where_planning_menu")
    }
}

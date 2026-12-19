import BroadwayUI
import SFSafeSymbols
import SnapshotKit
import SwiftUI
import WhereCore
import WherePresentation

/// Your Year tab: the selected year's calendar and timeline for the same data.
/// A floating Liquid Glass pill at the bottom (Photos-style) zooms between the
/// calendar (month detail) and the timeline (year overview).
struct YearView: View {
    enum ScrollRole: Hashable {
        case calendar
    }

    let report: YearReportModel

    @State private var transition: YearModeTransition
    @State private var planningDestination: PlannedStaysDestination?
    @State private var calendarPresentation: CalendarPresentationState

    @Environment(\.stylesheet) private var stylesheet
    @Environment(\.calendarActive) private var calendarActive
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.regionStyles) private var regionStyles
    @MotionIsStatic private var isStatic

    init(
        report: YearReportModel,
        initialMode: YearMode = .calendar,
    ) {
        self.init(report: report, transition: YearModeTransition(mode: initialMode))
    }

    init(report: YearReportModel, transition: YearModeTransition) {
        self.report = report
        _transition = State(initialValue: transition)
        _calendarPresentation = State(initialValue: CalendarPresentationState(mode: CalendarModel(
            report: report,
            persistenceKey: .year,
        ).isOverview(fallback: false) ? .overview : .detail))
    }

    private var flightInput: YearModeTransition.Input? {
        // Read inherited activity here. Timeline deliberately disables the *child*
        // calendar even when this tab is visible.
        guard calendarActive, scenePhase == .active, planningDestination == nil,
              !isStatic, calendarPresentation.mode == .overview,
              stylesheet.yearModePicker.motion.usesSpatialMotion,
              stylesheet.timeline.tracksReading,
              report.loadState == .loaded, let year = report.report,
              year.year == report.selectedYear else { return nil }
        return .init(
            report: year,
            calendar: report.calendar,
            styles: regionStyles,
            motion: stylesheet.yearModePicker.motion,
        )
    }

    private func select(_ mode: YearMode) {
        guard transition.opening.mode != mode else { return }
        let destination = YearModeTransition.Opening(mode: mode)
        let input = flightInput
        let motion = stylesheet.yearModePicker.motion
        withAnimation(
            input == nil ? motion.crossfade : motion.exchange,
            completionCriteria: .removed,
        ) {
            transition.select(destination, input: input)
        } completion: {
            transition.finish(destination)
        }
    }

    var body: some View {
        let opening = transition.opening
        let mode = opening.mode
        let input = flightInput
        NavigationStack {
            YearModeContent(
                report: report,
                transition: transition,
                calendarPresentation: calendarPresentation,
                allowsFlight: input != nil,
                planningDestination: $planningDestination,
            )
            .containerBackground(.clear, for: .navigation)
            .navigationTitle(mode.title)
            .navigationBarTitleDisplayMode(.inline)
            // Keep the bar background on at all times. The calendar auto-scrolls
            // under the bar (so its scroll-edge material is showing) while the
            // timeline starts at the top; without pinning it, switching between
            // them animates that material in/out — reading as a toolbar fade.
            .toolbarBackground(.visible, for: .navigationBar)
            .safeAreaInset(edge: .bottom, alignment: .center) {
                YearModePicker(mode: mode, select: select)
                    .padding(.bottom, stylesheet.spacing.xLarge)
                    .onGeometryChange(for: CGFloat.self) {
                        $0.frame(in: .named(YearViewCoordinateSpace())).minY
                    } action: { transition.measurePicker(top: $0) }
            }
            .coordinateSpace(name: YearViewCoordinateSpace())
        }
        .onChange(of: input) { transition.cancel() }
        .onChange(of: report.forecasts.planning) { transition.cancel() }
        .onChange(of: report.forecasts.hasLoaded) { transition.cancel() }
        .onChange(of: report.showsEstimatedTimeAndPlanning) { transition.cancel() }
        .onDisappear { transition.finish(opening) }
        .visitedRegionsBackground(report)
        .modifier(CalendarAttachmentPresenter(report: report, owner: mode))
        .modifier(PlanningPresentation(report: report, destination: $planningDestination))
    }
}

/// The two lenses on the selected year the bottom pill zooms between.
enum YearMode: String, Hashable, CaseIterable {
    case calendar
    case timeline

    var title: String {
        switch self {
            case .calendar: String(localized: .primaryCalendar)
            case .timeline: String(localized: .primaryTimeline)
        }
    }

    var systemSymbol: SFSymbol {
        switch self {
            case .calendar: .calendar
            case .timeline: .calendarDayTimelineLeft
        }
    }
}

#if DEBUG
    extension YearView: SnapshotProviding {
        /// Timeline rendering is owned by `PresenceTimelineList`'s matrix; the
        /// initializer seam is used by Flyover without duplicating that suite.
        static var snapshots: [SnapshotCase] {
            whereSnapshot(
                name: "Loaded",
                // Full scroll/chrome integration stays here; CalendarContentView owns months.
                configurations: .fullContentPhoneLightDark,
                measurementReadiness: .immediate,
                settle: .settledAtLeast(minDuration: 1.0),
            ) {
                YearView(report: PreviewSupport.loadedYearReportModel())
                    .whereTooltipContainer()
            }
            whereSnapshot(
                name: "ModePicker",
                configurations: .componentRepresentative,
                measurementReadiness: .immediate,
                settle: .settledAtLeast(minDuration: 1.0),
            ) {
                YearModePicker(mode: .calendar, select: { _ in })
                    .padding()
                    .background(Color(.systemBackground))
            }
            whereSnapshot(
                name: "RestoredOverview",
                configurations: .fullContentPhoneLightDark,
                settle: .settledAtLeast(minDuration: 1.0),
            ) {
                let report = PreviewSupport.loadedYearReportModel()
                let _ = report.preferences.setCalendarOverview(true, forKey: .year)
                YearView(report: report)
                    .whereTooltipContainer()
            }
        }
    }

    #Preview {
        YearView.snapshotPreviews
    }

    #Preview("Empty") {
        YearView(report: PreviewSupport.emptyYearReportModel())
            .whereTooltipContainer()
            .whereBroadwayRoot()
    }
#endif

#if DEBUG
    extension YearView: WhereFlyoverProviding {
        static let flyoverData = WhereFlyoverData(
            YearView.self,
        ) { id, world in
            .init(
                id: id,
                title: "Your Year",
                navigationContainer: .none,
                variants: [
                    WhereFlyoverData.hostedVariant(
                        id: "calendar",
                        title: "Calendar",
                        world: world,
                    ) {
                        YearView(report: world.report, initialMode: .calendar)
                            .whereTooltipContainer()
                    },
                    WhereFlyoverData.hostedVariant(
                        id: "timeline",
                        title: "Timeline",
                        world: world,
                    ) {
                        YearView(report: world.report, initialMode: .timeline)
                            .whereTooltipContainer()
                    },
                ],
            )
        }
    }
#endif

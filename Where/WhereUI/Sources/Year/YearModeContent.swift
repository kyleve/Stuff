import SwiftUI

/// Measure only the active branch. Stamping each callback with its opening
/// prevents an outgoing view from overwriting the new destination's geometry.
struct YearModeContent: View {
    let report: YearReportModel
    let transition: YearModeTransition
    let calendarPresentation: CalendarPresentationState
    let allowsFlight: Bool
    @Binding var planningDestination: PlannedStaysDestination?
    @Environment(\.stylesheet) private var stylesheet

    var body: some View {
        let opening = transition.opening
        let mode = opening.mode
        ZStack {
            switch mode {
                case .calendar:
                    CalendarContentView(
                        report: report,
                        presentationState: calendarPresentation,
                        persistenceKey: .year,
                        scrollRole: YearView.ScrollRole.calendar,
                        planningDestination: $planningDestination,
                    )
                    .environment(\.measuresYearOverview, allowsFlight)
                    .onScrollPhaseChange { _, phase in transition.scroll(phase, in: opening) }
                    .onPreferenceChange(YearOverviewFrames.self) { frames in
                        transition.measure(
                            frames.isEmpty ? nil : .overview(frames),
                            in: opening,
                        )
                    }
                case .timeline:
                    PresenceTimelineList(
                        report: report,
                        planningDestination: $planningDestination,
                    )
                    .onScrollPhaseChange { _, phase in transition.scroll(phase, in: opening) }
                    .onPreferenceChange(YearRibbonBandFrame.self) { frame in
                        transition.measure(frame.map { .ribbon($0) }, in: opening)
                    }
            }
        }
        .transformEnvironment(\.calendarActive) { active in
            switch mode {
                case .calendar: active = active && planningDestination == nil
                case .timeline: active = false
            }
        }
        .overlay {
            if allowsFlight {
                YearModeOverlay(
                    flight: transition.flight,
                    motion: stylesheet.yearModePicker.motion,
                    mode: mode,
                )
            }
        }
        .onGeometryChange(for: CGRect.self) { proxy in
            // Navigation and the picker already constrain this stack. Subtracting
            // the safe area again would exclude the ribbon and the first row of months.
            proxy.frame(in: .named(YearViewCoordinateSpace()))
        } action: { transition.measureBounds($0) }
    }
}

#if DEBUG
    #Preview("Your Year") {
        YearView(report: PreviewSupport.loadedYearReportModel())
            .whereTooltipContainer()
            .whereBroadwayRoot()
    }
#endif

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
        let motion = stylesheet.yearModePicker.motion
        // Keep the screen fade outside Calendar's own zoom transition. A quick
        // return needs a fresh measurement even when every tile is unchanged.
        ZStack {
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
                        .onPreferenceChange(YearRibbonBandFrame.self) { frame in
                            transition.measure(frame.map { .ribbon($0) }, in: opening)
                        }
                }
            }
            .onScrollPhaseChange { _, phase in transition.scroll(phase, in: opening) }
            .id(opening.id)
            .transition(screenTransition(for: mode))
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
                    motion: motion,
                    calendarOpacity: stylesheet.calendar.overview.regionBand.opacity,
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

    private func screenTransition(for mode: YearMode) -> AnyTransition {
        guard allowsFlight else { return .opacity }
        let motion = stylesheet.yearModePicker.motion
        return .modifier(
            active: YearScreenFade(
                transition: transition,
                motion: motion,
                mode: mode,
                animatableData: 0,
            ),
            identity: YearScreenFade(
                transition: transition,
                motion: motion,
                mode: mode,
                animatableData: 1,
            ),
        )
    }
}

private struct YearScreenFade: ViewModifier, Animatable {
    let transition: YearModeTransition
    let motion: WhereStylesheet.YearModePickerStyle.Motion
    let mode: YearMode
    nonisolated var animatableData: Double

    func body(content: Content) -> some View {
        let moving = transition.flight != nil
        let ink = moving ? motion.inkOpacity(in: mode, at: animatableData) : 1
        content
            .opacity(moving ? motion.screenOpacity(at: animatableData) : animatableData)
            .environment(\.yearModeInkOpacity, ink)
    }
}

extension EnvironmentValues {
    @Entry var yearModeInkOpacity = 1.0
}

/// Only the overlay carries color between the endpoints. The calendar and
/// ribbon stay in layout so their frames remain available during the handoff.
struct YearModeInk: ViewModifier {
    @Environment(\.yearModeInkOpacity) private var opacity

    func body(content: Content) -> some View {
        content.opacity(opacity)
    }
}

#if DEBUG
    #Preview("Your Year") {
        YearView(report: PreviewSupport.loadedYearReportModel())
            .whereTooltipContainer()
            .whereBroadwayRoot()
    }
#endif

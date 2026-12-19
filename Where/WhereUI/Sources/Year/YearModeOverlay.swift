import SwiftUI

/// Stay mounted through the crossfade, even before the destination reports
/// its bounds. Once both ends are known, join the live transition at its
/// current position. The drawing has no separate timer or completion.
nonisolated struct YearModeOverlay: View, Animatable {
    let flight: YearModeFlight?
    let motion: WhereStylesheet.YearModePickerStyle.Motion
    let calendarOpacity: Double
    var animatableData: Double

    init(
        flight: YearModeFlight?,
        motion: WhereStylesheet.YearModePickerStyle.Motion,
        calendarOpacity: Double,
        mode: YearMode,
    ) {
        self.flight = flight
        self.motion = motion
        self.calendarOpacity = calendarOpacity
        animatableData = switch mode {
            case .calendar: 0
            case .timeline: 1
        }
    }

    var body: some View {
        if let flight {
            let progress = motion.travel(at: animatableData)
            GeometryReader { proxy in
                let origin = proxy.frame(in: .named(YearViewCoordinateSpace())).origin
                Canvas { context, _ in
                    context.translateBy(x: -origin.x, y: -origin.y)
                    let band = flight.bandBounds
                    for month in flight.months {
                        let pose = motion.pose(month: month.number, at: progress)
                        var ink = context
                        if pose.horizontal == 1 {
                            let bounds = band.insetBy(dx: 0, dy: pose.compression / 2)
                            ink.clip(to: Capsule().path(in: bounds))
                        }
                        for mark in month.marks {
                            let rect = mark.frame(at: pose, band: band)
                            ink.fill(Path(rect), with: .color(mark.tint))
                        }
                    }
                }
            }
            .opacity(motion.opacity(at: animatableData, calendarOpacity: calendarOpacity))
            .transition(.identity)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            #if DEBUG
                .preference(key: YearModeDrawingProgress.self, value: progress)
            #endif
        }
    }
}

#if DEBUG
    /// A mounted test can distinguish an interpolated drawing from a plan
    /// whose endpoints were resolved after the visible transition finished.
    @_spi(Testing) public struct YearModeDrawingProgress: PreferenceKey {
        public static let defaultValue: Double? = nil

        public static func reduce(value: inout Double?, nextValue: () -> Double?) {
            value = nextValue() ?? value
        }
    }

    #Preview("Switch between Calendar and Timeline") {
        let report = PreviewSupport.loadedYearReportModel()
        let _ = report.preferences.setCalendarOverview(true, forKey: .year)
        YearView(report: report).whereTooltipContainer().whereBroadwayRoot()
    }
#endif

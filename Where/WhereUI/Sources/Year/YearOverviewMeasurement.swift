import SwiftUI
import WhereCore

extension EnvironmentValues {
    @Entry var measuresYearOverview = false
}

struct YearOverviewFrames: PreferenceKey {
    static let defaultValue: [CalendarDay: CGRect] = [:]

    static func reduce(value: inout [CalendarDay: CGRect], nextValue: () -> [CalendarDay: CGRect]) {
        value.merge(nextValue(), uniquingKeysWith: { _, new in new })
    }

    /// Resolve months against the scroll content before applying its live offset.
    /// The zoom overlay's local rectangles do not include the Year host's origin.
    static func translated(
        _ tiles: [CalendarDay: CGRect],
        content: CGRect,
        viewport: CGRect,
        offset: CGPoint,
    ) -> [CalendarDay: CGRect] {
        tiles.compactMapValues { frame in
            let result = frame.offsetBy(
                dx: viewport.minX - content.minX - offset.x,
                dy: viewport.minY - content.minY - offset.y,
            )
            return viewport.contains(result) ? result : nil
        }
    }
}

/// Reuse the month button anchors. Compact days and the forecast need no geometry.
struct YearOverviewMeasurement: View {
    let anchors: [CalendarZoomFrames.Frame: Anchor<CGRect>]
    let offset: CGPoint

    var body: some View {
        GeometryReader { proxy in
            if let content = anchors[.content] {
                let tiles = anchors.reduce(into: [CalendarDay: CGRect]()) { tiles, entry in
                    if case let .tile(.month(first)) = entry.key {
                        tiles[first] = proxy[entry.value]
                    }
                }
                Color.clear.preference(
                    key: YearOverviewFrames.self,
                    value: YearOverviewFrames.translated(
                        tiles,
                        content: proxy[content],
                        viewport: proxy.frame(in: .named(YearViewCoordinateSpace())),
                        offset: offset,
                    ),
                )
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

#if DEBUG
    #Preview("Overview months") {
        let report = PreviewSupport.loadedYearReportModel()
        let _ = report.preferences.setCalendarOverview(true, forKey: .year)
        YearView(report: report).whereTooltipContainer().whereBroadwayRoot()
    }
#endif

import SwiftUI
import WhereCore

extension EnvironmentValues {
    @Entry var measuresYearOverview = false
}

/// Compact months end with six fixed-height weeks. Measure the whole tile for
/// clipping, then use its grid metrics to locate days without 365 new anchors.
struct YearOverviewMonth: Equatable {
    let tile: CGRect
    let dayCount: Int
    let leadingBlanks: Int
    let columns: Int
    let padding: CGFloat
    let spacing: CGFloat
    let dayHeight: CGFloat
    let direction: LayoutDirection

    var grid: CGRect {
        let rows = CGFloat(CalendarDayGrid.compactWeekCount)
        let height = rows * dayHeight + (rows - 1) * spacing
        return CGRect(
            x: tile.minX + padding,
            y: tile.maxY - padding - height,
            width: tile.width - 2 * padding,
            height: height,
        )
    }

    func cell(day: Int) -> CGRect? {
        guard columns > 0, day > 0, day <= dayCount, dayHeight > 0 else { return nil }
        let index = leadingBlanks + day - 1
        let weekday = index % columns
        let column = switch direction {
            case .leftToRight: weekday
            case .rightToLeft: columns - 1 - weekday
            @unknown default: weekday
        }
        let row = index / columns
        let width = (grid.width - CGFloat(columns - 1) * spacing) / CGFloat(columns)
        let cell = CGRect(
            x: grid.minX + CGFloat(column) * (width + spacing),
            y: grid.minY + CGFloat(row) * (dayHeight + spacing),
            width: width,
            height: dayHeight,
        )
        return width > 0 && tile.contains(cell) ? cell : nil
    }
}

struct YearOverviewFrames: PreferenceKey {
    typealias Value = [CalendarDay: YearOverviewMonth]
    static let defaultValue: Value = [:]

    static func reduce(value: inout Value, nextValue: () -> Value) {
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

/// Reuse the month button anchors, leaving inspection and forecast geometry alone.
struct YearOverviewMeasurement: View {
    let anchors: [CalendarZoomFrames.Frame: Anchor<CGRect>]
    let offset: CGPoint
    let months: [CalendarMonth]
    @Environment(\.stylesheet) private var stylesheet
    @Environment(\.layoutDirection) private var direction

    var body: some View {
        GeometryReader { proxy in
            if let content = anchors[.content] {
                let tiles = anchors.reduce(into: [CalendarDay: CGRect]()) { tiles, entry in
                    if case let .tile(.month(first)) = entry.key {
                        tiles[first] = proxy[entry.value]
                    }
                }
                let visible = YearOverviewFrames.translated(
                    tiles,
                    content: proxy[content],
                    viewport: proxy.frame(in: .named(YearViewCoordinateSpace())),
                    offset: offset,
                )
                Color.clear.preference(key: YearOverviewFrames.self, value: grids(in: visible))
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func grids(in tiles: [CalendarDay: CGRect]) -> YearOverviewFrames.Value {
        let style = stylesheet.calendar.compact
        return months.reduce(into: [:]) { frames, month in
            let first = month.firstCalendarDay
            guard let tile = tiles[first] else { return }
            frames[first] = YearOverviewMonth(
                tile: tile,
                dayCount: month.days.count,
                leadingBlanks: month.leadingBlankCount,
                columns: month.weekdayCount,
                padding: style.month.padding,
                spacing: style.month.gridSpacing,
                dayHeight: style.day.minHeight,
                direction: direction,
            )
        }
    }
}

#if DEBUG
    #Preview("Overview months") {
        let report = PreviewSupport.loadedYearReportModel()
        let _ = report.preferences.setCalendarOverview(true, forKey: .year)
        YearView(report: report).whereTooltipContainer().whereBroadwayRoot()
    }
#endif

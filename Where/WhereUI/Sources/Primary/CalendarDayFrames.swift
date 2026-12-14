import SwiftUI
import WhereCore

/// The scroll content resolves only real cells. This keeps the tile preference
/// used by pinch and zoom independent of the number and size of the rows.
struct CalendarDayFrames: PreferenceKey {
    static let defaultValue: [CalendarDay: Anchor<CGRect>] = [:]

    static func reduce(
        value: inout [CalendarDay: Anchor<CGRect>],
        nextValue: () -> [CalendarDay: Anchor<CGRect>],
    ) {
        value.merge(nextValue(), uniquingKeysWith: { _, new in new })
    }
}

struct CalendarDayMeasurement: View {
    let anchors: [CalendarDay: Anchor<CGRect>]
    let inspection: CalendarInspection

    var body: some View {
        Color.clear
            .onGeometryChange(for: [CalendarDay: CGRect].self) { proxy in
                anchors.mapValues { proxy[$0] }
            } action: { frames in
                inspection.updateDays(frames)
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

struct CalendarInspectionHighlight: View {
    let inspection: CalendarInspection
    @Environment(\.stylesheet) private var stylesheet

    var body: some View {
        if let target = inspection.target {
            let radius = switch target.selection {
                case .day: stylesheet.calendar.regionBand.cornerRadius
                case .month: stylesheet.calendar.overview.cornerRadius
            }
            RoundedRectangle(cornerRadius: radius)
                .strokeBorder(.tint)
                .frame(width: target.rect.width, height: target.rect.height)
                .position(x: target.rect.midX, y: target.rect.midY)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

#if DEBUG
    #Preview("Day inspection") {
        NavigationStack {
            CalendarContentView(report: PreviewSupport.loadedYearReportModel())
        }
        .whereTooltipContainer()
        .whereBroadwayRoot()
    }
#endif

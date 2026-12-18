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
    @MotionIsStatic private var isStatic
    @Environment(\.stylesheet) private var stylesheet

    var body: some View {
        if let lift = stylesheet.calendar.inspection.lift, !isStatic {
            // Stay mounted across dates so a quick scrub can lift on a day
            // that hasn't drawn its first tracking frame yet.
            KeyframeAnimator(initialValue: CGFloat.zero, trigger: inspection.liftTrigger) { inset in
                CalendarInspectionOutline(
                    target: inspection.target,
                    inset: inspection.isPinnedByLift ? inset : 0,
                )
            } keyframes: { _ in
                MoveKeyframe(0)
                CubicKeyframe(lift.inset, duration: lift.press)
                CubicKeyframe(0, duration: lift.settle)
            }
        } else {
            CalendarInspectionOutline(target: inspection.target, inset: 0)
        }
    }
}

private struct CalendarInspectionOutline: View {
    let target: CalendarInspection.Target?
    let inset: CGFloat
    @Environment(\.stylesheet) private var stylesheet

    var body: some View {
        if let target {
            RoundedRectangle(cornerRadius: stylesheet.calendar.regionBand.cornerRadius)
                .inset(by: inset)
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

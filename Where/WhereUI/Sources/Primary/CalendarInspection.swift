import BroadwayCore
import BroadwayUI
import Observation
import SwiftUI
import WhereCore

/// Only the live calendar owns an inspection. A replacement pane, zoom tile or
/// remounted calendar must not inherit its selection or unfinished scroll.
@MainActor @Observable
final class CalendarInspection {
    typealias Target = BTooltipTarget<CalendarDay>

    struct Reveal {
        let month: CalendarDay
        let anchor: UnitPoint
    }

    private enum State {
        case idle
        case revealing(CalendarDay)
        case showing(Target)
        case lifted(Target)
    }

    private var state = State.idle
    private(set) var liftTrigger = EventTrigger()
    var returnFocus: CalendarPresentationState.Target?

    /// Measure the grid in content space once per layout. A scroll only changes
    /// the translation to viewport space, never all the day's rectangles.
    private var days: [CalendarDay: CGRect] = [:]
    @ObservationIgnored private var layout: CalendarZoomTransitionState.Measurement?

    init(initialSelection: CalendarDay? = nil) {
        if let initialSelection {
            state = .revealing(initialSelection)
        }
    }

    var target: Target? {
        get {
            switch state {
                case .idle, .revealing: nil
                case let .showing(item), let .lifted(item): item
            }
        }
        set {
            if let newValue {
                state = .showing(newValue)
            } else if let item = self.target {
                // An ordinary close should return focus. Zoom and interrupted
                // inspections use dismiss() to leave the destination in control.
                state = .idle
                returnFocus = .month(item.selection.firstOfMonth)
            }
        }
    }

    /// A tap or a VoiceOver action can pin the same day again before the
    /// outline settles. Only the original lift may finish that effect.
    var isPinnedByLift: Bool {
        switch state {
            case .idle, .revealing, .showing: false
            case .lifted: true
        }
    }

    var previousDay: CalendarDay? {
        neighbor(offset: -1)
    }

    var nextDay: CalendarDay? {
        neighbor(offset: 1)
    }

    private func neighbor(offset: Int) -> CalendarDay? {
        guard let day = target?.selection else { return nil }
        let candidate = day.adding(days: offset)
        return days[candidate] == nil ? nil : candidate
    }

    func dismiss() {
        state = .idle
        returnFocus = nil
    }

    func updateDays(_ frames: [CalendarDay: CGRect]) {
        let previous = days
        days = frames
        refresh(previousDays: previous)
    }

    func updateLayout(_ measurement: CalendarZoomTransitionState.Measurement?) {
        layout = measurement?.mode.showsDayGrid == true ? measurement : nil
        refresh()
    }

    private func refresh(previousDays: [CalendarDay: CGRect] = [:]) {
        switch state {
            case .idle: break
            case let .revealing(day):
                // Wait for the first measurement, but cancel if a measured day disappears.
                if previousDays[day] != nil, days[day] == nil {
                    dismiss()
                } else if let item = visibleTarget(day, point: nil) {
                    state = .showing(item)
                }
            case let .showing(item), let .lifted(item):
                guard let updated = visibleTarget(item.selection, point: item.point) else {
                    return dismiss()
                }
                if updated != item {
                    state = .showing(updated)
                }
        }
    }

    private func visibleTarget(_ day: CalendarDay, point: CGPoint?) -> Target? {
        guard let layout, let bounds = days[day] else { return nil }
        let rect = bounds.offsetBy(dx: layout.content.minX, dy: layout.content.minY)
        guard !rect.intersection(layout.viewport).isEmpty else { return nil }
        return Target(selection: day, rect: rect, viewport: layout.viewport, point: point)
    }

    func day(at point: CGPoint) -> CalendarDay? {
        guard let layout,
              layout.viewport.contains(point) else { return nil }
        let local = CGPoint(x: point.x - layout.content.minX, y: point.y - layout.content.minY)
        return days.first { $0.value.contains(local) }?.key
    }

    func tap(at point: CGPoint) {
        guard let day = day(at: point) else { return }
        inspect(day)
    }

    func inspect(_ day: CalendarDay, point: CGPoint? = nil) {
        guard let item = visibleTarget(day, point: point) else { return }
        returnFocus = nil
        state = .showing(item)
    }

    func drag(to point: CGPoint) {
        // Cancelled recognizers may still report motion. Only a recognized
        // press can start tracking. Leave the last valid date pinned in gaps.
        guard target?.point != nil, let day = day(at: point) else { return }
        inspect(day, point: point)
    }

    func lift() {
        guard let item = target, item.point != nil,
              let pinned = visibleTarget(item.selection, point: nil) else { return }
        state = .lifted(pinned)
        liftTrigger.fire()
    }

    func firstDayToInspect(in month: CalendarDay) -> CalendarDay? {
        guard let layout else { return nil }
        let candidates = days.keys.filter { $0.year == month.year && $0.month == month.month }
            .sorted()
        if let visible = candidates.first(where: { visibleTarget($0, point: nil) != nil }) {
            return visible
        }
        // At large text sizes only the heading or footer may be onscreen.
        guard let first = candidates.first, let bounds = days[first] else { return nil }
        return bounds.minY + layout.content.minY >= layout.viewport.maxY ? first : candidates.last
    }

    /// Keep the native month ID for restoration even when a single month is
    /// taller than the viewport. SwiftUI aligns the same fractional point on
    /// the month and viewport, so solve for the row center and clamp at edges.
    func reveal(_ day: CalendarDay) -> Reveal? {
        let month = day.firstOfMonth
        guard let layout, let bounds = days[day],
              let tile = layout.frames[.month(month)]
        else {
            dismiss()
            return nil
        }
        if visibleTarget(day, point: nil) != nil {
            inspect(day)
            return nil
        }
        state = .revealing(day)
        let travel = tile.height - layout.viewport.height
        let rowCenter = bounds.midY + layout.content.minY - tile.minY
        let offset = rowCenter - layout.viewport.height / 2
        let alignment = travel > 0 ? min(1, max(0, offset / travel)) : UnitPoint.center.y
        return Reveal(
            month: month,
            anchor: UnitPoint(x: UnitPoint.center.x, y: alignment),
        )
    }
}

extension CalendarDay {
    fileprivate var firstOfMonth: CalendarDay {
        CalendarDay(year: year, month: month, day: 1)
    }
}

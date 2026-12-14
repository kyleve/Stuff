import BroadwayUI
import Observation
import SwiftUI
import WhereCore

/// Only the live calendar owns an inspection. A replacement pane, zoom tile or
/// remounted calendar must not inherit its selection or unfinished scroll.
@MainActor @Observable
final class CalendarInspection {
    enum Selection: Hashable {
        case day(CalendarDay)
        case month(CalendarDay)

        var month: CalendarDay {
            switch self {
                case let .day(day): CalendarDay(year: day.year, month: day.month, day: 1)
                case let .month(first): first
            }
        }
    }

    typealias Target = BTooltipTarget<Selection>

    struct Reveal {
        let month: CalendarDay
        let anchor: UnitPoint
    }

    private enum State {
        case idle
        case revealing(Selection)
        case showing(Target)
    }

    private var state = State.idle
    var returnFocus: CalendarPresentationState.Target?

    /// Measure the grid in content space once per layout. A scroll only changes
    /// the translation to viewport space, never all the day's rectangles.
    private var days: [CalendarDay: CGRect] = [:]
    @ObservationIgnored private var layout: CalendarZoomTransitionState.Measurement?

    init(initialSelection: Selection? = nil) {
        if let initialSelection {
            state = .revealing(initialSelection)
        }
    }

    var target: Target? {
        get {
            guard case let .showing(item) = state else { return nil }
            return item
        }
        set {
            if let newValue {
                state = .showing(newValue)
            } else if case let .showing(item) = state {
                // An ordinary close should return focus. Zoom and interrupted
                // inspections use dismiss() to leave the destination in control.
                state = .idle
                returnFocus = .month(item.selection.month)
            }
        }
    }

    var previousDay: CalendarDay? {
        neighbor(offset: -1)
    }

    var nextDay: CalendarDay? {
        neighbor(offset: 1)
    }

    private func neighbor(offset: Int) -> CalendarDay? {
        guard case let .day(day) = target?.selection else { return nil }
        let candidate = day.adding(days: offset)
        return days[candidate] == nil ? nil : candidate
    }

    func dismiss() {
        state = .idle
        returnFocus = nil
    }

    func updateDays(_ frames: [CalendarDay: CGRect]) {
        if case let .revealing(.day(day)) = state, days[day] != nil, frames[day] == nil {
            dismiss()
        }
        days = frames
        refresh()
    }

    func updateLayout(_ measurement: CalendarZoomTransitionState.Measurement?) {
        layout = measurement
        refresh()
    }

    private func refresh() {
        switch state {
            case .idle: break
            case let .revealing(selection):
                if let item = visibleTarget(selection, point: nil) {
                    state = .showing(item)
                }
            case let .showing(item):
                guard let updated = visibleTarget(item.selection, point: item.point) else {
                    return dismiss()
                }
                state = .showing(updated)
        }
    }

    private func visibleTarget(_ selection: Selection, point: CGPoint?) -> Target? {
        guard let layout else { return nil }
        let rect: CGRect
        switch selection {
            case let .day(day):
                guard layout.mode == .detail, let bounds = days[day] else { return nil }
                rect = bounds.offsetBy(dx: layout.content.minX, dy: layout.content.minY)
            case let .month(first):
                guard layout.mode == .overview, let tile = layout.frames[.month(first)]
                else { return nil }
                rect = tile
        }
        guard !rect.intersection(layout.viewport).isEmpty else { return nil }
        return Target(selection: selection, rect: rect, viewport: layout.viewport, point: point)
    }

    func day(at point: CGPoint) -> CalendarDay? {
        guard let layout, layout.mode == .detail,
              layout.viewport.contains(point) else { return nil }
        let local = CGPoint(x: point.x - layout.content.minX, y: point.y - layout.content.minY)
        return days.first { $0.value.contains(local) }?.key
    }

    func inspect(_ selection: Selection, point: CGPoint? = nil) {
        guard let item = visibleTarget(selection, point: point) else { return }
        returnFocus = nil
        state = .showing(item)
    }

    func drag(to point: CGPoint) {
        // Cancelled recognizers may still report motion. Only a recognized
        // press can start tracking. Leave the last valid date pinned in gaps.
        guard target?.point != nil, let day = day(at: point) else { return }
        inspect(.day(day), point: point)
    }

    func lift() {
        guard let item = target, item.point != nil else { return }
        inspect(item.selection)
    }

    func firstDayToInspect(in month: CalendarDay) -> CalendarDay? {
        guard let layout, layout.mode == .detail else { return nil }
        let candidates = days.keys.filter { $0.year == month.year && $0.month == month.month }
            .sorted()
        if let visible = candidates.first(where: { visibleTarget(.day($0), point: nil) != nil }) {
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
        let selection = Selection.day(day)
        guard let layout, layout.mode == .detail, let bounds = days[day],
              let tile = layout.frames[.month(selection.month)]
        else {
            dismiss()
            return nil
        }
        if visibleTarget(selection, point: nil) != nil {
            inspect(selection)
            return nil
        }
        state = .revealing(selection)
        let travel = tile.height - layout.viewport.height
        let rowCenter = bounds.midY + layout.content.minY - tile.minY
        let offset = rowCenter - layout.viewport.height / 2
        let alignment = travel > 0 ? min(1, max(0, offset / travel)) : UnitPoint.center.y
        return Reveal(
            month: selection.month,
            anchor: UnitPoint(x: UnitPoint.center.x, y: alignment),
        )
    }
}

import BroadwayCore
import Observation
import SwiftUI
import WhereCore
import WherePresentation

/// A switch owns only a drawing of the shared days. Neither scroll position depends on
/// a matching destination appearing, or on the drawing reaching it.
@MainActor
@Observable
final class YearModeTransition {
    struct Opening: Equatable {
        let mode: YearMode
        let id = PresentationID<YearModeTransition>()
    }

    struct Input: Equatable {
        let report: YearReport
        let calendar: Calendar
        let styles: RegionStyleResolver
        let motion: WhereStylesheet.YearModePickerStyle.Motion
    }

    enum Endpoint: Equatable {
        case overview(YearOverviewFrames.Value)
        case ribbon(YearRibbonBandFrame)

        var mode: YearMode {
            switch self {
                case .overview: .calendar
                case .ribbon: .timeline
            }
        }
    }

    struct Departure {
        let input: Input
        let source: Endpoint
        let viewport: CGRect
    }

    enum Phase {
        case awaitingDestination(Departure)
        case moving(YearModeFlight)
        case fading
    }

    private(set) var opening: Opening
    private(set) var phase: Phase?

    var flight: YearModeFlight? {
        guard case let .moving(flight) = phase else { return nil }
        return flight
    }

    // Scrolling changes the measured months on every frame. Only an explicit
    // selection reads this cache, so it must not invalidate the whole screen.
    @ObservationIgnored private(set) var endpoint: Endpoint?
    @ObservationIgnored private var bounds: CGRect?
    @ObservationIgnored private var pickerTop: CGFloat?
    @ObservationIgnored private var scrolling = false

    init(mode: YearMode) {
        opening = Opening(mode: mode)
    }

    var viewport: CGRect? {
        guard let bounds, let pickerTop, pickerTop > bounds.minY else { return nil }
        return CGRect(
            x: bounds.minX,
            y: bounds.minY,
            width: bounds.width,
            height: min(bounds.maxY, pickerTop) - bounds.minY,
        )
    }

    func measureBounds(_ value: CGRect) {
        guard bounds != value else { return }
        bounds = value
        cancel()
    }

    func measurePicker(top: CGFloat) {
        guard pickerTop != top else { return }
        pickerTop = top
        cancel()
    }

    func scroll(_ phase: ScrollPhase, in opening: Opening) {
        guard self.opening == opening else { return }
        switch phase {
            case .idle: scrolling = false
            case .animating:
                // Timeline restores its rows below a fixed header. Calendar
                // scrolling changes the very frames the drawing would use.
                scrolling = switch opening.mode {
                    case .calendar: true
                    case .timeline: false
                }
            case .tracking, .interacting, .decelerating: scrolling = true
            @unknown default: scrolling = true
        }
        if scrolling {
            cancel()
        }
    }

    func select(_ destination: Opening, input: Input?) {
        guard destination.mode != opening.mode else { return }
        if phase == nil, !scrolling, let input, let endpoint, let viewport {
            phase = .awaitingDestination(Departure(
                input: input,
                source: endpoint,
                viewport: viewport,
            ))
        } else {
            phase = .fading
        }
        endpoint = nil
        scrolling = false
        opening = destination
    }

    func measure(_ value: Endpoint?, in opening: Opening) {
        guard self.opening == opening, value == nil || value?.mode == opening.mode,
              endpoint != value else { return }
        let previous = endpoint
        endpoint = value
        switch phase {
            case let .awaitingDestination(departure):
                guard let value, let flight = YearModeFlight(
                    departure: departure,
                    destination: value,
                ) else { return }
                phase = .moving(flight)
            case .moving:
                // A lazy grid can measure more months after the first layout.
                // They fade in normally if the original targets stayed put.
                if case let .overview(before) = previous, case let .overview(after) = value,
                   before.allSatisfy({ after[$0.key] == $0.value })
                {
                    return
                }
                // Never retarget a drawing after its destination moves or disappears.
                cancel()
            case .fading, nil: break
        }
    }

    func cancel() {
        guard phase != nil else { return }
        phase = .fading
    }

    func finish(_ opening: Opening) {
        guard self.opening == opening else { return }
        phase = nil
    }
}

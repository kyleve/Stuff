import BroadwayCore
import Observation
import SwiftUI

/// Holds the visible calendar still until its destination has finished scrolling.
/// Matching uses viewport rectangles, so moving tiles cannot alter scroll-target layout.
@MainActor
@Observable
final class CalendarZoomTransitionState {
    typealias Mode = CalendarPresentationState.Mode
    typealias Target = CalendarPresentationState.Target

    /// Points: ignore subpixel rounding in viewport sizes and scroll-edge alignment.
    private nonisolated static let geometryTolerance: CGFloat = 1

    typealias ID = PresentationID<CalendarZoomTransitionState>

    struct Measurement: Equatable {
        let mode: Mode
        let frames: [Target: CGRect]
        let viewport: CGRect
        let content: CGRect
    }

    struct Source {
        let id: ID
        let measurement: Measurement
        let destination: Mode
        let focus: Target?
        let alignment: UnitPoint

        var visibleFrames: [Target: CGRect] {
            measurement.frames.filter { $0.value.intersects(measurement.viewport) }
        }
    }

    struct Tile: Identifiable {
        enum Visibility: Equatable {
            case source
            case destination
            case both
        }

        let id: Target
        let source: CGRect
        let destination: CGRect
        let visibility: Visibility
    }

    struct Plan: Identifiable {
        let source: Source
        let tiles: [Tile]
        var id: ID {
            source.id
        }
    }

    enum Phase {
        case preparing(Source)
        case moving(Plan)
        case fading(Source)

        var source: Source {
            switch self {
                case let .preparing(source), let .fading(source): source
                case let .moving(plan): plan.source
            }
        }

        var showsTiles: Bool {
            switch self {
                case .preparing, .moving: true
                case .fading: false
            }
        }
    }

    private(set) var phase: Phase?

    /// Geometry changes on every scroll frame. Cache it without invalidating the
    /// calendar body; only starting or finishing a transition changes presentation.
    @ObservationIgnored private(set) var measurement: Measurement?
    @ObservationIgnored private var pendingFocus: Target?

    /// A zoom without a source (including Reduce Motion) has no overlay
    /// completion. Wait for the live destination to scroll into view instead.
    func requestFocusAfterLayout(_ target: Target?) {
        pendingFocus = phase == nil ? target : nil
        retriedPosition = false
    }

    @ObservationIgnored private var retriedPosition = false

    func takeReadyFocus(realign: (Target) -> Void = { _ in }) -> Target? {
        guard phase == nil, let pendingFocus, let measurement, measurement.mode.showsDayGrid,
              let frame = measurement.frames[pendingFocus]
        else { return nil }
        // The native scroll position can discard a command issued before
        // its targets mount during a crossfade. Reissue it once at layout.
        guard !frame.intersection(measurement.viewport).isEmpty else {
            if !retriedPosition {
                retriedPosition = true
                realign(pendingFocus)
            }
            return nil
        }
        self.pendingFocus = nil
        return pendingFocus
    }

    func updateMeasurement(_ measurement: Measurement?) {
        self.measurement = measurement
        if let measurement {
            resolve(destination: measurement)
        }
    }

    /// The mode change lays out the incoming scroll view. If it finishes without
    /// usable frames, crossfade to the live calendar. Once the tiles are moving, their
    /// own animation completion takes over.
    func withModeChange(
        style: WhereStylesheet.CalendarStyle.Overview,
        finish: @escaping (ID) -> Void,
        _ change: () -> Void,
    ) {
        var startedID: ID?
        let animation = style.usesSpatialMotion ? nil : style.animation
        withAnimation(animation, completionCriteria: .removed) {
            change()
            startedID = phase?.source.id
        } completion: {
            guard case let .preparing(source) = self.phase, source.id == startedID else { return }
            withAnimation(style.animation, completionCriteria: .removed) {
                self.phase = .fading(source)
            } completion: {
                finish(source.id)
            }
        }
    }

    func begin(
        from measurement: Measurement,
        to destination: Mode,
        focus: Target?,
        alignment: UnitPoint = .top,
    ) {
        guard phase == nil, measurement.mode != destination,
              measurement.frames.values.contains(where: { $0.intersects(measurement.viewport) })
        else { return }
        phase = .preparing(Source(
            id: PresentationID(),
            measurement: measurement,
            destination: destination,
            focus: focus,
            alignment: alignment,
        ))
    }

    func resolve(destination: Measurement) {
        guard let source = phase?.source,
              destination.mode == source.destination
        else { return }
        guard abs(destination.viewport.width - source.measurement.viewport.width) < Self
            .geometryTolerance,
            abs(destination.viewport.height - source.measurement.viewport.height) < Self
                .geometryTolerance
        else {
            cancel()
            return
        }
        guard case .preparing = phase, !destination.frames.isEmpty else { return }

        switch source.destination {
            case .overview:
                guard abs(destination.content.minY) < Self.geometryTolerance else { return }
            case .detail:
                guard let focus = source.focus, let frame = destination.frames[focus],
                      frame.intersects(destination.viewport)
                else { return }
                // Near either end of the year, the scroll view can run out of content
                // before the month reaches its requested alignment.
                let viewport = destination.viewport
                let availableHeight = viewport.height - frame.height
                let requestedY = viewport.minY + availableHeight * source.alignment.y
                let remaining = frame.minY - requestedY
                let tolerance = Self.geometryTolerance
                guard abs(remaining) < tolerance
                    || (remaining < 0 && abs(destination.content.minY - viewport.minY) < tolerance)
                    || (remaining > 0 && destination.content.maxY <= viewport.maxY + tolerance)
                else { return }
        }

        let shared = source.measurement.frames.keys.filter { destination.frames[$0] != nil }
        let anchor = source.focus.flatMap { shared.contains($0) ? $0 : nil }
            ?? shared.max {
                visibleArea(source.measurement.frames[$0], in: source.measurement.viewport)
                    < visibleArea(source.measurement.frames[$1], in: source.measurement.viewport)
            }
        guard let anchor,
              let sourceAnchor = source.measurement.frames[anchor],
              let destinationAnchor = destination.frames[anchor],
              sourceAnchor.width > 0, destinationAnchor.width > 0
        else {
            cancel()
            return
        }

        let sourceTargets = Set(source.visibleFrames.keys)
        let destinationTargets = Set(destination.frames.filter {
            $0.value.intersects(destination.viewport)
        }.keys)
        let targets = sourceTargets.union(destinationTargets)
        let tiles = targets.sorted(by: Self.ordered).compactMap { target -> Tile? in
            let from = Self.frame(
                for: target,
                in: source.measurement,
                other: destination,
                anchor: sourceAnchor,
                otherAnchor: destinationAnchor,
            )
            let to = Self.frame(
                for: target,
                in: destination,
                other: source.measurement,
                anchor: destinationAnchor,
                otherAnchor: sourceAnchor,
            )
            guard let from, let to, from.width > 0, from.height > 0,
                  to.width > 0, to.height > 0 else { return nil }
            // A projected frame can cross the viewport even when its real tile
            // is offscreen. Render only the copies that belong to each endpoint.
            let visibility: Tile.Visibility = sourceTargets.contains(target)
                ? (destinationTargets.contains(target) ? .both : .source) : .destination
            return Tile(id: target, source: from, destination: to, visibility: visibility)
        }
        phase = .moving(Plan(source: source, tiles: tiles))
    }

    @discardableResult
    func finish(_ id: ID, restoreFocus: (Target) -> Void = { _ in }) -> Bool {
        guard let source = phase?.source, source.id == id else { return false }
        phase = nil
        if source.destination.showsDayGrid, let target = source.focus {
            restoreFocus(target)
        }
        return true
    }

    func cancel() {
        pendingFocus = nil
        phase = nil
    }

    /// Match visible counterparts exactly. Other months continue the selected
    /// month's scale and translation instead of flying through the entire year.
    /// An offscreen estimate enters or leaves below the viewport at full width.
    private static func frame(
        for target: Target,
        in measurement: Measurement,
        other: Measurement,
        anchor: CGRect,
        otherAnchor: CGRect,
    ) -> CGRect? {
        if let frame = measurement.frames[target], frame.intersects(measurement.viewport) {
            return frame
        }
        guard let otherFrame = other.frames[target] else { return nil }
        switch target {
            case .month:
                return project(otherFrame, from: otherAnchor, to: anchor)
            case .estimate:
                let frame = measurement.frames[target] ?? otherFrame
                return CGRect(
                    x: frame.minX,
                    y: measurement.viewport.maxY,
                    width: frame.width,
                    height: frame.height,
                )
        }
    }

    private static func project(_ frame: CGRect, from: CGRect, to: CGRect) -> CGRect {
        let scale = to.width / from.width
        return CGRect(
            x: to.midX + (frame.midX - from.midX) * scale - frame.width * scale / 2,
            y: to.midY + (frame.midY - from.midY) * scale - frame.height * scale / 2,
            width: frame.width * scale,
            height: frame.height * scale,
        )
    }

    private func visibleArea(_ frame: CGRect?, in viewport: CGRect) -> CGFloat {
        guard let frame else { return 0 }
        let visible = frame.intersection(viewport)
        return visible.isNull ? 0 : visible.width * visible.height
    }

    static func ordered(_ lhs: Target, _ rhs: Target) -> Bool {
        if lhs.month != rhs.month {
            return lhs.month < rhs.month
        }
        switch (lhs, rhs) {
            case (.month, .estimate): return true
            case (.month, .month), (.estimate, .month), (.estimate, .estimate): return false
        }
    }
}

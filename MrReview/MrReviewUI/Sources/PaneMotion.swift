import Foundation
import Observation

enum ReviewPane: Int, CaseIterable, Hashable, Sendable {
    case library
    case review
    case discussion
    case thread
}

struct PaneChoice: Identifiable, Equatable {
    let id: UUID
    let title: String
    let label: String
}

struct PaneTrail: Equatable {
    let focus: ReviewPane
    let hasDiscussion: Bool
    var hasThread = false
    let selected: UUID?
    let order: [UUID]

    var last: ReviewPane {
        guard selected != nil else { return .library }
        if hasThread {
            return .thread
        }
        return hasDiscussion ? .discussion : .review
    }

    var panes: ArraySlice<ReviewPane> {
        ReviewPane.allCases.prefix(last.rawValue + 1)
    }

    func adjacentPane(_ step: Int) -> ReviewPane? {
        let index = focus.rawValue + step
        guard index <= last.rawValue else { return nil }
        return ReviewPane(rawValue: index)
    }

    func adjacentReview(_ step: Int) -> UUID? {
        guard let selected, let index = order.firstIndex(of: selected),
              order.indices.contains(index + step) else { return nil }
        return order[index + step]
    }
}

@MainActor @Observable
final class PaneMotion {
    enum Direction: Equatable {
        case horizontal
        case vertical

        init?(_ offset: CGPoint) {
            let x = abs(offset.x)
            let y = abs(offset.y)
            guard max(x, y) > 1.2 * min(x, y) else { return nil }
            self = x > y ? .horizontal : .vertical
        }
    }

    enum Target: Equatable {
        case pane(ReviewPane)
        case review(UUID)
    }

    enum Source: Equatable {
        case header(PaneTrail)
        case edge(destination: ReviewPane, backwards: Bool)

        func target(axis: Direction, delta: CGFloat) -> Target? {
            guard delta != 0 else { return nil }
            let step = delta < 0 ? 1 : -1
            switch self {
                case let .header(trail):
                    switch axis {
                        case .horizontal: return trail.adjacentPane(step).map(Target.pane)
                        case .vertical: return trail.adjacentReview(step).map(Target.review)
                    }
                case let .edge(pane, backwards):
                    guard axis == .horizontal, backwards == (delta > 0) else { return nil }
                    return .pane(pane)
            }
        }
    }

    private(set) var translation: CGFloat = 0
    private(set) var dragging = false
    private(set) var destination: ReviewPane?

    @ObservationIgnored private var active: (owner: UUID, source: Source, axis: Direction?)?

    /// An edge and the header can both be touched. Only the recognizer that
    /// began this swipe may move or settle the cards, even on cancellation.
    func begin(owner: UUID, source: Source, offset: CGPoint) {
        guard active == nil else { return }
        active = (owner, source, Direction(offset))
    }

    func move(owner: UUID, offset: CGPoint, width: CGFloat) {
        guard active?.owner == owner else { return }
        // A pan can begin at zero. Lock onto the first clear direction so a
        // diagonal finish cannot switch reviews while sliding cards.
        if active?.axis == nil {
            active?.axis = Direction(offset)
        }
        guard let active, active.axis == .horizontal else { return }
        if case let .pane(pane) = active.source.target(axis: .horizontal, delta: offset.x) {
            destination = pane
            translation = min(width, max(-width, offset.x))
            dragging = true
        } else {
            clearTranslation()
        }
    }

    func end(
        owner: UUID,
        source: Source,
        offset: CGPoint,
        velocity: CGPoint,
        width: CGFloat,
    ) -> Target? {
        guard let active, active.owner == owner else { return nil }
        defer { cancel(owner: owner) }
        guard active.source == source,
              let axis = active.axis ?? Direction(offset) else { return nil }
        let horizontal = axis == .horizontal
        let delta = horizontal ? offset.x : offset.y
        let speed = horizontal ? velocity.x : velocity.y
        let required = horizontal ? min(84, width * 0.24) : 48
        let flick = abs(delta) >= 22 && abs(speed) >= 500 && delta.sign == speed.sign
        guard abs(delta) >= required || flick else { return nil }
        return source.target(axis: axis, delta: delta)
    }

    func cancel(owner: UUID) {
        guard active?.owner == owner else { return }
        cancel()
    }

    func cancel() {
        active = nil
        clearTranslation()
    }

    private func clearTranslation() {
        destination = nil
        translation = 0
        dragging = false
    }
}

/// The narrow peeking card remains the only edge button. A swipe can start
/// farther into the content, without covering any of its controls.
struct PaneEdges: Equatable {
    let width: CGFloat
    let leading: ReviewPane?
    let trailing: ReviewPane?

    func source(at x: CGFloat, rightToLeft: Bool) -> PaneMotion.Source? {
        let position = rightToLeft ? width - x : x
        guard width > 0, position >= 0, position <= width else { return nil }
        let reach = min(44, width / 2)
        if position <= reach, let leading {
            return .edge(destination: leading, backwards: true)
        }
        if width - position <= reach, let trailing {
            return .edge(destination: trailing, backwards: false)
        }
        return nil
    }

    static func accepts(
        _ source: PaneMotion.Source,
        translation: CGPoint,
        velocity: CGPoint,
    ) -> Bool {
        let delta = translation == .zero ? velocity : translation
        guard case .edge = source, PaneMotion.Direction(delta) == .horizontal else { return false }
        return source.target(axis: .horizontal, delta: delta.x) != nil
    }
}

import SwiftUI
import UIKit

private enum PaneSurface: Equatable {
    case header(PaneTrail)
    case deck(PaneEdges)
}

/// Only the header accepts a vertical swipe. A card edge reveals a specific
/// neighbor, which can be two positions away when two cards fit side by side.
struct PaneSwipe: ViewModifier {
    let motion: PaneMotion
    private let surface: PaneSurface
    private let action: (PaneMotion.Target) -> Void

    @Environment(\.reviewStyle) private var style
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.scenePhase) private var scenePhase
    @State private var owner = UUID()

    init(motion: PaneMotion, edges: PaneEdges, visit: @escaping (ReviewPane) -> Void) {
        self.motion = motion
        surface = .deck(edges)
        action = { target in
            if case let .pane(pane) = target {
                visit(pane)
            }
        }
    }

    init(
        motion: PaneMotion,
        trail: PaneTrail,
        visit: @escaping (ReviewPane) -> Void,
        choose: @escaping (UUID) -> Void,
    ) {
        self.motion = motion
        surface = .header(trail)
        action = { target in
            switch target {
                case let .pane(pane): visit(pane)
                case let .review(id): choose(id)
            }
        }
    }

    func body(content: Content) -> some View {
        content
            .gesture(PanePan(
                motion: motion,
                owner: owner,
                surface: surface,
                action: action,
                animation: style.deck.settle,
                layoutDirection: layoutDirection,
            ))
            .onDisappear { motion.cancel(owner: owner) }
            .onChange(of: surface) {
                // An edge can survive a review switch in the same place.
                // Its old gesture still belongs to the original review.
                if case .header = surface {
                    motion.cancel()
                } else {
                    motion.cancel(owner: owner)
                }
            }
            .onChange(of: scenePhase) {
                if scenePhase != .active {
                    motion.cancel(owner: owner)
                }
            }
    }
}

private struct PanePan: UIGestureRecognizerRepresentable {
    let motion: PaneMotion
    let owner: UUID
    let surface: PaneSurface
    let action: (PaneMotion.Target) -> Void
    let animation: Animation?
    let layoutDirection: LayoutDirection

    func makeCoordinator(converter: CoordinateSpaceConverter) -> EdgeGate {
        EdgeGate(converter: converter)
    }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let gesture = UIPanGestureRecognizer()
        gesture.maximumNumberOfTouches = 1
        gesture.allowedScrollTypesMask = .continuous
        if case .deck = surface {
            gesture.delegate = context.coordinator
        }
        updateUIGestureRecognizer(gesture, context: context)
        return gesture
    }

    func updateUIGestureRecognizer(_ gesture: UIPanGestureRecognizer, context: Context) {
        guard case let .deck(edges) = surface else { return }
        let gate = context.coordinator
        gate.edges = edges
        gate.rightToLeft = layoutDirection == .rightToLeft
        let enabled = edges.leading != nil || edges.trailing != nil
        if gesture.isEnabled != enabled {
            gesture.isEnabled = enabled
        }
    }

    func handleUIGestureRecognizerAction(_ gesture: UIPanGestureRecognizer, context: Context) {
        let source: PaneMotion.Source
        let span: CGFloat
        switch surface {
            case let .header(trail):
                source = .header(trail)
                span = max(1, gesture.view?.bounds.width ?? 0)
            case let .deck(edges):
                guard let edge = context.coordinator.source else { return }
                source = edge
                span = edges.width
        }

        let offset = logical(gesture.translation(in: nil))
        switch gesture.state {
            case .began, .changed:
                if gesture.state == .began {
                    motion.begin(owner: owner, source: source, offset: offset)
                }
                if animation != nil {
                    motion.move(owner: owner, offset: offset, width: span)
                }
            case .ended:
                let speed = logical(gesture.velocity(in: nil))
                withAnimation(animation) {
                    if let target = motion.end(
                        owner: owner,
                        source: source,
                        offset: offset,
                        velocity: speed,
                        width: span,
                    ) {
                        action(target)
                    }
                }
            default:
                withAnimation(animation) { motion.cancel(owner: owner) }
        }
    }

    private func logical(_ point: CGPoint) -> CGPoint {
        CGPoint(x: layoutDirection == .rightToLeft ? -point.x : point.x, y: point.y)
    }
}

/// Decline other touches before competing with the underlying lists, editors
/// and text selection. A pan must head inwards before it can take over.
@MainActor
private final class EdgeGate: NSObject, UIGestureRecognizerDelegate {
    private let converter: UIGestureRecognizerRepresentableCoordinateSpaceConverter
    var edges: PaneEdges?
    var rightToLeft = false
    private(set) var source: PaneMotion.Source?

    init(converter: UIGestureRecognizerRepresentableCoordinateSpaceConverter) {
        self.converter = converter
    }

    func gestureRecognizer(_ gesture: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        guard gesture.state == .possible else { return false }
        let start = converter.convert(globalPoint: touch.location(in: nil))
        source = edges?.source(at: start.x, rightToLeft: rightToLeft)
        guard source != nil else { return false }
        var ancestor = touch.view
        while let view = ancestor {
            if let input = view as? any UITextInput,
               input.selectedTextRange?.isEmpty == false
            {
                return false
            }
            if view is UISlider || view is UISwitch {
                return false
            }
            ancestor = view.superview
        }
        return true
    }

    func gestureRecognizerShouldBegin(_ gesture: UIGestureRecognizer) -> Bool {
        guard let pan = gesture as? UIPanGestureRecognizer else { return false }
        // Continuous trackpad events arrive without an initial UITouch.
        if pan.numberOfTouches == 0 {
            source = edges?.source(at: converter.localLocation.x, rightToLeft: rightToLeft)
        }
        guard let source else { return false }
        var distance = pan.translation(in: nil)
        var speed = pan.velocity(in: nil)
        if rightToLeft {
            distance.x = -distance.x
            speed.x = -speed.x
        }
        return PaneEdges.accepts(source, translation: distance, velocity: speed)
    }
}

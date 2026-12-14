import SwiftUI

/// All three inputs use the source view's local coordinates. A point steers
/// the pointer during a drag. The viewport can be smaller than the source.
public struct BTooltipTarget<Selection: Hashable>: Equatable {
    public var selection: Selection
    public var rect: CGRect
    public var viewport: CGRect
    public var point: CGPoint?

    public init(selection: Selection, rect: CGRect, viewport: CGRect, point: CGPoint? = nil) {
        self.selection = selection
        self.rect = rect
        self.viewport = viewport
        self.point = point
    }

    /// Anchor to the entire modified control.
    public init(selection: Selection) {
        self.init(selection: selection, rect: .infinite, viewport: .infinite)
    }
}

public struct BTooltipStyle: Equatable, Sendable {
    public enum Fill: Equatable, Sendable {
        case opaque(Color)
        case frosted(tint: Color, opacity: Double)
    }

    public struct Shadow: Equatable, Sendable {
        public var color: Color
        public var radius: CGFloat
        public var offset: CGFloat

        public init(color: Color, radius: CGFloat, offset: CGFloat) {
            self.color = color
            self.radius = radius
            self.offset = offset
        }
    }

    public var fill: Fill = .opaque(Color(uiColor: .systemBackground))
    /// Fraction of the system material's blur radius for a frosted fill.
    /// A shorter blur preserves more of the colors behind the card.
    public var blurScale: CGFloat = 1
    public var maximumWidth: CGFloat = 330
    public var margin: CGFloat = 12
    public var cornerRadius: CGFloat = 20
    public var tipHeight: CGFloat = 11
    public var tipHalfWidth: CGFloat = 14
    public var gap: CGFloat = 3
    public var outline: Color = .black.opacity(0.16)
    public var outlineWidth: CGFloat = 1
    public var contact = Shadow(color: .black.opacity(0.13), radius: 2, offset: 2)
    public var ambient = Shadow(color: .black.opacity(0.16), radius: 15, offset: 7)
    public var spring: Animation = .spring(duration: 0.32, bounce: 0.17)
    public var slide: Animation = .interactiveSpring(response: 0.23, dampingFraction: 0.88)
    public var fade: Animation = .easeOut(duration: 0.16)
    public var reduceMotion = false

    public init() {}
}

struct BTooltipPlacement: Equatable {
    let frame: CGRect
    let above: Bool
    let tipX: CGFloat

    init?(
        target: CGRect,
        viewport: CGRect,
        point: CGPoint?,
        bounds: CGRect,
        style: BTooltipStyle,
        idealHeight: CGFloat,
    ) {
        let visible = target.intersection(viewport).intersection(bounds)
        let area = bounds.insetBy(dx: style.margin, dy: style.margin)
        let separation = style.tipHeight + style.gap
        guard !visible.isEmpty, bounds.width > 2 * style.margin,
              bounds.height > 2 * style.margin + separation else { return nil }
        let width = min(area.width, style.maximumWidth)
        let x = min(max(point?.x ?? visible.midX, visible.minX), visible.maxX)
        let left = min(max(area.minX, x - width / 2), area.maxX - width)
        // Keep the base clear of the corners in the shape, but let the
        // point lean into a partially visible cell at either edge.
        tipX = x - left

        // If neither side fits, a tall target can share its space with the
        // card. Keep a strip exposed for the tip and the tracking finger.
        let before = visible.minY - area.minY - separation
        let after = area.maxY - visible.maxY - separation
        let y = min(max(point?.y ?? visible.midY, visible.minY), visible.maxY)
        // Scroll long content before covering its target. Only a tile that
        // consumes most of the viewport needs to yield room for controls.
        let canOverlap = max(before, after) < min(idealHeight, area.height / 3)
        let top = canOverlap ? max(before, y - area.minY - separation) : before
        let bottom = canOverlap ? max(after, area.maxY - y - separation) : after
        above = before >= idealHeight || (after < idealHeight && top >= bottom)
        let height = min(idealHeight, above ? top : bottom)
        guard height > 0 else { return nil }
        let edge = above ? visible.minY - separation - height : visible.maxY + separation
        frame = CGRect(
            x: left,
            y: min(max(edge, area.minY), area.maxY - height),
            width: width,
            height: height,
        )
    }
}

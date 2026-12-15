import SwiftUI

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

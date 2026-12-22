import BroadwayCore
import SwiftUI

public struct BTooltipStyle: BStylesheet, Sendable {
    public enum Fill: Equatable, Sendable {
        case opaque(Color)
        /// A shorter blur preserves more of the colors behind the card.
        case frosted(tint: Color, opacity: Double, blurScale: CGFloat = 1)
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

    public struct Geometry: Equatable, Sendable {
        public var maximumWidth: CGFloat = 330
        public var margin: CGFloat = 12
        public var cornerRadius: CGFloat = 20
        public var tipHeight: CGFloat = 11
        public var tipHalfWidth: CGFloat = 14
        public var gap: CGFloat = 3
    }

    public struct Surface: Equatable, Sendable {
        public var fill: Fill = .opaque(Color(uiColor: .systemBackground))
        public var outline: Color = .black.opacity(0.16)
        public var outlineWidth: CGFloat = 1
        public var contact = Shadow(color: .black.opacity(0.13), radius: 2, offset: 2)
        public var ambient = Shadow(color: .black.opacity(0.16), radius: 15, offset: 7)
    }

    public struct Motion: Equatable, Sendable {
        public var spring: Animation = .spring(duration: 0.32, bounce: 0.17)
        public var slide: Animation = .interactiveSpring(response: 0.23, dampingFraction: 0.88)
        public var fade: Animation = .easeOut(duration: 0.16)
        public var initialScale: CGFloat = 0.75
        public var reduceMotion = false

        var transition: Animation {
            reduceMotion ? fade : spring
        }

        var hiddenScale: CGFloat {
            reduceMotion ? 1 : initialScale
        }
    }

    public var geometry = Geometry()
    public var surface = Surface()
    public var motion = Motion()

    public static let `default` = BTooltipStyle()

    public init() {}

    public init(context: SlicingContext) {
        let accessibility = context.traits.accessibility
        motion.reduceMotion = accessibility.isReduceMotionEnabled
        if accessibility.isDarkerSystemColorsEnabled {
            surface.outline = .primary.opacity(0.6)
            surface.outlineWidth = 1.5
        }
    }
}

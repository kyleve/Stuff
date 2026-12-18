import SwiftUI

extension WhereStylesheet.LocationWelcomeStyle {
    /// The lettering and glyphs fit fixed bands on the seal. The greeting below
    /// it carries the destination at the reader's preferred text size.
    struct Stamp: Equatable {
        var diameter: CGFloat = 112
        var angle = -12.0
        var paperOpacity = 0.78
        var sheenOpacity = 0.68
        var rimWidth: CGFloat = 3
        var rimInset: CGFloat = 5
        var hairline: CGFloat = 1
        var innerInset: CGFloat = 25
        var perforation = StrokeStyle(lineWidth: 1.4, lineCap: .round, dash: [1.2, 3])
        var lettering = WhereStylesheet.CardStyle.EntryStamp.Arc(
            radiusFraction: 0.37,
            font: .init(sizeFraction: 0.11, weight: .heavy, design: .monospaced),
            opacity: 1,
            maximumSweepDegrees: 132,
            sweepDegreesPerCharacter: 15,
        )
        var emojiFont = Font.system(size: 40)
        var starFont = Font.system(size: 11, weight: .bold)
        var symbolFont = Font.system(size: 12, weight: .bold)
        var symbolRadius: CGFloat = 40
        var lines = Lines()
        var burst = Burst()

        struct Lines: Equatable {
            var gap: CGFloat = 6
            var width: CGFloat = 1.5
            var spacing: CGFloat = 8
            var waveHeight: CGFloat = 12
            var opacity = 0.7
        }

        struct Burst: Equatable {
            var count = 32
            var distance: CGFloat = 140
            var fall: CGFloat = 42
            var radius: CGFloat = 2.2
            var accent = Color.orange
        }
    }
}

extension WhereStylesheet.LocationWelcomeStyle.Motion {
    struct Stamp: Equatable {
        var delay = 0.18
        var drop = 0.17
        var settle = 0.28
        var burst = 0.7
        var lift: CGFloat = 0.52
        var press: CGFloat = 1.09
        var turn = 14.0
    }
}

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
            var count = 18
            var distance: CGFloat = 140
            var fall: CGFloat = 42
            var glyphSize: CGFloat = 24
            var rotationDegrees = 32.0
        }
    }
}

extension WhereStylesheet.LocationWelcomeStyle.Motion {
    var printDuration: TimeInterval {
        max(
            border.duration,
            watermark.delay + max(watermark.fade, watermark.spring.settlingDuration),
        )
    }

    func borderScale(at index: Int, count: Int, elapsed: TimeInterval) -> CGFloat {
        let progress = border.progress(at: index, count: count, elapsed: elapsed)
        guard progress > 0, progress < 1 else { return progress }
        return Spring(duration: 1, bounce: 0.55).value(target: 1.0, time: progress)
    }

    /// Keep the last letter or border mark on time even when a longer name
    /// wraps or a larger card adds more marks to the perimeter.
    struct Sweep: Equatable {
        var delay: TimeInterval
        var travel: TimeInterval
        var step: TimeInterval

        var duration: TimeInterval {
            delay + travel + step
        }

        func progress(at index: Int, count: Int, elapsed: TimeInterval) -> Double {
            guard elapsed < duration else { return 1 }
            let start = delay + travel * Double(index) / Double(max(1, count - 1))
            return min(1, max(0, (elapsed - start) / step))
        }
    }

    struct Watermark: Equatable {
        var delay = 0.24
        var fade = 0.32
        var initialScale: CGFloat = 0.45
        var spring = Spring(duration: 0.52, bounce: 0.42)

        func opacity(at elapsed: TimeInterval) -> Double {
            min(1, max(0, (elapsed - delay) / fade))
        }

        func scale(at elapsed: TimeInterval) -> CGFloat {
            guard elapsed > delay else { return initialScale }
            guard elapsed < delay + spring.settlingDuration else { return 1 }
            return initialScale + spring.value(
                target: 1 - initialScale,
                time: elapsed - delay,
            )
        }
    }

    struct Stamp: Equatable {
        var delay = 0.18
        var drop = 0.17
        var settle = 0.28
        var burst = 0.7
        var lift: CGFloat = 0.52
        var press: CGFloat = 1.09
        var turn = 14.0

        var impact: TimeInterval {
            delay + drop
        }
    }
}

import SwiftUI

/// The native text layout owns wrapping, kerning and accessibility. Only
/// the ink rotates on the hinge, with no backplates behind the letters.
struct RegionWelcomeFlipboard: TextRenderer {
    let sweep: WhereStylesheet.LocationWelcomeStyle.Motion.Sweep
    let elapsed: TimeInterval

    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        let letters = layout.flatMap { $0.flatMap(\.self) }
        for (index, letter) in letters.enumerated() {
            let progress = sweep.progress(at: index, count: letters.count, elapsed: elapsed)
            guard progress > 0 else { break }
            if progress == 1 {
                context.draw(letter)
            } else {
                drawFlap(letter, progress: progress, in: context)
            }
        }
    }

    private func drawFlap(
        _ letter: Text.Layout.RunSlice,
        progress: Double,
        in context: GraphicsContext,
    ) {
        let bounds = letter.typographicBounds.rect
        // Allow the serif to extend past the letter's horizontal advance.
        let (upper, lower) = bounds.insetBy(dx: -bounds.height, dy: 0)
            .divided(atDistance: bounds.height / 2, from: .minYEdge)
        let scale = -cos(progress * .pi)

        // As the flap turns, the stationary half is uncovered from the top.
        var top = context
        let visible = upper.height * (1 + min(0, scale))
        top.clip(to: Path(upper.divided(atDistance: visible, from: .minYEdge).slice))
        top.draw(letter)

        // A hint of ink shows through the reverse side before the bottom
        // half swings past the hinge and faces the reader.
        guard abs(scale) > .ulpOfOne else { return }
        var flap = context
        flap.translateBy(x: 0, y: bounds.midY * (1 - scale))
        flap.scaleBy(x: 1, y: scale)
        flap.opacity = scale < 0 ? 0.42 * sin(progress * .pi) : 0.42 + 0.58 * scale
        flap.clip(to: Path(lower))
        flap.draw(letter, options: .disablesSubpixelQuantization)
    }
}

import SwiftUI

/// Fan the seal's region silhouettes upward to keep the greeting readable.
struct RegionWelcomeBurst: View {
    let progress: CGFloat
    let tint: Color
    let style: WhereStylesheet.LocationWelcomeStyle.Stamp
    let outline: Path

    var body: some View {
        let burst = style.burst
        let extent = style.diameter + 2 * (burst.distance + burst.glyphSize)
        Canvas { context, size in
            let bounds = outline.boundingRect
            guard !outline.isEmpty, bounds.width > 0, bounds.height > 0 else { return }
            let scale = burst.glyphSize / max(bounds.width, bounds.height) * min(1, progress * 5)
            context.translateBy(x: size.width / 2, y: size.height / 2)
            context.opacity = min(1, progress * 8) * (1 - progress * progress)
            for index in 0 ..< burst.count {
                let fraction = (CGFloat(index) + 0.5) / CGFloat(burst.count)
                let angle = CGFloat.pi * (1 + fraction)
                // Different cycles give each silhouette a stable size, reach, and spin across
                // frames.
                let reach = CGFloat(index * 5 % 13) / 12
                let weight = CGFloat(index * 3 % 7) / 6
                let spin = CGFloat(index * 7 % 11) / 5 - 1
                let glyphScale = scale * (0.6 + weight * 0.4)
                let travel = burst.distance * (0.35 + reach * 0.65)
                let distance = style.diameter / 2 + travel * progress * (2 - progress)
                var fleck = context
                fleck.translateBy(
                    x: cos(angle) * distance,
                    y: sin(angle) * distance + burst.fall * progress * progress,
                )
                fleck.rotate(by: .degrees(burst.rotationDegrees * spin * progress))
                fleck.scaleBy(x: glyphScale, y: glyphScale)
                fleck.translateBy(x: -bounds.midX, y: -bounds.midY)
                fleck.fill(outline, with: .color(tint))
            }
        }
        .frame(width: extent, height: extent)
    }
}

#if DEBUG
    #Preview {
        RegionWelcomeCard(
            presentation: .init(region: .newYork),
            dismissAction: {},
            planStayAction: { _ in },
        )
        .whereBroadwayRoot()
    }
#endif

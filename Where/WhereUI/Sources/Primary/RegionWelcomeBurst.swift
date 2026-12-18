import SFSafeSymbols
import SwiftUI

/// A fan of ink flecks and four-point stars leaves the top of the seal.
/// Keeping the lower arc clear leaves the greeting readable during the burst.
struct RegionWelcomeBurst: View {
    let progress: CGFloat
    let tint: Color
    let style: WhereStylesheet.LocationWelcomeStyle.Stamp

    var body: some View {
        let burst = style.burst
        let extent = style.diameter + 2 * burst.distance
        Canvas { context, size in
            context.translateBy(x: size.width / 2, y: size.height / 2)
            let star = context.resolve(Image(systemSymbol: .sparkle))
            for index in 0 ..< burst.count {
                let fraction = (CGFloat(index) + 0.5) / CGFloat(burst.count)
                let angle = CGFloat.pi * (1 + fraction)
                // Vary size and velocity independently. Each fleck keeps the same
                // trajectory as SwiftUI redraws the burst.
                let reach = CGFloat(index * 5 % 13) / 12
                let weight = CGFloat(index * 3 % 7) / 6
                let travel = burst.distance * (0.35 + reach * 0.65)
                let distance = style.diameter / 2 + travel * progress * (2 - progress)
                let radius = burst.radius * (0.6 + weight) * (1 - progress * progress)
                var fleck = context
                fleck.translateBy(
                    x: cos(angle) * distance,
                    y: sin(angle) * distance + burst.fall * progress * progress,
                )
                fleck.opacity = min(1, progress * 8) * (1 - progress * progress)
                if index.isMultiple(of: 3) {
                    var sparkle = star
                    sparkle.shading = .color(index.isMultiple(of: 2) ? tint : burst.accent)
                    fleck.rotate(by: .degrees(progress * 90))
                    let side = radius * 6
                    fleck.draw(
                        sparkle,
                        in: CGRect(x: -side / 2, y: -side / 2, width: side, height: side),
                    )
                } else {
                    let bounds = CGRect(
                        x: -radius,
                        y: -radius,
                        width: radius * 2,
                        height: radius * 2,
                    )
                    fleck.fill(Path(ellipseIn: bounds), with: .color(tint))
                }
            }
        }
        .frame(width: extent, height: extent)
    }
}

#if DEBUG
    #Preview {
        RegionWelcomeBurst(
            progress: 0.4,
            tint: .indigo,
            style: WhereStylesheet.default.locationWelcome.stamp,
        )
    }
#endif

import SwiftUI

struct RegionWelcomeBackground: View {
    let welcome: WhereStylesheet.LocationWelcomeStyle
    let tint: Color
    let microprint: Path?
    let watermark: Path?
    @Environment(\.stylesheet) private var stylesheet

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: welcome.cornerRadius)
        ZStack {
            if welcome.surface.usesReflection {
                shape.fill(.clear)
                    .glassEffect(
                        .regular.tint(tint.opacity(welcome.glassTintOpacity)),
                        in: shape,
                    )

                shape.fill(.background)
                    .opacity(welcome.paperOpacity)
            }

            ZStack {
                SecurityPrintRosette(
                    tint: tint,
                    wobble: stylesheet.card.regular.rosette.wobble,
                    lineWidth: stylesheet.card.regular.rosette.lineWidth,
                    primaryRingSpacing: stylesheet.card.regular.rosette.primaryRingSpacing,
                    secondaryRingSpacing: stylesheet.card.regular.rosette.secondaryRingSpacing,
                    primaryOpacity: stylesheet.card.rosetteFill.primary,
                    secondaryOpacity: stylesheet.card.rosetteFill.secondary,
                )

                if let artwork = stylesheet.card.regular.regionShape, let microprint,
                   let watermark
                {
                    let motion = welcome.motion
                    let center = artwork.watermark.center
                    RegionWelcomeReveal(motion: motion, duration: motion.printDuration) { elapsed in
                        ZStack {
                            RegionOutlineSecurityBorder(
                                paths: [microprint],
                                tint: tint,
                                cornerRadius: welcome.cornerRadius,
                                inset: artwork.securityBorder.inset,
                                glyphSize: artwork.securityBorder.glyphSize,
                                spacing: artwork.securityBorder.spacing,
                                opacity: artwork.securityBorder.opacity,
                            ) { index, count in
                                motion.borderScale(at: index, count: count, elapsed: elapsed)
                            }

                            RegionOutlineArtwork(
                                path: watermark,
                                tint: tint,
                                style: artwork.watermark,
                            )
                            .scaleEffect(
                                motion.watermark.scale(at: elapsed),
                                anchor: UnitPoint(x: center.x, y: center.y),
                            )
                            .opacity(motion.watermark.opacity(at: elapsed))
                        }
                    }
                }
            }
            .blendMode(stylesheet.card.securityPrint.backgroundBlendMode)
        }
        .clipShape(shape)
        // Clip the paper only. The stamp's ink flies past the top edge.
        .matteSurface(welcome.surface, tint: tint, in: shape)
        .allowsHitTesting(false)
    }
}

#if DEBUG
    #Preview("Welcome") {
        RegionWelcomeCard(
            presentation: .init(region: .newYork),
            dismissAction: {},
            planStayAction: { _ in },
        )
        .whereBroadwayRoot()
    }
#endif

import SwiftUI

/// Press the stamp and sweep the foil once per arrival.
struct RegionWelcomeImpression: ViewModifier {
    let welcome: WhereStylesheet.LocationWelcomeStyle
    @MotionIsStatic private var isStatic
    @State private var hasAppeared = false

    private struct Frame {
        // If a change to Reduce Motion recreates the animator after the card
        // appeared, the mark must stay visible without another trigger.
        var drop: CGFloat = 1
        var sheen: CGFloat = 0
    }

    func body(content: Content) -> some View {
        let motion = welcome.motion.stamp
        Group {
            if isStatic || !welcome.motion.usesSpatialMotion {
                content
            } else {
                content
                    .keyframeAnimator(initialValue: Frame(), trigger: hasAppeared) { mark, frame in
                        let distance = 1 - frame.drop
                        mark
                            .overlay {
                                if welcome.surface.usesReflection, frame.sheen > 0,
                                   frame.sheen < 1
                                {
                                    FoilSweep(
                                        progress: frame.sheen,
                                        opacity: welcome.stamp.sheenOpacity,
                                    )
                                    .mask(mark)
                                    .allowsHitTesting(false)
                                    .accessibilityHidden(true)
                                }
                            }
                            .opacity(min(1, frame.drop * 2))
                            .scaleEffect(1 + motion.lift * distance)
                            .rotationEffect(.degrees(motion.turn * distance))
                    } keyframes: { _ in
                        KeyframeTrack(\.drop) {
                            MoveKeyframe(0)
                            LinearKeyframe(0, duration: motion.delay)
                            CubicKeyframe(motion.press, duration: motion.drop)
                            SpringKeyframe(1, duration: motion.settle, spring: .bouncy)
                        }
                        KeyframeTrack(\.sheen) {
                            LinearKeyframe(0, duration: motion.impact)
                            LinearKeyframe(1, duration: motion.burst)
                        }
                    }
                    .opacity(hasAppeared ? 1 : 0)
            }
        }
        // A card first shown with Reduce Motion has already earned its stamp.
        // Turning motion back on while it's open should not replay the arrival.
        .onAppear { hasAppeared = true }
    }
}

private struct FoilSweep: View {
    let progress: CGFloat
    let opacity: Double

    var body: some View {
        let x = progress * 1.6 - 0.3
        LinearGradient(
            colors: [.clear, .white.opacity(opacity), .clear],
            startPoint: UnitPoint(x: x - 0.18, y: 0.35),
            endPoint: UnitPoint(x: x + 0.18, y: 0.65),
        )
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

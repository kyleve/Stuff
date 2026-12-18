import SwiftUI

/// The handoff from falling stamp to flying ink stays on one animation clock.
/// Nothing waits for the animation to finish before the card can be used.
struct RegionWelcomeImpression: ViewModifier {
    let welcome: WhereStylesheet.LocationWelcomeStyle
    let tint: Color
    let outline: Path?
    @MotionIsStatic private var isStatic
    @State private var hasAppeared = false

    private struct Frame {
        // If a change to Reduce Motion recreates the animator after the card
        // appeared, the mark must stay visible without another trigger.
        var drop: CGFloat = 1
        var burst: CGFloat = 0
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
                                if welcome.surface.usesReflection, frame.burst > 0,
                                   frame.burst < 1
                                {
                                    FoilSweep(
                                        progress: frame.burst,
                                        opacity: welcome.stamp.sheenOpacity,
                                    )
                                    .mask(mark)
                                }
                            }
                            .opacity(min(1, frame.drop * 2))
                            .scaleEffect(1 + motion.lift * distance)
                            .rotationEffect(.degrees(motion.turn * distance))
                            .overlay {
                                if let outline, frame.burst > 0, frame.burst < 1 {
                                    RegionWelcomeBurst(
                                        progress: frame.burst,
                                        tint: tint,
                                        style: welcome.stamp,
                                        outline: outline,
                                    )
                                }
                            }
                    } keyframes: { _ in
                        KeyframeTrack(\.drop) {
                            MoveKeyframe(0)
                            LinearKeyframe(0, duration: motion.delay)
                            CubicKeyframe(motion.press, duration: motion.drop)
                            SpringKeyframe(1, duration: motion.settle, spring: .bouncy)
                        }
                        KeyframeTrack(\.burst) {
                            LinearKeyframe(0, duration: motion.delay + motion.drop)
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

import SwiftUI

/// Each layer starts once it has content. A cache miss for the artwork
/// shouldn't hold up the greeting or consume its animation time.
struct RegionWelcomeReveal<Content: View>: View {
    let motion: WhereStylesheet.LocationWelcomeStyle.Motion
    let duration: TimeInterval
    @ViewBuilder let content: (TimeInterval) -> Content
    @MotionIsStatic private var isStatic
    @State private var hasAppeared = false

    var body: some View {
        Group {
            if isStatic || !motion.usesSpatialMotion {
                content(duration)
            } else {
                KeyframeAnimator(initialValue: duration, trigger: hasAppeared) { elapsed in
                    content(hasAppeared ? elapsed : 0)
                } keyframes: { _ in
                    MoveKeyframe(0)
                    LinearKeyframe(duration, duration: duration)
                }
            }
        }
        // Re-enabling motion while the card is open should keep the final pose.
        .onAppear { hasAppeared = true }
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

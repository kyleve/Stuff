import SwiftUI

/// Tip the welcome page toward the reader, then tuck it up and away on dismissal.
struct LocationWelcomeTransitionModifier: ViewModifier {
    let scale: CGFloat
    let rotationDegrees: Double
    let pitchDegrees: Double
    let verticalOffset: CGFloat

    func body(content: Content) -> some View {
        content
            .scaleEffect(scale)
            .rotation3DEffect(.degrees(pitchDegrees), axis: (x: 1, y: 0, z: 0))
            .rotationEffect(.degrees(rotationDegrees))
            .offset(y: verticalOffset)
    }
}

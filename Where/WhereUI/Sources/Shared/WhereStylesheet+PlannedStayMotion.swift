import SwiftUI

extension WhereStylesheet {
    /// Brief feedback for a change to an adjacent stay or a shared travel date.
    struct PlannedStayMotion: Equatable {
        static let standard = Self()

        var usesSpatialMotion = true

        let durationChange = Animation.easeOut(duration: 0.2)
        let emphasis: Duration = .milliseconds(520)
        let nudge: Duration = .milliseconds(320)
        let distance: CGFloat = 4
    }
}

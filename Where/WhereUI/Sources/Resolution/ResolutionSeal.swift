import SFSafeSymbols
import SnapshotKit
import SwiftUI

extension WhereStylesheet {
    /// Scale and timing of the seal after the last correction in Resolve.
    struct ResolutionSealMotion: Equatable {
        static let standard = Self()

        var usesSpatialMotion = true

        let lifted: CGFloat = 1.16
        let compressed: CGFloat = 0.93
        let press: TimeInterval = 0.13
        let settle: TimeInterval = 0.24
        let draw: TimeInterval = 0.22
    }
}

struct ResolutionSeal: View {
    let stamp: ResolutionStamp
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.stylesheet.resolutionSeal) private var motion
    @MotionIsStatic private var isStatic
    /// Reduce Motion retains tactile confirmation. Captures stay silent.
    @Environment(\.isCapturingSnapshot) private var capturingSnapshot

    private struct Frame {
        var scale: CGFloat = 1
        var check: CGFloat = 1
    }

    var body: some View {
        let mark = Image(systemSymbol: .checkmarkSeal)
        let ready = stamp.ready
        Group {
            if scenePhase != .active || capturingSnapshot {
                mark
            } else if isStatic || !motion.usesSpatialMotion {
                mark.sensoryFeedback(.impact(weight: .light), trigger: stamp.lastPress)
            } else {
                mark
                    .keyframeAnimator(
                        initialValue: Frame(),
                        trigger: stamp.lastPress,
                    ) { icon, frame in
                        icon
                            .clipShape(
                                CheckmarkReveal(progress: frame.check),
                                style: .init(eoFill: true),
                            )
                            .scaleEffect(frame.scale)
                            .sensoryFeedback(
                                .impact(weight: .light),
                                trigger: frame.check > 0,
                            ) { _, contact in
                                contact
                            }
                    } keyframes: { _ in
                        KeyframeTrack(\.scale) {
                            MoveKeyframe(motion.lifted)
                            CubicKeyframe(motion.compressed, duration: motion.press)
                            SpringKeyframe(1, duration: motion.settle, spring: .smooth)
                        }
                        KeyframeTrack(\.check) {
                            MoveKeyframe(0)
                            LinearKeyframe(0, duration: motion.press)
                            LinearKeyframe(1, duration: motion.draw)
                        }
                    }
            }
        }
        // This task belongs to the actual empty branch of the navigation
        // root. A save can finish while that root is covered by an editor.
        .task(id: ready) {
            guard let ready, scenePhase == .active, !Task.isCancelled else { return }
            stamp.consume(ready)
        }
    }
}

/// Reveal just the center of the existing symbol from left to right.
/// Its outline stays intact throughout the press.
private struct CheckmarkReveal: Shape {
    let progress: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path(rect)
        if progress < 1 {
            let side = min(rect.width, rect.height) / 2
            path.addRect(CGRect(
                x: rect.midX - side / 2 + progress * side,
                y: rect.midY - side / 2,
                width: (1 - progress) * side,
                height: side,
            ))
        }
        return path
    }
}

#if DEBUG
    #Preview { ResolutionView.snapshotPreviews }
#endif

import Foundation

/// The 3D surface can give up pixels on long, expensive drives. Retry full
/// detail once after a sustained recovery, even if alternating 60/30 Hz
/// frames would otherwise keep switching the drawable back and forth.
struct DrivingResolution {
    private enum Quality {
        case full
        case reduced
        case retry
        case limited
    }

    private var quality = Quality.full
    private var frames = 0
    private var duration: TimeInterval = 0
    private var previous: TimeInterval?

    var pixels: CGFloat {
        #if targetEnvironment(macCatalyst)
            let full: CGFloat = 2_800_000
        #else
            let full: CGFloat = 1_550_000
        #endif
        switch quality {
            case .full, .retry: return full
            case .reduced, .limited: return full * 0.67
        }
    }

    mutating func sample(at now: TimeInterval, moving: Bool) {
        guard moving else {
            self = DrivingResolution()
            return
        }
        defer { previous = now }
        guard let previous, previous < now, quality != .limited else { return }
        // Give an isolated slow tile upload less weight than an entire
        // stretch of wet road that misses frame deadlines.
        duration += min(now - previous, 0.05)
        frames += 1
        guard duration >= (quality == .reduced ? 6 : 1.5) else { return }
        let fps = Double(frames) / duration
        switch quality {
            case .full:
                if fps < 40 {
                    quality = .reduced
                }
            case .reduced:
                if fps > 58 {
                    quality = .retry
                }
            case .retry:
                if fps < 40 {
                    quality = .limited
                }
            case .limited: break
        }
        frames = 0
        duration = 0
    }
}

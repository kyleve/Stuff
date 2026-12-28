import Foundation
import MrReviewAPI

/// Offsets also change when UIKit measures cells, restores the reader's
/// position or moves the scroll indicator. Only a content pan (including a
/// wheel or trackpad) can supply a reading offset. Momentum can finish the
/// current file but cannot start a second one.
struct PullScrollInput {
    enum Motion {
        case stationary
        case reading
        case coasting
        case bypass
    }

    private var allowed = false
    private var pending: Motion = .stationary
    private var offset: CGFloat?

    mutating func begin(nearIndicator: Bool) {
        allowed = !nearIndicator
        if nearIndicator {
            cancel()
        }
    }

    mutating func cancel() {
        allowed = false
        pending = .bypass
        offset = nil
    }

    mutating func moved(
        to y: CGFloat,
        panning: Bool,
        coasting: Bool,
        speed: CGFloat,
        height: CGFloat,
    ) {
        // Three viewport heights per second is a fling. Keep ignoring its
        // slow tail until the next gesture, even on a long list of tiny files.
        guard allowed, panning || coasting, abs(speed) <= height * 3 else {
            cancel()
            return
        }
        pending = panning ? .reading : .coasting
        offset = y
    }

    mutating func consume(at y: CGFloat) -> Motion {
        defer {
            pending = .stationary
            offset = nil
        }
        if let offset, offset != y {
            return .bypass
        }
        return pending
    }
}

/// Follow the leading file, never the range of file indices between two
/// offsets. A gap or a replacement patch breaks the evidence of reading.
struct ScrollPass {
    struct File: Equatable {
        let section: Int
        let version: Int
        let target: ProgressTarget
    }

    private struct Visit {
        let file: File
        let start: ContinuousClock.Instant
        var visibleEnd: CGFloat?
        var readDuringPan = false
    }

    private var visit: Visit?
    private var lastTop: CGFloat?

    var section: Int? {
        visit?.file.section
    }

    mutating func update(
        file: File?,
        leadingSection: Int,
        atStart: Bool,
        visibleEnd: CGFloat?,
        top: CGFloat,
        height: CGFloat,
        motion: PullScrollInput.Motion,
        now: ContinuousClock.Instant,
    ) -> ProgressTarget? {
        let delta = top - (lastTop ?? top)
        lastTop = top
        // Require overlapping samples. In particular, a scrollbar jump can
        // cross many fully loaded files in a single layout pass.
        guard motion != .bypass, abs(delta) <= height / 2 else {
            visit = nil
            return nil
        }
        var finished: ProgressTarget?
        if let previous = visit, previous.file != file {
            visit = nil
            // A short file flying through the viewport is easy to miss. It
            // must lead for at least 350 ms and its end must actually pass
            // above the viewport in the direction of the reader's movement.
            if motion == .reading || (motion == .coasting && previous.readDuringPan),
               delta > 0, previous.file.section < leadingSection,
               let end = previous.visibleEnd, end <= top + 0.5,
               now - previous.start >= .milliseconds(350)
            {
                finished = previous.file.target
            }
        }
        if let file, visit == nil, atStart, motion != .coasting {
            visit = Visit(file: file, start: now)
        }
        visit?.visibleEnd = visibleEnd
        if motion == .reading {
            visit?.readDuringPan = true
        }
        return finished
    }
}

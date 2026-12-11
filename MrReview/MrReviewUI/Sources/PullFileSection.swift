import Foundation
import MrReviewAPI
import Observation

/// File-local state for one immutable comparison. Loading context for this file
/// must not rebuild another file or invalidate its line controls.
@MainActor @Observable
final class PullFileSection: Identifiable {
    let file: PullFile
    nonisolated var id: String {
        file.id
    }

    var entries: [PullReader.Entry] = []
    private(set) var patch: PullPatch?
    private(set) var lineNumberSample = "1"
    var projection: PullProjection?
    private(set) var prose: PullProse?
    var source = false
    var issue: String?
    var context = 3
    var request: UUID?

    init(file: PullFile) {
        self.file = file
    }

    func display(_ patch: PullPatch, prose: PullProse?) {
        self.patch = patch
        self.prose = prose
        // Every row measures the same monospaced digits, including lines hidden by folds.
        lineNumberSample = String(patch.lines.reduce(1) { max($0, $1.old ?? 0, $1.new ?? 0) })
    }
}

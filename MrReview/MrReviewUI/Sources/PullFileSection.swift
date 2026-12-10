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
    var patch: PullPatch?
    var projection: PullProjection?
    var prose: PullProse?
    var source = false
    var issue: String?
    var context = 3
    var request: UUID?

    init(file: PullFile) {
        self.file = file
    }
}

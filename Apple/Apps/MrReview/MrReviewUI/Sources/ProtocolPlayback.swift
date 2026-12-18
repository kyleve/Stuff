import Foundation
import MrReviewAPI
import Observation

@Observable @MainActor
final class ProtocolPlayback {
    let run: ProtocolRun
    let revision: String
    private(set) var index = 0
    private(set) var playing = false
    private(set) var issue: String?

    init(run: ProtocolRun, revision: String) {
        self.run = run
        self.revision = revision
    }

    var state: ProtocolState? {
        run.steps.indices.contains(index) ? run.steps[index] : nil
    }

    func source(in manifest: PullViewerManifest, graph: ProtocolGraph) -> PullViewerSource? {
        guard let line = state?.sourceLine, let proof = manifest.evidence.first(where: {
            $0.revision == revision && $0.cases
                .contains { $0.config == run.config && $0.logSHA256 == run.logSHA256 }
        }) else { return nil }
        let path = proof.folder.isEmpty ? proof.module : proof.folder + "/" + proof.module
        let matches = manifest.sources.filter {
            $0.revision == revision && $0.path.utf8.elementsEqual(path.utf8)
                && $0.lines?.contains(line) == true && graph.nodeBySource[$0.id] != nil
        }
        return matches.count == 1 ? matches.first : nil
    }

    var atEnd: Bool {
        index + 1 >= run.steps.count
    }

    func move(to newIndex: Int) {
        playing = false
        guard run.steps.indices.contains(newIndex) else { return }
        index = newIndex
        issue = nil
    }

    func toggle() {
        guard !playing else { playing = false; return }
        guard run.steps.count > 1 else { return }
        if atEnd {
            index = 0
        }
        issue = nil
        playing = true
    }

    func pause() {
        playing = false
    }

    /// The recorded sequence may be partial. Never run the clock across a missing state.
    func advance() {
        guard playing, let state, !atEnd else { playing = false; return }
        let next = run.steps[index + 1]
        guard next.number == state.number + 1 else {
            issue = "The recording has a gap after this state."
            playing = false
            return
        }
        index += 1
        if atEnd {
            playing = false
        }
    }
}

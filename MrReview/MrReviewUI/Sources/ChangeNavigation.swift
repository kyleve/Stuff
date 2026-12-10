import Foundation
import MrReviewAPI

/// A change is addressed by the first edit. Context length, paired rows and
/// folded presentation can all change the displayed row number.
struct ChangeStop: Equatable {
    let hunk: Int
    let side: PullSide
    let line: Int

    static func stops(in rows: [PullRow]) -> [Self] {
        var result = [Self]()
        for row in rows where row.isEdit && result.last?.hunk != row.hunk {
            if let old = row.before?.old {
                result.append(Self(hunk: row.hunk, side: .old, line: old))
            } else if let new = row.after?.new {
                result.append(Self(hunk: row.hunk, side: .new, line: new))
            }
        }
        return result
    }
}

extension PullReader {
    private var changePosition: (index: Int, hunk: Int?)? {
        // A second key can arrive before the first jump reaches the viewport.
        guard let position = scroll?.position ?? top,
              let index = indices[position.file] else { return nil }
        let projection = projections[position.file]
        let hunk = projection?.byID[position].flatMap { projection?.rows[$0].hunk }
        return (index, hunk)
    }

    private func nextStop(_ direction: Int) -> (index: Int, stop: ChangeStop?)? {
        let files = review.diff.files
        guard !files.isEmpty else { return nil }
        guard let here = changePosition else { return direction > 0 ? (0, nil) : nil }
        let file = files[here.index]
        let stops = projections[file.id]?.changes ?? []
        if let hunk = here.hunk {
            let next = direction > 0 ? stops.first { $0.hunk > hunk } : stops
                .last { $0.hunk < hunk }
            if let next {
                return (here.index, next)
            }
        } else if direction > 0, !file.isImage,
                  !stops.isEmpty || patches[file.id] == nil
        {
            return (here.index, stops.first)
        }
        let index = here.index + direction
        return files.indices.contains(index) ? (index, nil) : nil
    }

    func canStep(_ direction: Int) -> Bool {
        nextStop(direction) != nil
    }

    func step(
        _ direction: Int,
        patch: @MainActor (String, Int) async throws -> PullPatch,
    ) async {
        guard let next = nextStop(direction) else { return }
        let file = review.diff.files[next.index]
        let origin = navigationID
        let position = top
        let request = UUID()
        changeRequest = request
        // A slow patch must not pull focus back from a search or reply.
        // An explicit button press on already loaded content still works.
        let loading = !file.isImage && patches[file.id] == nil
        let drafts = code?.editors.mapValues { $0.text }
        let editing = loading && ReadingResponder.editing
        func stillHere() -> Bool {
            guard !Task.isCancelled, navigationID == origin, top == position,
                  changeRequest == request else { return false }
            return !loading || ((editing || !ReadingResponder.editing) &&
                drafts == code?.editors.mapValues { $0.text })
        }
        if loading {
            do {
                let loaded = try await patch(file.id, contexts[file.id] ?? 3)
                guard stillHere() else { return }
                guard loaded.file == file else {
                    warning = "The patch does not match this comparison."
                    return
                }
                if let problem = loaded.issue, loaded.lines.isEmpty,
                   max(file.additions ?? 0, file.deletions ?? 0) > 0
                {
                    warning = problem
                    return
                }
                display(loaded)
            } catch {
                if stillHere(),
                   !(error is CancellationError)
                {
                    warning = error.localizedDescription
                }
                return
            }
        }
        guard stillHere() else { return }
        let changes = projections[file.id]?.changes
        let stop = next.stop ?? (direction > 0 ? changes?.first : changes?.last)
        if let stop {
            go(destination(file.id, side: stop.side, lines: stop.line ... stop.line))
        } else {
            go(destination(file.id))
        }
    }
}

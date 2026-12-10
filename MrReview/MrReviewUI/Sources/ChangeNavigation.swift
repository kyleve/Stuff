import Foundation
import MrReviewAPI

/// A change is addressed by the first edit. Context length, paired rows and
/// folded presentation can all change the displayed row number.
struct ChangeStop: Equatable {
    let hunk: Int
    let start: Double
    let side: PullSide
    let line: Int

    static func stops(in rows: [PullRow], patchCount: Int) -> [Self] {
        var result = [Self]()
        // The header and leading context belong to the upcoming edit. Measure
        // before folding so a hidden hunk is still reachable by dragging.
        var start = 0.0
        for row in rows {
            if row.before?.kind == .header {
                start = Double(row.patchIndex) / Double(patchCount)
            }
            guard row.isEdit, result.last?.hunk != row.hunk else { continue }
            if let old = row.before?.old {
                result.append(Self(hunk: row.hunk, start: start, side: .old, line: old))
            } else if let new = row.after?.new {
                result.append(Self(hunk: row.hunk, start: start, side: .new, line: new))
            }
        }
        return result
    }
}

extension [ChangeStop] {
    func change(at fraction: Double) -> ChangeStop? {
        last { $0.start <= fraction }
    }
}

extension PullReader {
    private var changePosition: (index: Int, hunk: Int?)? {
        // A second key can arrive before the first jump reaches the viewport.
        guard let position = scroll?.position ?? top,
              let index = indices[position.file] else { return nil }
        let projection = section(position.file)?.projection
        let hunk = projection?.byID[position].flatMap { projection?.rows[$0].hunk }
        return (index, hunk)
    }

    private func nextStop(_ direction: Int) -> (index: Int, stop: ChangeStop?)? {
        let files = review.diff.files
        guard !files.isEmpty else { return nil }
        guard let here = changePosition else { return direction > 0 ? (0, nil) : nil }
        let file = files[here.index]
        let stops = section(file.id)?.projection?.changes ?? []
        if let hunk = here.hunk {
            let next = direction > 0 ? stops.first { $0.hunk > hunk } : stops
                .last { $0.hunk < hunk }
            if let next {
                return (here.index, next)
            }
        } else if direction > 0, !file.isImage,
                  !stops.isEmpty || section(file.id)?.patch == nil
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
        await move(to: review.diff.files[next.index], patch: patch) { changes in
            next.stop ?? (direction > 0 ? changes.first : changes.last)
        }
    }

    func jump(
        _ file: String,
        fraction: Double?,
        patch: @MainActor (String, Int) async throws -> PullPatch,
    ) async {
        guard !Task.isCancelled, let index = indices[file] else { return }
        guard let fraction else {
            go(destination(file))
            return
        }
        await move(to: review.diff.files[index], patch: patch) { $0.change(at: fraction) }
    }

    private func move(
        to file: PullFile,
        patch: @MainActor (String, Int) async throws -> PullPatch,
        select: ([ChangeStop]) -> ChangeStop?,
    ) async {
        guard !Task.isCancelled else { return }
        let origin = navigationID
        let position = top
        let request = UUID()
        changeRequest = request
        moveFailure = nil
        // A slow patch must not pull focus back from a search or reply.
        // An explicit button press on already loaded content still works.
        let loading = !file.isImage && section(file.id)?.patch == nil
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
                let loaded = try await patch(file.id, section(file.id)?.context ?? 3)
                guard stillHere() else { return }
                guard loaded.file == file else {
                    moveFailure = file.path + " · The patch does not match this comparison."
                    return
                }
                if let problem = loaded.issue, loaded.lines.isEmpty,
                   max(file.additions ?? 0, file.deletions ?? 0) > 0
                {
                    moveFailure = file.path + " · " + problem
                    return
                }
                display(loaded)
            } catch {
                if stillHere(),
                   !(error is CancellationError)
                {
                    moveFailure = file.path + " · " + error.localizedDescription
                }
                return
            }
        }
        guard stillHere() else { return }
        let stop = select(section(file.id)?.projection?.changes ?? [])
        if let stop {
            go(destination(file.id, side: stop.side, lines: stop.line ... stop.line))
        } else {
            go(destination(file.id))
        }
    }
}

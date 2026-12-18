import Foundation
import MrReviewAPI

/// A change is addressed by the first edit. Context length, paired rows and
/// folded presentation can all change the displayed row number.
struct ChangeStop: Equatable {
    let hunk: Int
    let start: Double
    let side: PullSide
    let line: Int
    var blockID: String?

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

/// Read uses the same section boundaries as a plan page. Index the source
/// once so moving the top block doesn't rescan the document for headings.
struct DocumentPositions {
    let stops: [ChangeStop]
    let ticks: [Double]
    private var byBlock = [String: (section: Int, fraction: Double)]()

    init(_ page: ReviewDocument, side: PullSide) {
        let plan = PlanMap([page])
        var sections = [ChangeStop]()
        for block in page.blocks {
            let passage = Passage(page: page.id, block: block.id)
            guard let location = plan.location(passage) else { continue }
            let number = location.index + 1
            let start = plan.map.location(location.index, fraction: location.fraction)
            byBlock[block.id] = (number, start)
            if location.fraction == 0 {
                sections.append(.init(
                    hunk: number,
                    start: start,
                    side: side,
                    line: block.line,
                    blockID: block.id,
                ))
            }
        }
        stops = sections
        ticks = sections.dropFirst().map(\.start)
    }

    func location(_ position: PullPosition?) -> (section: Int, fraction: Double)? {
        guard let block = position?.blockID else { return nil }
        return byBlock[block]
    }
}

extension PullReader {
    private var changePosition: (index: Int, hunk: Int?)? {
        // A second key can arrive before the first jump reaches the viewport.
        guard let position = scroll?.position ?? top,
              let index = indices[position.file] else { return nil }
        if readsDocument(position.file) {
            return (index, sections[index].documentPositions?.location(position)?.section)
        }
        let projection = section(position.file)?.projection
        let hunk = projection?.byID[position].flatMap { projection?.rows[$0].hunk }
        return (index, hunk)
    }

    private func nextStop(_ direction: Int) -> (index: Int, stop: ChangeStop?)? {
        let files = review.diff.files
        guard !files.isEmpty else { return nil }
        func adjacent(to index: Int) -> (index: Int, stop: ChangeStop?)? {
            var next = index + direction
            while files.indices.contains(next) {
                if !hidesArchive(files[next].id) {
                    return (next, nil)
                }
                next += direction
            }
            return nil
        }
        guard let here = changePosition else { return direction > 0 ? adjacent(to: -1) : nil }
        let file = files[here.index]
        guard !hidesArchive(file.id) else { return adjacent(to: here.index) }
        let section = sections[here.index]
        let reading = readsDocument(file.id)
        let stops = reading ? section.documentPositions?.stops ?? [] : section.projection?
            .changes ?? []
        if let hunk = here.hunk {
            let next = direction > 0 ? stops.first { $0.hunk > hunk } : stops
                .last { $0.hunk < hunk }
            if let next {
                return (here.index, next)
            }
        } else if direction > 0, !file.isImage,
                  !stops.isEmpty || (!reading && section.patch == nil)
        {
            return (here.index, stops.first)
        }
        return adjacent(to: here.index)
    }

    private func canReturnToDescription(_ direction: Int) -> Bool {
        direction < 0 && map.hasDescription && changePosition != nil
    }

    func canStep(_ direction: Int) -> Bool {
        nextStop(direction) != nil || canReturnToDescription(direction)
    }

    func step(
        _ direction: Int,
        patch: @MainActor (String, Int) async throws -> PullPatch,
    ) async {
        guard !Task.isCancelled else { return }
        guard let next = nextStop(direction) else {
            if canReturnToDescription(direction) {
                goToDescription(fraction: nil)
            }
            return
        }
        let fraction = next.stop?.start ?? (direction > 0 ? 0 : 1)
        await move(to: review.diff.files[next.index], fraction: fraction, patch: patch) { changes in
            next.stop ?? (direction > 0 ? changes.first : changes.last)
        }
    }

    func jump(
        _ file: String,
        fraction: Double?,
        patch: @MainActor (String, Int) async throws -> PullPatch,
    ) async {
        guard !Task.isCancelled else { return }
        if file.isEmpty {
            goToDescription(fraction: fraction)
            return
        }
        guard let index = indices[file] else { return }
        guard let fraction else {
            go(destination(file))
            return
        }
        await move(to: review.diff.files[index], fraction: fraction, patch: patch) {
            $0.change(at: fraction)
        }
    }

    private func move(
        to file: PullFile,
        fraction: Double,
        patch: @MainActor (String, Int) async throws -> PullPatch,
        select: ([ChangeStop]) -> ChangeStop?,
    ) async {
        guard !Task.isCancelled else { return }
        if readsDocument(file.id) {
            // The document may still be loading. Resolve the section only
            // if this jump still owns the viewport when the page arrives.
            openDocument(file.id, target: .fraction(fraction))
            return
        }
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
                let prepared = await prepare(loaded)
                guard stillHere() else { return }
                display(loaded, prepared: prepared)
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

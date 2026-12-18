import Foundation
import MrReviewAPI

/// Compare the two complete file lists without fetching any patches. Git file
/// handles include the comparison ID, so even a rebase replaces every handle.
struct PullVersionChanges: Equatable, Sendable {
    struct File: Equatable, Sendable {
        let path: String
        let previousID: PullFile.ID?
    }

    let files: [File]

    init(from previous: PullDiff, to current: PullDiff) {
        let matches = Self.matches(in: previous, for: current)
        var changes = [File]()
        for file in current.files {
            let before = matches[file.id]
            if let before, file.samePatch(as: before) {
                continue
            }
            changes.append(File(path: file.path, previousID: before?.id))
        }
        let retained = Set(matches.values.map(\.id))
        for file in previous.files where !retained.contains(file.id) {
            changes.append(File(path: file.path, previousID: file.id))
        }
        files = changes
    }

    /// Use the same original path as review progress. Copies have their own
    /// identity, even when the source also changed. After a rebase Git may
    /// report a rename as a plain edit, so try the destination for leftovers.
    /// Display names can collide even for distinct, valid UTF-8 paths.
    fileprivate static func matches(
        in source: PullDiff,
        for destination: PullDiff,
    ) -> [PullFile.ID: PullFile] {
        var result = [PullFile.ID: PullFile]()
        var used = Set<PullFile.ID>()
        func pair(by path: (PullFile) -> Data?) {
            let candidates = Dictionary(
                grouping: source.files.filter { !used.contains($0.id) },
                by: path,
            )
            let requests = Dictionary(
                grouping: destination.files.filter { result[$0.id] == nil },
                by: path,
            )
            for (key, files) in requests {
                guard key != nil, files.count == 1, let found = candidates[key],
                      found.count == 1 else { continue }
                result[files[0].id] = found[0]
                used.insert(found[0].id)
            }
        }
        pair { ($0.status == "C" ? $0.new : $0.old ?? $0.new)?.rawPath }
        pair { ($0.new ?? $0.old)?.rawPath }
        return result
    }
}

extension PullFile {
    fileprivate func samePatch(as previous: PullFile) -> Bool {
        status == previous.status && old == previous.old && new == previous.new
    }
}

extension PullReader {
    func continueReading(from previous: PullReader) {
        guard review.repository == previous.review.repository,
              review.metadata.summary.id == previous.review.metadata.summary.id else { return }
        if previous.topFile == "", map.hasDescription,
           review.metadata.body == previous.review.metadata.body
        {
            restore(.init(file: ""), descriptionFraction: previous.fraction)
            return
        }

        // readingDestination handles paired lines and excludes folded rows.
        // Never carry a line through a changed patch, even if the number exists.
        let location = previous.readingDestination
        guard let id = location.fileID, let before = previous.section(id)?.file,
              let file = PullVersionChanges.matches(in: review.diff, for: previous.review.diff)[id]
        else { return }
        guard file.samePatch(as: before), let side = location.side,
              let lines = location.lines
        else {
            go(destination(file.id), remember: false)
            return
        }
        present(previous[modeFor: id], file: file.id)
        if readsDocument(file.id), side == section(file.id)?.documentSide,
           let block = previous.top?.blockID
        {
            // A paragraph and its figure can share a source line. The exact
            // block ID is stable when the path and both blobs are unchanged.
            go(destination(file.id), remember: false)
            documentJump = .init(
                file: file.id,
                target: .fragment(block),
                navigation: navigationID,
            )
        } else {
            go(destination(file.id, side: side, lines: lines), remember: false)
        }
    }
}

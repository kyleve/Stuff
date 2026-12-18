import MrReviewAPI
import Observation

/// A thread refresh can change marks in one file while the reviewer reads
/// another. Each file keeps its own observable list through those updates.
@MainActor @Observable
final class CodeMarkIndex {
    @Observable fileprivate final class FileMarks {
        var values: [CodeMark] = []
        var positions = [PullPosition: [CodeMark]]()
    }

    /// The collection can recycle cells when scrolling or changing layouts.
    /// Remember manual disclosures only for the lifetime of this comparison.
    private var disclosures = [String: Bool]()

    func expanded(_ thread: CodeThread) -> Bool {
        disclosures[thread.id] ?? !thread.resolved
    }

    func toggle(_ thread: CodeThread) {
        disclosures[thread.id] = !expanded(thread)
    }

    private let files: [String: FileMarks]
    private var populated = Set<String>()

    init(files: [PullFile]) {
        self.files = Dictionary(uniqueKeysWithValues: files.map { ($0.id, FileMarks()) })
    }

    subscript(file: String) -> [CodeMark]? {
        files[file]?.values
    }

    subscript(header file: String) -> [CodeMark] {
        files[file]?.positions[PullPosition(file: file)] ?? []
    }

    func onLine(_ row: PullRow) -> [CodeMark] {
        guard let positions = files[row.file]?.positions, !positions.isEmpty else { return [] }
        return row.sourceIDs.flatMap { positions[$0] ?? [] }
    }

    func replace(with latest: [String: [CodeMark]]) {
        let next = Set(latest.keys)
        for id in populated.union(next) {
            let values = latest[id] ?? []
            if let file = files[id], file.values != values {
                file.values = values
                // Most lines have no comments. Look up at most two source
                // positions per line, even on a heavily discussed file.
                var positions = [PullPosition: [CodeMark]]()
                for mark in values {
                    if let position = mark.position {
                        positions[position, default: []].append(mark)
                    }
                }
                file.positions = positions
            }
        }
        populated = next
    }
}

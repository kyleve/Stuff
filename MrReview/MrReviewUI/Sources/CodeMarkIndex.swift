import MrReviewAPI
import Observation

/// A thread refresh can change marks in one file while the reviewer reads
/// another. Each file keeps its own observable list through those updates.
@MainActor
final class CodeMarkIndex {
    @Observable fileprivate final class FileMarks {
        var values: [CodeMark] = []
    }

    private let files: [String: FileMarks]
    private var populated = Set<String>()

    init(files: [PullFile]) {
        self.files = Dictionary(uniqueKeysWithValues: files.map { ($0.id, FileMarks()) })
    }

    subscript(file: String) -> [CodeMark]? {
        files[file]?.values
    }

    func replace(with latest: [String: [CodeMark]]) {
        let next = Set(latest.keys)
        for id in populated.union(next) {
            let values = latest[id] ?? []
            if let file = files[id], file.values != values {
                file.values = values
            }
        }
        populated = next
    }
}

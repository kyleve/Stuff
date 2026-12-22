import Foundation

/// Reconstruct an immutable Git tree with exactly the reader's discovery rules.
/// In particular, another numbered page belongs to the review even if the
/// overview never links to it. Unrelated files do not enter the content map.
public struct ReviewPlanMap: Sendable {
    public let files: [String: String]
    private let digest: String
    private let issues: [String]

    public init(paths: Set<String>, load: (String, Int) throws -> Data) throws {
        let snapshot = try SeriesMap.read(paths: paths, load: load)
        files = snapshot.inputs.mapValues(Identity.digest)
        digest = snapshot.content.digest
        issues = snapshot.content.issues
    }

    public func requireMatch(_ current: ReviewScope) throws {
        let expected = current.files.filter { !$0.key.hasPrefix("review/") }
        // Swift equality folds Unicode spellings that can name separate Git paths.
        let exactPaths = files.keys.sorted().elementsEqual(expected.keys.sorted()) {
            $0.utf8.elementsEqual($1.utf8)
        }
        guard issues.isEmpty, digest == current.draft.digest, exactPaths, files == expected else {
            throw DocumentError
                .invalid(
                    "The staged plan differs from the reviewed pages or figures. Check additions, edits and deletions.",
                )
        }
    }
}

extension PlanLibrary {
    /// Merely unlinking a figure does not authorize deleting a file the owner
    /// still has. Only a missing path from the previously mapped plan qualifies.
    public func deletedInputs(
        series: String,
        published: [String: String],
        current: ReviewScope,
    ) throws -> [String: String] {
        let root = try directory(series: series)
        return try published.filter { path, _ in
            guard current.files[path] == nil else { return false }
            var directory = root
            let parts = try FileTree.components(path)
            for (index, name) in parts.enumerated() {
                guard try directory.exists(name, directory: false) else { return true }
                if index + 1 < parts.count {
                    directory = try directory.directory(name)
                }
            }
            return false
        }
    }
}

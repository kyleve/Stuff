import Foundation
import MrReviewAPI
import MrReviewDocuments

extension ReviewTree {
    func previewBatch(library: PlanLibrary, requestIDs: [String]?) throws -> ReviewBatch {
        // --revs-only succeeds with no result in a new checkout before its
        // first commit. Such a preview cannot authorize deleting any old input.
        let head = try git("rev-parse", "--revs-only", "HEAD")
        let commit = String(decoding: head, as: UTF8.self).trimmingCharacters(in: .newlines)
        let published = try commit.isEmpty ? [:] : planMap(tree: commit)?.files ?? [:]
        let batch = try library.previewBatch(
            series: series,
            requestIDs: requestIDs,
            publishedInputs: published,
            publishedHead: commit.isEmpty ? nil : commit,
        )
        guard try git("rev-parse", "--revs-only", "HEAD") == head else {
            throw HostProblem("The branch advanced during preview. Review again.")
        }
        return batch
    }

    func paths(tree: String) throws -> Set<String> {
        let prefix = "Plans/\(series)/"
        let names = try git("ls-tree", "-rz", "--name-only", tree, "--", ":(literal)" + prefix)
        var paths: Set<String> = []
        for bytes in names.split(separator: 0) {
            guard let path = String(bytes: bytes, encoding: .utf8),
                  path.utf8.starts(with: prefix.utf8),
                  paths.insert(String(path.dropFirst(prefix.count))).inserted
            else {
                throw HostProblem("Invalid or ambiguous plan path.")
            }
        }
        return paths
    }

    func planMap(tree: String) throws -> ReviewPlanMap? {
        let paths = try paths(tree: tree)
        guard paths.contains("README.md") else { return nil }
        return try ReviewPlanMap(paths: paths) { path, limit in
            let data = try blob("Plans/\(series)/" + path, tree: tree)
            guard data.count <= limit else { throw HostProblem("Oversized plan input at \(path).") }
            return data
        }
    }

    func preserveReviewHistory(head: String, proposed: String) throws {
        // Matching Git entries already prove identical bytes. Read only
        // changed or removed records that had a published predecessor.
        let prefix = "Plans/\(series)/review/"
        let changed = try git(
            "diff-tree",
            "-r",
            "-z",
            "--no-commit-id",
            "--no-renames",
            "--no-ext-diff",
            "--no-textconv",
            "--name-only",
            "--diff-filter=a",
            head,
            proposed,
            "--",
            ":(literal)" + prefix,
        )
        for bytes in changed.split(separator: 0) {
            guard let fullPath = String(bytes: bytes, encoding: .utf8),
                  fullPath.utf8.starts(with: prefix.utf8)
            else { throw HostProblem("Invalid published review path.") }
            let path = String(fullPath.dropFirst(prefix.count))
            let previous = try blob(fullPath, tree: head)
            let next = try blob(fullPath, tree: proposed)
            let appendable = path.hasPrefix("threads/") || path.hasPrefix("guidance/")
            guard appendable ? next.starts(with: previous) : next == previous else {
                throw HostProblem(
                    "The staged tree rewrites published history in \(path). Reconcile it first.",
                )
            }
        }
    }
}

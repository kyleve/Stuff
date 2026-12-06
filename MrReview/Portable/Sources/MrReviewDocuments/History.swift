import Foundation
import MrReviewAPI
import Synchronization

final class HistoryCache: Sendable {
    let verified = Mutex<[String: ArchiveProof]>([:])
}

extension PlanLibrary {
    public func history(series: String) throws -> [ReviewRevision] {
        try Archive(series: directory(series: series), name: series)
            .loadAll(requireSingleTip: false)
    }

    public func check(series: String) throws -> [ReviewRevision] {
        try Archive(series: directory(series: series), name: series).loadAll(requireSingleTip: true)
    }

    public func historyDigest(series: String) throws -> String? {
        let archive = try Archive(series: directory(series: series), name: series)
        if let previous = historyCache.verified.withLock({ $0[series] }),
           try archive.matches(previous)
        {
            return previous.digest
        }
        let proof = try archive.proof()
        historyCache.verified.withLock { $0[series] = proof }
        return proof?.digest
    }

    public func read(series: String, revision: String) throws -> SeriesSnapshot {
        try Archive(series: directory(series: series), name: series).read(revision)
    }

    public func archivedPath(series: String, revision: String, path: String) throws -> String {
        let archive = try Archive(series: directory(series: series), name: series)
        _ = try archive.read(revision)
        guard let input = try archive.entry(revision).inputs.first(where: { $0.path == path }),
              let owner = archive.names[input.owner]
        else {
            throw DocumentError.invalid("Missing archived path \(path).")
        }
        return "review/versions/\(owner)/\(input.file)"
    }

    /// Validate an exported tree independently of ignore rules, the checkout
    /// index and draft contents. A missing overview must not bypass validation.
    public static func checkAll(root: URL) throws -> Int {
        let tree = try FileTree(root: root)
        guard try tree.exists("Plans", directory: false) else { return 0 }
        let plans = try tree.directory("Plans")
        var count = 0
        for name in try plans.children() {
            if try plans.isRegular(name) {
                continue
            }
            let series = try plans.directory(name)
            guard try Archive.versions(in: series) != nil else { continue }
            guard Checkout.isSeries(name), try series.isRegular("README.md") else {
                throw DocumentError
                    .invalid("Invalid adopted series or missing overview: Plans/\(name)")
            }
            do {
                let revisions = try Archive(series: series, name: name)
                    .loadAll(requireSingleTip: true)
                guard !revisions.isEmpty
                else { throw DocumentError.invalid("Empty version archive.") }
                count += revisions.count
            } catch {
                throw DocumentError.invalid("Plans/\(name): \(error.localizedDescription)")
            }
        }
        return count
    }
}

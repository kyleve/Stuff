import Foundation
import MrReviewAPI
import Synchronization

/// Only independently verified entries are visible. With an issue, callers
/// can open explicit IDs but cannot infer that any entry is the latest.
public struct ValidatedHistory: Sendable {
    public let revisions: [ReviewRevision]
    public let digest: String?
    public let issue: String?
}

final class HistoryCache: Sendable {
    let verified = Mutex<[String: ArchiveProof]>([:])
}

extension PlanLibrary {
    public func history(series: String) throws -> [ReviewRevision] {
        let transaction = try DiscussionTransaction(library: self, series: series)
        defer { withExtendedLifetime(transaction) {} }
        return try Archive(series: transaction.root, name: series)
            .loadAll(requireSingleTip: false)
    }

    public func check(series: String) throws -> [ReviewRevision] {
        let transaction = try DiscussionTransaction(library: self, series: series)
        defer { withExtendedLifetime(transaction) {} }
        try DiscussionIndex(root: transaction.root, series: series).requireValid()
        return try Archive(series: transaction.root, name: series).loadAll(requireSingleTip: true)
    }

    public func historyDigest(series: String) throws -> String? {
        let history = try reviewHistory(series: series)
        if let issue = history.issue {
            throw DocumentError.invalid(issue)
        }
        return history.digest
    }

    public func reviewHistory(series: String) throws -> ValidatedHistory {
        let transaction = try DiscussionTransaction(library: self, series: series)
        defer { withExtendedLifetime(transaction) {} }
        let archive = try Archive(series: transaction.root, name: series)
        if let previous = historyCache.verified.withLock({ $0[series] }),
           archive.matches(previous)
        {
            return previous.history
        }
        let history = try archive.reviewHistory()
        // A damaged sibling can be repaired without changing the surviving
        // entries. Always rediscover it on the next poll.
        let proof = try archive.proof(for: history)
        historyCache.verified.withLock { $0[series] = proof }
        return history
    }

    public func read(series: String, revision: String) throws -> SeriesSnapshot {
        let transaction = try DiscussionTransaction(library: self, series: series)
        defer { withExtendedLifetime(transaction) {} }
        return try Archive(series: transaction.root, name: series).read(revision)
    }

    public func archivedPath(series: String, revision: String, path: String) throws -> String {
        let transaction = try DiscussionTransaction(library: self, series: series)
        defer { withExtendedLifetime(transaction) {} }
        let archive = try Archive(series: transaction.root, name: series)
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
            let versions = try Archive.versions(in: series)
            let discussion = try DiscussionIndex(root: series, series: name)
            try discussion.requireValid()
            let checks = try ClearanceClaim.checkHistory(root: series, series: name)
            guard checks || versions != nil || !discussion.files.isEmpty || !discussion
                .unreferencedEvidence
                .isEmpty else { continue }
            guard Checkout.isSeries(name), try series.isRegular("README.md") else {
                throw DocumentError
                    .invalid("Invalid adopted series or missing overview: Plans/\(name)")
            }
            do {
                let revisions = try Archive(series: series, name: name)
                    .loadAll(requireSingleTip: true)
                guard versions == nil || !revisions.isEmpty
                else { throw DocumentError.invalid("Empty version archive.") }
                count += revisions.count
            } catch {
                throw DocumentError.invalid("Plans/\(name): \(error.localizedDescription)")
            }
        }
        return count
    }
}

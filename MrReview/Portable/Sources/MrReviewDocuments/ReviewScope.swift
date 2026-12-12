import Foundation
import MrReviewAPI

/// A local view taken while holding the checkout's series lock. Only registration
/// is machine-specific. Everything in the fingerprint can be reproduced from an
/// exported tree. A check record is deliberately outside its own fingerprint.
public struct ReviewScope: Codable, Sendable {
    public let series: String
    public let registration: String
    public let draft: ReviewContent
    public let historyDigest: String?
    public let revisions: [String]
    public let discussion: ReviewDiscussion
    public let fingerprint: String
    public let files: [String: String]
    public let latestEvents: [String: String]

    init(series: String, registration: String, root: FileTree, snapshot: SeriesSnapshot) throws {
        _ = try ClearanceClaim.checkHistory(root: root, series: series)
        let index = try DiscussionIndex(root: root, series: series)
        try index.requireValid()
        let archive = try Archive(series: root, name: series)
        revisions = try archive.loadAll(requireSingleTip: true).map(\.id)
        historyDigest = try archive.reviewHistory().digest
        self.series = series
        self.registration = registration
        draft = snapshot.content
        discussion = index.discussion(in: snapshot.content, revision: nil, earlier: nil)
        latestEvents = Dictionary(uniqueKeysWithValues: index.sortedFiles.compactMap { file in
            file.record.events.last.map { (file.record.id, $0.id) }
        })
        var hashes = snapshot.inputs.mapValues(Identity.digest)
        for file in index.sortedFiles {
            hashes[file.record.path] = Identity.digest(file.bytes)
        }
        for digest in index.evidence {
            hashes["review/evidence/\(digest).source"] = digest
        }
        for (id, item) in archive.entries {
            guard let name = archive.names[id], let checksum = archive.checksums[id] else {
                throw DiscussionError.damaged("Incomplete named history.")
            }
            let folder = "review/versions/\(name)/"
            hashes[folder + RevisionEntry.inventory] = checksum
            hashes[folder + RevisionEntry.log] = item.logDigest
            for input in item.inputs
                where input.owner == id
            {
                hashes[folder + input.file] = input.digest
            }
        }
        files = hashes
        fingerprint = Identity.key(["mr-review-check-1", series, snapshot.content.digest] +
            hashes.keys.sorted().flatMap { [$0, hashes[$0] ?? ""] })
    }
}

extension DiscussionIndex {
    func discussion(
        in content: ReviewContent,
        revision: String?,
        earlier: [GuidanceNote]?,
    ) -> ReviewDiscussion {
        let records = sortedFiles.map(\.record)
        return ReviewDiscussion(
            threads: records.compactMap { $0.thread(in: content, revision: revision) },
            guidance: records.compactMap { $0.note(in: content, revision: revision) },
            earlierGuidance: earlier,
            issues: issues,
            digest: digest(notes: false),
            unreferencedEvidence: unreferencedEvidence.sorted(),
            guidanceDigest: digest(notes: true),
        )
    }
}

extension PlanLibrary {
    func scope(series: String, transaction: DiscussionTransaction) throws -> ReviewScope {
        let snapshot = try readLocked(series: series)
        let scope = try ReviewScope(
            series: series,
            registration: transaction.registration,
            root: transaction.root,
            snapshot: snapshot,
        )
        try transaction.verify()
        return scope
    }

    public func withReviewScope<Result>(
        series: String,
        _ body: (ReviewScope) throws -> Result,
    ) throws -> Result {
        let transaction = try DiscussionTransaction(library: self, series: series)
        defer { withExtendedLifetime(transaction) {} }
        let current = try scope(series: series, transaction: transaction)
        let result = try body(current)
        // A long check can overlap Git or an editor that ignores our lock.
        guard try scope(series: series, transaction: transaction).fingerprint == current
            .fingerprint
        else {
            throw DiscussionError.conflict("The checkout changed during review. Repeat the check.")
        }
        return result
    }
}

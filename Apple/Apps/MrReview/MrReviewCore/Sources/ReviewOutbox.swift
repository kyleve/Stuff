import Foundation
import MrReviewAPI
import SwiftData

/// The Mac owns the shared draft tips. Overlay unsynced operations so a
/// response that was already in flight cannot erase a newer local edit.
public struct ReviewOutbox: Sendable {
    public init() {}

    public struct PendingSend: Identifiable, Sendable {
        public var id: DiscussionMutation.ID {
            mutation.id
        }

        public let mutation: DiscussionMutation
        let draft: ReviewDraft?
        public fileprivate(set) var refusal: String?

        public var hasDraft: Bool {
            draft != nil
        }
    }

    public struct Acknowledgement: Sendable {
        // A different device may have sent this draft first. Its event ID
        // need not match this device's operation.
        public let operationID: DiscussionMutation.ID
        public let receipt: DiscussionReceipt
    }

    var sequence = 0
    var remote: [ReviewDraft] = []
    var changes: [ReviewDraftChange] = []
    var fetchedDigest: String?
    var lastCheck: ReviewClearance?
    public private(set) var sends: [PendingSend] = []
    public private(set) var recentReceipts: [Acknowledgement] = []
    public internal(set) var syncIssue: String?

    /// Take one bounded snapshot before suspending. A refused action can be
    /// withdrawn during another send. Its disappearing refusal isn't a retry.
    var readyToSend: [DiscussionMutation] {
        sends.compactMap { $0.refusal == nil ? $0.mutation : nil }
    }

    public func receipt(for operationID: DiscussionMutation.ID) -> DiscussionReceipt? {
        recentReceipts.first { $0.operationID == operationID }?.receipt
    }

    public var localVersionIDs: Set<String> {
        Set(changes.compactMap {
            guard case let .save(draft) = $0 else { return nil }
            return draft.versionID
        })
    }

    public var drafts: [ReviewDraft] {
        var result = remote
        for change in changes {
            switch change {
                case let .save(draft):
                    result.removeAll { previous in
                        guard previous.draftID == draft.draftID else { return false }
                        return previous.versionID == draft.parentVersionID || previous
                            .versionID == draft.versionID
                    }
                    result.append(draft)
                case let .remove(id, version):
                    result.removeAll { $0.draftID == id && $0.versionID == version }
            }
        }
        return result
    }

    mutating func acknowledge(
        _ change: ReviewDraftChange,
        tips: [ReviewDraft],
        refused: Set<ReviewDraftChange>,
    ) throws {
        guard let index = changes.firstIndex(of: change) else { throw ReviewClientError.changed }
        changes.remove(at: index)
        switch change {
            case let .save(draft):
                // A shorter edit can succeed even though the Mac refused its
                // parent. Retire that chain only after the child is durable.
                var parent = draft.parentVersionID
                for previous in (0 ..< index).reversed() {
                    guard case let .save(value) = changes[previous],
                          value.draftID == draft.draftID, value.versionID == parent,
                          refused.contains(changes[previous]) else { continue }
                    changes.remove(at: previous)
                    parent = value.parentVersionID
                }
                // The Mac doesn't know the ancestry of a refused save. Queue
                // removal of its shared predecessor if it is still a tip.
                if parent != draft.parentVersionID, let parent,
                   tips.contains(where: { $0.draftID == draft.draftID && $0.versionID == parent })
                {
                    changes.append(.remove(draftID: draft.draftID, versionID: parent))
                }
            case let .remove(draft, version):
                changes.removeAll {
                    guard case let .save(value) = $0 else { return false }
                    return value.draftID == draft && value.versionID == version
                }
        }
        remote = tips
        fetchedDigest = nil
        syncIssue = nil
    }

    mutating func enqueue(_ mutation: DiscussionMutation, draft: ReviewDraft?) throws {
        guard receipt(for: mutation.id) == nil else { return }
        if let existing = sends.first(where: { $0.mutation.id == mutation.id }) {
            guard existing.mutation == mutation,
                  existing.draft == draft else { throw ReviewClientError.changed }
            return
        }
        sends.append(PendingSend(mutation: mutation, draft: draft, refusal: nil))
    }

    mutating func refuse(_ mutation: DiscussionMutation, because error: DiscussionError) throws {
        let index = try queuedIndex(for: mutation)
        sends[index].refusal = error.localizedDescription
    }

    private func queuedIndex(for mutation: DiscussionMutation) throws -> Int {
        guard let index = sends.firstIndex(where: { $0.mutation == mutation }),
              sends[index].refusal == nil else { throw ReviewClientError.changed }
        return index
    }

    private func refusedIndex(for id: DiscussionMutation.ID) throws -> Int {
        guard let index = sends.firstIndex(where: { $0.mutation.id == id }),
              sends[index].refusal != nil else { throw ReviewClientError.changed }
        return index
    }

    mutating func retry(_ id: DiscussionMutation.ID) throws {
        let index = try refusedIndex(for: id)
        sends[index].refusal = nil
    }

    mutating func returnToDrafts(_ id: DiscussionMutation.ID) throws {
        let index = try refusedIndex(for: id)
        // Another device may already have replaced the original tip. Keep the
        // refused text as a sibling before deleting its last pending copy.
        if let original = sends.remove(at: index).draft, !drafts.contains(original) {
            changes.append(.save(ReviewDraft(
                draftID: original.draftID,
                versionID: UUID().uuidString.lowercased(),
                parentVersionID: original.versionID,
                payload: original.payload,
                destination: original.destination,
            )))
        }
    }

    mutating func delivered(_ mutation: DiscussionMutation, receipt: DiscussionReceipt) throws {
        let index = try queuedIndex(for: mutation)
        let sent = sends.remove(at: index)
        // Persist the receipt and the exact draft removal together. A crash
        // before this save resends the same operation, including its version.
        if let draft = sent.draft {
            changes.append(.remove(draftID: draft.draftID, versionID: draft.versionID))
        }
        recentReceipts.insert(.init(operationID: mutation.id, receipt: receipt), at: 0)
        if recentReceipts.count > Self.receiptLimit {
            recentReceipts.removeLast()
        }
    }

    private static let receiptLimit = 100
}

/// Format 3 stores refusals and receipt order separately from their operations.
/// Encode one value in that existing shape so installed clients can reopen it.
/// Keep those parallel collections confined to the storage boundary.
extension ReviewOutbox: Codable {
    private struct Record: Codable {
        struct Send: Codable {
            let mutation: DiscussionMutation
            let draft: ReviewDraft?
        }

        let sequence: Int
        let remote: [ReviewDraft]
        let changes: [ReviewDraftChange]
        let sends: [Send]
        let acknowledged: [String]
        let fetchedDigest: String?
        let lastCheck: ReviewClearance?
        let receipts: [String: DiscussionReceipt]
        let problems: [String: String]
        let syncIssue: String?
    }

    public init(from decoder: any Decoder) throws {
        let stored = try Record(from: decoder)
        let waiting = Set(stored.sends.map(\.mutation.id))
        let saved = Set(stored.acknowledged)
        guard waiting.count == stored.sends.count, waiting.isDisjoint(with: saved),
              saved.count <= Self.receiptLimit, saved.count == stored.acknowledged.count,
              saved == Set(stored.receipts.keys)
        else { throw ReviewClientError.storageFormat }

        self.init()
        sequence = stored.sequence
        remote = stored.remote
        changes = stored.changes
        fetchedDigest = stored.fetchedDigest
        lastCheck = stored.lastCheck
        syncIssue = stored.syncIssue
        // Older builds could leave a refusal after the operation was withdrawn.
        // Only an existing send can be retried or returned to drafts.
        sends = stored.sends.map {
            PendingSend(
                mutation: $0.mutation,
                draft: $0.draft,
                refusal: stored.problems[$0.mutation.id],
            )
        }
        recentReceipts = try stored.acknowledged.reversed().map { operationID in
            guard let receipt = stored.receipts[operationID]
            else { throw ReviewClientError.storageFormat }
            return Acknowledgement(operationID: operationID, receipt: receipt)
        }
    }

    public func encode(to encoder: any Encoder) throws {
        let record = Record(
            sequence: sequence,
            remote: remote,
            changes: changes,
            sends: sends.map { Record.Send(mutation: $0.mutation, draft: $0.draft) },
            acknowledged: recentReceipts.reversed().map(\.operationID),
            fetchedDigest: fetchedDigest,
            lastCheck: lastCheck,
            receipts: Dictionary(uniqueKeysWithValues: recentReceipts.map { (
                $0.operationID,
                $0.receipt,
            ) }),
            problems: sends.reduce(into: [:]) { $0[$1.mutation.id] = $1.refusal },
            syncIssue: syncIssue,
        )
        try record.encode(to: encoder)
    }
}

@Model
final class PrivateQueue {
    var scope: String
    var reviewID: String
    @Attribute(.externalStorage) var bytes: Data

    init(scope: String, reviewID: String, bytes: Data) {
        self.scope = scope
        self.reviewID = reviewID
        self.bytes = bytes
    }
}

@Model
final class CachedDiscussion: DownloadedRow {
    var lastRead: Date?
    var scope: String
    var reviewID: String
    var revision: String?
    var saved: Date
    var byteCount: Int
    @Attribute(.externalStorage) var bytes: Data

    init(scope: String, reviewID: String, revision: String?, bytes: Data) {
        self.scope = scope
        self.reviewID = reviewID
        self.revision = revision
        saved = .now
        byteCount = bytes.count
        self.bytes = bytes
    }
}

extension DeviceStore {
    func queues(scope: String) throws -> [String: ReviewOutbox] {
        let ids = try Set(load(scope: scope).reviews.map(\.id))
        var result: [String: ReviewOutbox] = [:]
        for row in try modelContext.fetch(FetchDescriptor<PrivateQueue>())
            where row.scope == scope && ids.contains(row.reviewID)
        {
            result[row.reviewID] = try JSONDecoder().decode(ReviewOutbox.self, from: row.bytes)
        }
        return result
    }

    /// All windows and network completions apply changes to the latest saved
    /// value inside this actor. Never replace a queue with a view's old copy.
    func edit(
        scope: String,
        review: String,
        change: @Sendable (inout ReviewOutbox) throws -> Void,
    ) throws -> ReviewOutbox {
        guard try load(scope: scope).reviews.contains(where: { $0.id == review })
        else { throw ReviewClientError.superseded }
        let row = try modelContext.fetch(FetchDescriptor<PrivateQueue>(predicate: #Predicate {
            $0.scope == scope && $0.reviewID == review
        })).first
        var value = try row
            .map { try JSONDecoder().decode(ReviewOutbox.self, from: $0.bytes) } ?? ReviewOutbox()
        try change(&value)
        value.sequence += 1
        let bytes = try JSONEncoder().encode(value)
        try transaction(scope: scope) {
            if let row {
                row.bytes = bytes
            } else {
                modelContext.insert(PrivateQueue(scope: scope, reviewID: review, bytes: bytes))
            }
        }
        return value
    }

    func beginDiscussion(_ key: DiscussionKey) {
        discussionReads[key, default: DiscussionReads()].active += 1
    }

    func finishDiscussion(_ key: DiscussionKey) {
        discussionReads[key]?.active -= 1
        if discussionReads[key]?.active == 0 {
            discussionReads[key] = nil
        }
    }

    func accepts(_ order: DiscussionOrder?, for key: DiscussionKey) -> Bool {
        guard let latest = discussionReads[key]?.latest else { return true }
        guard let order else { return false }
        return order > latest
    }

    func cachedDiscussion(
        scope: String,
        review: String,
        revision: String?,
    ) throws -> ReviewDiscussion? {
        try checkAccess(scope: scope, review: review)
        let rows = try modelContext.fetch(FetchDescriptor<CachedDiscussion>(predicate: #Predicate {
            $0.scope == scope && $0.reviewID == review
        }))
        guard let row = rows.first(where: { $0.revision == revision }) else { return nil }
        let value = try JSONDecoder().decode(ReviewDiscussion.self, from: row.bytes)
        try accessed(row)
        return value
    }

    func cache(
        _ discussion: ReviewDiscussion,
        scope: String,
        review: String,
        revision: String?,
    ) throws -> ReviewDiscussion {
        try checkAccess(scope: scope, review: review)
        let key = DiscussionKey.plan(scope, review, revision)
        guard accepts(discussion.captureOrder, for: key) else {
            guard let saved = try cachedDiscussion(scope: scope, review: review, revision: revision)
            else { throw ReviewClientError.superseded }
            return saved
        }
        let bytes = try JSONEncoder().encode(discussion)
        try transaction(scope: scope) {
            for row in try modelContext
                .fetch(FetchDescriptor<CachedDiscussion>(predicate: #Predicate {
                    $0.scope == scope && $0.reviewID == review
                })) where row.revision == revision
            {
                modelContext.delete(row)
            }
            modelContext.insert(CachedDiscussion(
                scope: scope,
                reviewID: review,
                revision: revision,
                bytes: bytes,
            ))
            try trim()
        }
        discussionReads[key]?.latest = discussion.captureOrder
        return discussion
    }
}

/// Only overlapping callbacks can arrive out of order. Forget the comparison
/// once all of them finish, including cancellation or a failed cache write.
enum DiscussionKey: Hashable, Sendable {
    case plan(String, String, String?)
    case code(String, UUID, Int)
}

struct DiscussionReads {
    var active = 0
    var latest: DiscussionOrder?
}

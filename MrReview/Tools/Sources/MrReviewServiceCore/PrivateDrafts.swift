import Foundation
import MrReviewAPI

/// Keep only the active versions' text. A late retry must not restore a sent
/// draft, and a sibling can arrive long after its parent has been removed.
struct PrivateDrafts: Codable, Equatable {
    private struct Version: Codable, Equatable {
        let draftID: String
        var parent: String?
        var payloadDigest: String?
        var retired = false
    }

    private var versions: [String: Version] = [:]
    private var active: [String: ReviewDraft] = [:]

    var drafts: [ReviewDraft] {
        active.values.sorted { $0.versionID < $1.versionID }
    }

    private(set) var fingerprint: String?

    mutating func apply(_ change: ReviewDraftChange) throws {
        // Validate and size the complete result before installing any part.
        var next = self
        switch change {
            case let .remove(draftID, versionID):
                try next.retire(draftID: draftID, versionID: versionID)
            case let .save(draft):
                try next.save(draft)
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let bytes = try encoder.encode(next.drafts)
        guard bytes.count <= 16 * 1024 * 1024 else {
            throw DiscussionError
                .invalid(
                    "Shared drafts exceed 16 MiB. Save a private copy before discarding any versions.",
                )
        }
        next.fingerprint = next.active.isEmpty ? nil : digest(bytes)
        self = next
    }

    private func version(draftID: String, versionID: String) throws -> Version {
        guard [draftID, versionID]
            .allSatisfy({ UUID(uuidString: $0)?.uuidString.lowercased() == $0 })
        else { throw DiscussionError.invalid("Use lowercase UUIDs for drafts and versions.") }
        if let existing = versions[versionID] {
            guard existing.draftID == draftID else {
                throw DiscussionError
                    .conflict("That version belongs to another draft. Keep your copy and refresh.")
            }
            return existing
        }
        return Version(draftID: draftID)
    }

    private mutating func retire(draftID: String, versionID: String) throws {
        var value = try version(draftID: draftID, versionID: versionID)
        value.retired = true
        versions[versionID] = value
        active[versionID] = nil
    }

    private mutating func save(_ draft: ReviewDraft) throws {
        guard draft.payload.count <= 1024 * 1024 else {
            throw DiscussionError.invalid("This draft exceeds 1 MiB. Shorten it before syncing.")
        }
        var value = try version(draftID: draft.draftID, versionID: draft.versionID)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let hash = try digest(encoder.encode(draft))
        if let saved = value.payloadDigest {
            guard hash == saved, draft.parentVersionID == value.parent else {
                throw DiscussionError
                    .conflict(
                        "That version already contains another edit. Keep your copy and refresh.",
                    )
            }
            return
        }
        // Offline devices can deliver a child before its parent. Reserve the
        // parent for this draft and reject any later attempt to form a cycle.
        if let parent = draft.parentVersionID {
            var ancestor: String? = parent
            // Only an ID already reserved by an earlier child can have
            // descendants. Fresh edits need not walk the entire history.
            let reserved = versions[draft.versionID] != nil
            while let id = ancestor {
                guard id != draft.versionID else {
                    throw DiscussionError.invalid("A draft cannot descend from itself.")
                }
                ancestor = reserved ? versions[id]?.parent : nil
            }
            try retire(draftID: draft.draftID, versionID: parent)
        }
        value.parent = draft.parentVersionID
        value.payloadDigest = hash
        versions[draft.versionID] = value
        if !value.retired {
            active[draft.versionID] = draft
        }
    }
}

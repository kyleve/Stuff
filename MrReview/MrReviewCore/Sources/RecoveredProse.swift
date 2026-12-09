import Foundation
import MrReviewAPI
import SwiftData

/// The device can lose access between keystrokes and a save. Preserve only
/// the owner's pending prose locally. Reusing a checkout path must never
/// replay that prose or restore a cached conversation.
@Model
final class RecoveredProse {
    var scope: String
    var id: UUID
    var text: String
    init(scope: String, text: String) {
        self.scope = scope; id = UUID(); self.text = text
    }
}

extension ReviewOutbox {
    var recoverable: [String] {
        var saved = [String]()
        func add(_ text: String?) {
            guard let text,!text.isEmpty,!saved.contains(text) else { return }
            saved.append(text)
        }
        func recover(_ draft: ReviewDraft) {
            if let fields = try? JSONSerialization
                .jsonObject(with: draft.payload) as? [String: Any]
            {
                // The composer stores its editable fields beside remote placement
                // metadata. Only take the author's text from that envelope.
                add(["title", "body", "reason"].compactMap { fields[$0] as? String }
                    .filter { !$0.isEmpty }.joined(separator: "\n"))
            } else {
                add(String(data: draft.payload, encoding: .utf8))
            }
        }
        for draft in drafts where localVersionIDs.contains(draft.versionID) {
            recover(draft)
        }
        for send in sends {
            if let draft = send.draft {
                recover(draft)
            }
            switch send.mutation.action {
                case let .post(_, body, _, _, _, _, _), let .reply(_, _, _, _, body), let .evidence(
                    _,
                    _,
                    body,
                    _,
                ): add(body)
                case let .guide(_, body, _, _, _, _, _, _, reason): add(body); add(reason)
                case let .reconcile(_, _, reason), let .adopt(_, _, reason), let .decline(
                    _,
                    _,
                    reason,
                ), let .withdraw(_, _, reason, _): add(reason)
                default: break
            }
        }
        return saved
    }
}

extension DeviceStore {
    func recovered(_ scope: String, discard: UUID? = nil) throws -> [UUID: String] {
        let rows = try modelContext
            .fetch(FetchDescriptor<RecoveredProse>(predicate: #Predicate { $0.scope == scope }))
        if let discard, let row = rows.first(where: { $0.id == discard }) {
            try transaction { modelContext.delete(row) }
        }
        return Dictionary(uniqueKeysWithValues: rows.filter { $0.id != discard }.map { (
            $0.id,
            $0.text,
        ) })
    }
}

extension ReviewSession {
    public func discardRecoveredText(_ id: UUID) async throws {
        guard let grant else { throw ReviewClientError.unavailable }
        let epoch = generation
        let remaining = try await store.recovered(grant.scope, discard: id)
        guard generation == epoch else { throw ReviewClientError.superseded }
        recoveredText = remaining
    }
}

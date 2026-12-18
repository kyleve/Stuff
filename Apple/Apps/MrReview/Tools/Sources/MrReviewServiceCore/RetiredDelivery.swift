import Foundation
import MrReviewAPI

extension Library {
    static func deliveryLane(_ source: EnabledRepository, _ number: Int) -> String {
        [source.viewerID, source.source.id, String(number)].joined(separator: "/")
    }

    func retiredHolds(_ source: EnabledRepository, _ number: Int) -> [CodeSubmission] {
        (state.code ?? [:]).values.flatMap(\.submissions).filter { item in
            let scope = item.preview.scope
            return item.holdsDrafts && scope.viewerID == source.viewerID && scope.repository
                .id == source.source.id &&
                scope.id.number == number && scope.repository.registration != source.source
                .registration
        }
    }

    /// Only the local owner may inspect the old operation. Recheck against
    /// GitHub using its original identity. Never move private drafts into the
    /// new registration or issue a mutation during recovery.
    func recoverCode(_ id: PullID, discarded: UUID?) async throws -> Data {
        let current = try await verifyPullAccess(id: id, token: nil)
        guard let source = state.pulls?.repositories[current.name.lowercased()]
        else { throw Access.stale }
        let lane = Self.deliveryLane(source, id.number)
        guard codeBusy[lane] == nil else { throw Access.stale }
        codeBusy[lane] = .inspect
        defer { codeBusy[lane] = nil }
        var results = [CodeSubmission]()
        for old in retiredHolds(source, id.number) {
            let original = EnabledRepository(
                source: old.preview.scope.repository,
                viewerID: source.viewerID,
            )
            let key = Self.codeKey(original.source, id.number)
            let updated = try await checkedDiscussion(current, id: id, token: nil) { client in
                var item = old
                if item.id != discarded, item.reviewID == nil, item.outstanding == nil {
                    item.stage = .discarded
                    item.issue = "No write was attempted before retirement. Inspect a fresh preview."
                    return item
                }
                // A rename preserves GitHub IDs. Querying the retired name or
                // expecting the old login could revoke a verified replacement.
                guard original.source.name == current.name,
                      original.source.account == current.account else { throw Access.stale }
                if item.id == discarded {
                    return try client.confirmDiscard(item, source: original)
                }
                try item.reconcile(client.read(original, number: id.number))
                return item
            }
            var record = codeJournal(key)
            guard let i = record.submissions.firstIndex(of: old) else { throw Access.stale }
            record.submissions[i] = updated
            record.consumePublished()
            try saveCode(key, record)
            results.append(updated)
        }
        return try JSONEncoder().encode(results)
    }
}

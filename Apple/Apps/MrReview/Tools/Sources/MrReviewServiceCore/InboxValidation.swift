import Foundation
import MrReviewAPI

extension Library {
    /// A fresh Home page may still use its short GitHub cache. A tap must
    /// confirm this exact reason before the app reveals any review details.
    func verifyAlert(_ id: String, token: String) async throws -> InboxRow {
        _ = try authorize(token)
        let original = try await lookupAlert(id, token: token)
        // A delivered reply can outlive the discussion cache. Use its old
        // identity only to find the PR that needs a synchronous check.
        let target: (PullID, UUID)? = switch original.target {
            case let .code(value): (value.id, value.registration)
            case let .pull(id, registration): (id, registration)
            case let .bookmark(bookmark):
                if case let .pull(pin) = bookmark.location {
                    (pin.id, pin.registration)
                } else {
                    nil
                }
            case .plan, .passage, .batch, .draft: nil
        }
        guard let target else {
            guard !original.stale else { throw Access.stale }
            return original
        }
        let source = try pullSource(id: target.0, token: token)
        guard source.registration == target.1 else { throw Access.stale }
        try await checkInbox(
            .init(source: source, number: target.0.number, membership: true),
            token: token,
        )
        guard state.inbox?.details[Self.codeKey(source, target.0.number)]?.failed == nil
        else { throw Access.stale }
        let current = try await lookupAlert(id, token: token)
        guard !current.stale, current.id == original.id,
              current.version == original.version else { throw Access.stale }
        if case let .pull(pin, _) = current.target {
            let detail = state.inbox?.details[Self.codeKey(source, pin.number)]
            guard let summary = detail?.summary,
                  state.inbox?.listings[source.registration]?.pulls.contains(summary) == true
            else { throw Access.stale }
        }
        return current
    }

    private func lookupAlert(_ id: String, token: String) async throws -> InboxRow {
        var cursor: String?
        repeat {
            // A plan alert may change while the repository catalog is loading.
            // Verify checkout bytes after that wait, just before projecting Home.
            let page = try await inbox(.read(after: cursor), token: token, refreshPlans: true)
            if let row = page.rows.first(where: { $0.alert?.id == id }) {
                guard row.alert?.fire.map({ $0 <= Date() }) ?? true else { throw Access.stale }
                return row
            }
            cursor = page.next
        } while cursor != nil
        throw Access.stale
    }
}

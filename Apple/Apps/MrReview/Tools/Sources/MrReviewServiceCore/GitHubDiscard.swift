import Foundation
import MrReviewAPI

extension GitHubDiscussion {
    /// Only call after the owner explicitly confirms that they discarded this
    /// exact pending review on GitHub. A missing page or a transient denial
    /// cannot release a frozen draft. No remote mutation happens here.
    func confirmDiscard(
        _ journal: CodeSubmission,
        source: EnabledRepository,
    ) throws -> CodeSubmission {
        guard journal.canConfirmDiscard, let reviewID = journal.reviewID else { throw Access.stale }
        let scope = journal.preview.scope
        let feedback = try read(source, number: scope.id.number)
        guard feedback.scope.repository == scope.repository,
              feedback.scope.viewerID == scope.viewerID,
              feedback.scope.pullNodeID == scope.pullNodeID, feedback.pending.isEmpty,
              !feedback.reviews.contains(where: { $0.id == reviewID }),
              !feedback.threads
                  .contains(where: { thread in
                      thread.messages.contains { $0.reviewID == reviewID }
                  })
        else { throw Access.stale }
        // A REST list omission alone is insufficient. GitHub returns an
        // explicit null for a missing node, sometimes with a NOT_FOUND error.
        let query = "query MissingReview($id:ID!) { viewer { id } node(id:$id) { id } }"
        let bytes = try graph(JSONSerialization.data(withJSONObject: [
            "query": query,
            "variables": ["id": reviewID],
        ]))
        try GitHubPulls.checkAccess(bytes, for: .read(source))
        guard let envelope = try JSONSerialization.jsonObject(with: bytes) as? [String: Any],
              let data = envelope["data"] as? [String: Any],
              let viewer = data["viewer"] as? [String: Any],
              let viewerID = viewer["id"] as? String, !viewerID.isEmpty else { throw Access.stale }
        guard viewerID == scope.viewerID else { throw GitHubPulls.AccountChanged() }
        guard data["node"] is NSNull else { throw Access.stale }
        if let errors = envelope["errors"] {
            guard let list = errors as? [[String: Any]], list.allSatisfy({
                $0["type"] as? String == "NOT_FOUND" && $0["path"] as? [String] == ["node"]
            }) else { throw Access.stale }
        }
        var result = journal
        result.stage = .discarded
        result.outstanding = nil
        result.issue = "The pending review was discarded on GitHub. Inspect a fresh preview to send any remaining drafts."
        return result
    }
}

import Foundation
import MrReviewAPI

struct RuleRead: Hashable, Sendable {
    let target: PullRead
    let preview: Bool
    let refresh: UUID
}

extension ReviewSession {
    public func pullRules(
        _ review: PullReview,
        fileID: String,
        preview: Bool = false,
    ) async throws -> PullRuleResult {
        let target = review.target(fileID)
        let epoch = generation
        let key = RuleRead(target: target, preview: preview, refresh: ruleRefresh)
        let result = try await ruleReads.value(key) {
            let data = try await self.pullBytes(
                .rules(target, preview: preview),
                registration: target.registration,
            )
            return try JSONDecoder().decode(PullRuleResult.self, from: data)
        }
        try validPull(target.registration, epoch: epoch)
        guard key.refresh == ruleRefresh else { throw ReviewClientError.superseded }
        guard result.tree == (preview ? review.diff.head : review.diff.base)
        else { throw ReviewClientError.changed }
        return result
    }

    public func setPullOverride(
        _ review: PullReview,
        fileID: String,
        level: PullCriticality?,
        version: UUID,
    ) async throws -> PullRuleResult {
        let target = review.target(fileID)
        let data = try await pullBytes(
            .override(target, level: level, version: version),
            registration: target.registration,
        )
        let result = try JSONDecoder().decode(PullRuleResult.self, from: data)
        guard result.tree == review.diff.base else { throw ReviewClientError.changed }
        ruleRefresh = UUID()
        return result
    }

    public func previewPullRules(_ review: PullReview) async throws -> PullRulePreview {
        let target = PullDestination(
            id: review.metadata.summary.id,
            registration: review.repository.registration,
            comparison: review.diff.id,
            fileID: nil,
            side: nil,
            lines: nil,
        )
        let data = try await pullBytes(.preview(target), registration: target.registration)
        return try JSONDecoder().decode(PullRulePreview.self, from: data)
    }
}

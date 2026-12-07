import Foundation
import MrReviewAPI

extension ReviewSession {
    public func answers(_ reviewID: String) async throws -> ImmediateAnswers {
        try await ownerRequest(reviewID) { try await $0.answers(reviewID: reviewID, retry: nil) }
    }

    public func retry(_ retry: ImmediateRetry, reviewID: String) async throws -> ImmediateAnswers {
        try await ownerRequest(reviewID) { try await $0.answers(reviewID: reviewID, retry: retry) }
    }

    public func previewBatch(_ reviewID: String, requestIDs: [String]) async throws -> ReviewBatch {
        try await ownerRequest(reviewID) { try await $0.previewBatch(
            reviewID: reviewID,
            requestIDs: requestIDs,
        ) }
    }

    public func clearance(_ reviewID: String) async throws -> ReviewClearance {
        let epoch = generation
        do {
            let result = try await ownerRequest(reviewID) {
                try await $0.clearance(reviewID: reviewID)
            }
            try check(epoch, reviewID)
            if outbox(reviewID).lastCheck != result {
                try await update(reviewID, schedulingPull: false) { $0.lastCheck = result }
            }
            try check(epoch, reviewID)
            return result
        } catch is URLError {
            try check(epoch, reviewID)
            let previous = outbox(reviewID).lastCheck
            let unknown = ClearanceResult(
                status: "unknown",
                unknowns: [
                    "Offline. Reconnect and check both review channels. Pending sends on this device may still be missing on the Mac.",
                ],
            )
            return ReviewClearance(
                checkedAt: previous?.checkedAt,
                scope: previous?.scope ?? "series",
                signOff: unknown,
                completion: unknown,
                publication: "Publication unverified",
                evidence: [],
            )
        }
    }

    private func ownerRequest<Value: Sendable>(
        _ id: String,
        operation: (any ReviewTransport) async throws -> Value,
    ) async throws -> Value {
        guard let grant,
              reviews.contains(where: { $0.id == id && $0.canWrite })
        else { throw ReviewClientError.unavailable }
        let epoch = generation
        do {
            let value = try await operation(grant.transport)
            try check(epoch, id)
            guard reviews.contains(where: { $0.id == id && $0.canWrite })
            else { throw ReviewClientError.superseded }
            return value
        } catch {
            try check(epoch, id)
            if (error as? ReviewClientError) == .rejected {
                await handle(error)
            }
            throw error
        }
    }
}

import Foundation
import MrReviewAPI
import MrReviewCore
import SwiftUI

extension FocusedValues {
    @Entry var reviewDecisions: ReviewDecisions?
}

struct ReviewDecisionCommand {
    let title: String
    let perform: @MainActor () -> Void
}

struct ReviewDecisions {
    let mark: ReviewDecisionCommand?
    let skip: ReviewDecisionCommand?
    let next: ReviewDecisionCommand?
    let undo: ReviewDecisionCommand?
}

/// Compare live reader state after a local store suspension. Even moving to
/// another line in the same hunk or editing a reply cancels automatic movement.
enum DecisionPosition: Equatable {
    case pull(UUID, PullPosition?, [UUID: String], [CodeReader.Page], Bool)
    case plan(UUID, Passage, String?, DiscussionItem?, Bool)
    case comparison(UUID, Passage, String?, DiscussionItem?, Bool)
}

@MainActor protocol DecisionWriter: AnyObject {
    var generation: UUID { get }
    func queueDecision(_ write: ProgressWrite) async throws -> UUID
    func compare(_ target: ProgressTarget) async throws -> ProgressComparison
    func localProgress(_ review: ProgressReview) -> LocalProgress?
}

extension ReviewSession: DecisionWriter {
    func localProgress(_ review: ProgressReview) -> LocalProgress? {
        savedProgress(review).map { LocalProgress(snapshot: $0, session: self) }
    }
}

@MainActor struct DecisionOrigin {
    let position: () -> DecisionPosition
    let draftIssue: () -> String?
    let available: @MainActor (ProgressFile) async throws -> Bool
    var deferredFiles: () -> Set<String> = { [] }
    var capturePlanComparison: (() -> (() -> Void)?)?
}

/// A jump is a short-lived capability held by one window. A receipt, background
/// retry or another window observing the queue can never manufacture one.
struct DecisionMovement {
    private var operation: UUID?

    mutating func begin(_ write: ProgressWrite) {
        switch write.action {
            case .review, .skip, .acknowledge: operation = write.id
            case .undo, .reset, .bookmark, .opened: cancel()
        }
    }

    mutating func cancel() {
        operation = nil
    }

    func permits(_ id: UUID) -> Bool {
        operation == id
    }

    mutating func consume(_ id: UUID) -> Bool {
        guard permits(id) else { return false }
        cancel()
        return true
    }
}

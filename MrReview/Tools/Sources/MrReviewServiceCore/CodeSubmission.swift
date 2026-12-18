import Foundation
import MrReviewAPI

/// The library serializes one delivery per account and PR. Persist the
/// modified journal before dispatching the returned write. A process death at
/// either edge of the network call then leaves exactly the same hold.
enum CodeWrite: Sendable {
    case create(UUID, CodeScope)
    case add(UUID, String, CodeDraft)
    case submit(UUID, String)
    case resolve(UUID, String, Bool)
}

enum CodeAcknowledgement: Sendable {
    case created(UUID, String)
    case added(UUID, String, UUID, String)
    case submitted(UUID, String)
    case resolved(UUID)
}

extension CodeSubmission {
    mutating func prepare(_ feedback: CodeFeedback) throws -> CodeWrite? {
        reconcile(feedback)
        switch stage {
            case .ready, .pending: break
            case .uncertain, .blocked, .submitted, .discarded: return nil
        }
        guard outstanding == nil else { throw Access.stale }
        let write: CodeWrite
        if let reviewID {
            if let draft = preview.drafts
                .first(where: { draft in
                    !receipts.contains(where: { $0.version == draft.version })
                })
            {
                outstanding = .add(version: draft.version)
                write = .add(id, reviewID, draft)
            } else {
                outstanding = .submit
                write = .submit(id, reviewID)
            }
        } else {
            guard receipts.isEmpty else { throw Access.stale }
            outstanding = .create
            write = .create(id, preview.scope)
        }
        stage = .uncertain
        issue = "GitHub may have received this step. Check GitHub before continuing."
        return write
    }

    mutating func accept(_ acknowledgement: CodeAcknowledgement) throws {
        guard stage == .uncertain else { throw Access.stale }
        switch (outstanding, acknowledgement) {
            case let (.create, .created(operation, remote))
            where operation == id && reviewID == nil && !remote.isEmpty:
                reviewID = remote
            case let (.add(version), .added(operation, remote, selected, comment))
            where operation == id && remote == reviewID && version == selected && !comment
            .isEmpty &&
            !receipts.contains(where: { $0.commentID == comment || $0.version == selected }):
                receipts.append(.init(
                    version: selected,
                    commentID: comment,
                    url: nil,
                    published: false,
                ))
            case let (.submit, .submitted(operation, remote))
            where operation == id && remote == reviewID:
                // The acknowledgement alone cannot prove what GitHub published.
                // Keep the submit hold until a complete read verifies its contents.
                return
            default: throw Access.stale
        }
        outstanding = nil
        stage = .pending
        issue = nil
    }

    mutating func reconcile(_ feedback: CodeFeedback) {
        // A completed review is closed to writes. Its individual comments may
        // still be awaiting a matching read after an edit or a lost response.
        guard stage != .discarded else { return }
        let current = feedback.scope
        guard current.id == preview.scope.id, current.pullNodeID == preview.scope.pullNodeID,
              current.repository == preview.scope.repository,
              current.viewerID == preview.scope.viewerID
        else {
            block("The GitHub account, repository or PR changed.")
            return
        }
        guard let reviewID else {
            if outstanding != nil {
                stage = .uncertain
                issue = "The review creation response was lost. Inspect GitHub. Matching text or a pending review cannot establish which operation created it."
            } else if !feedback.pending.isEmpty {
                block("Finish the pending review on GitHub, then inspect a fresh preview.")
            } else if current != preview.scope || !repliesUnchanged(feedback) {
                block("The PR or selected conversation changed. Inspect a fresh preview.")
            }
            return
        }
        guard let remote = feedback.reviews.first(where: { $0.id == reviewID && $0.summary.mine })
        else {
            block("The recorded review is missing. Inspect GitHub before confirming a discard.")
            return
        }
        let expected = Set(receipts.map(\.commentID))
        let exact = Set(remote.messages.map(\.id)) == expected && remote.messages.count == receipts
            .count &&
            remote.summary.body.isEmpty && remote.commit == preview.scope.head
        if !remote.pending {
            observePublication(remote, feedback: feedback, exactMembership: exact)
            return
        }
        guard stage != .submitted else {
            issue = "GitHub returned a pending snapshot of this submitted review. Check again."
            return
        }
        guard stage != .blocked else { return }
        if outstanding != nil {
            stage = .uncertain
            issue = "A write to this pending review may have succeeded. Inspect GitHub. Mr Review will not repeat it."
            return
        }
        guard current == preview.scope, feedback.pending.map(\.id) == [reviewID], exact,
              repliesUnchanged(feedback),
              receipts.allSatisfy({ verified($0, remote, feedback, pending: true) != nil })
        else {
            block(
                "The PR, reply conversation or pending review differs from the preview. Finish this review on GitHub.",
            )
            return
        }
        stage = .pending
        issue = nil
    }

    private mutating func observePublication(
        _ review: CodeReview,
        feedback: CodeFeedback,
        exactMembership: Bool,
    ) {
        // A later edit changes today's snapshot, but cannot undo proof that
        // a particular version was published. Retire only verified versions.
        let matches = receipts.map { verified($0, review, feedback, pending: false) }
        for (index, message) in matches.enumerated() {
            guard let message, !receipts[index].published else { continue }
            let receipt = receipts[index]
            receipts[index] = CodeReceipt(
                version: receipt.version,
                commentID: receipt.commentID,
                url: message.url,
                published: true,
            )
        }
        switch outstanding {
            case .add:
                stage = .uncertain
                issue = "GitHub submitted this review while one comment was uncertain. Inspect its membership and keep unmatched drafts on hold."
                return
            case nil, .create, .submit: break
        }

        outstanding = nil
        stage = .submitted
        let unchanged = exactMembership && matches.count == preview.drafts.count &&
            matches.allSatisfy { $0 != nil } && review.summary.state == "COMMENTED" &&
            feedback.scope == preview.scope && repliesUnchanged(feedback)
        issue = unchanged ? nil : "GitHub’s current review differs from the preview. Published links confirm earlier delivery. Check GitHub for edits or missing comments."
    }

    private mutating func block(_ reason: String) {
        if stage != .submitted {
            stage = .blocked
        }
        issue = reason
    }

    private func verified(
        _ receipt: CodeReceipt,
        _ review: CodeReview,
        _ feedback: CodeFeedback,
        pending: Bool,
    ) -> CodeMessage? {
        guard let draft = preview.drafts.first(where: { $0.version == receipt.version }),
              let message = review.messages.first(where: { $0.id == receipt.commentID }),
              message.mine, message.reviewID == review.id,
              message.body.utf8.elementsEqual(draft.publicationBody.utf8),
              message.state == (pending ? "PENDING" : "SUBMITTED"),
              let thread = feedback.threads.first(where: { $0.messages.contains(message) }),
              thread.path.utf8.elementsEqual(draft.anchor.path.utf8)
        else { return nil }
        if let reply = draft.threadID {
            guard thread.id == reply,
                  message.replyTo == thread.messages.first?.id else { return nil }
        } else {
            guard thread.messages.first?.id == message.id, message.replyTo == nil,
                  thread.originalCommit == preview.scope.head, thread.side == draft.anchor.side,
                  thread.originalLines == draft.anchor.lines,
                  thread.startSide == nil || thread.startSide == thread.side
            else { return nil }
        }
        return message
    }

    private func repliesUnchanged(_ feedback: CodeFeedback) -> Bool {
        let ours = Set(receipts.map(\.commentID))
        return preview.replies.allSatisfy { original in
            guard let thread = feedback.threads.first(where: { $0.id == original.id })
            else { return false }
            return thread.canReply && thread.resolved == original.resolved && thread
                .outdated == original.outdated &&
                thread.path.utf8.elementsEqual(original.path.utf8) && thread.side == original
                .side &&
                thread.lines == original.lines && thread.originalCommit == original
                .originalCommit &&
                thread.messages.filter { !ours.contains($0.id) } == original.messages
        }
    }
}

extension CodeThreadAction {
    mutating func prepare(_ feedback: CodeFeedback) throws -> CodeWrite? {
        guard stage == .ready else { return nil }
        guard scope == feedback.scope,
              let current = feedback.threads.first(where: { $0.id == thread.id }),
              current == thread,
              current.resolved != resolve,
              resolve ? current.canResolve : current.canReopen else { throw Access.stale }
        stage = .uncertain
        issue = "Check GitHub to see the current state before acting again."
        return .resolve(id, thread.id, resolve)
    }

    mutating func reconcile(_ feedback: CodeFeedback) {
        guard stage == .uncertain else { return }
        guard scope.repository == feedback.scope.repository,
              scope.viewerID == feedback.scope.viewerID,
              scope.pullNodeID == feedback.scope.pullNodeID,
              let current = feedback.threads.first(where: { $0.id == thread.id })
        else {
            issue = "The original thread is unavailable. Check GitHub."
            return
        }
        observed = current
        if current.resolved == resolve, current.messages == thread.messages,
           scope == feedback.scope
        {
            stage = .observed
            issue = nil
        } else {
            stage = .changed
            issue = "The PR, replies or resolution changed. Inspect the observed state before another action."
        }
    }
}

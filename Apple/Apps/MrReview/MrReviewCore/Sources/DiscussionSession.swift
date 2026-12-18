import Foundation
import MrReviewAPI

extension ReviewSession {
    public func discussion(
        _ reviewID: String,
        revision: String? = nil,
    ) async throws -> ReviewDiscussion {
        guard let grant else { throw ReviewClientError.unavailable }
        let epoch = generation
        try check(epoch, reviewID)
        let key = DiscussionKey.plan(grant.scope, reviewID, revision)
        await store.beginDiscussion(key)
        defer { scheduleDiscussion { [store] in await store.finishDiscussion(key) } }
        try check(epoch, reviewID)
        do {
            let value = try await grant.transport.discussion(reviewID: reviewID, revision: revision)
            try check(epoch, reviewID)
            let current = try await store.cache(
                value,
                scope: grant.scope,
                review: reviewID,
                revision: revision,
            )
            try check(epoch, reviewID)
            return current
        } catch {
            try check(epoch, reviewID)
            await handle(error)
            try check(epoch, reviewID)
            guard error is URLError, let cached = try await store.cachedDiscussion(
                scope: grant.scope,
                review: reviewID,
                revision: revision,
            )
            else { throw error }
            try check(epoch, reviewID)
            return cached
        }
    }

    public func evidence(_ reviewID: String, digest: String) async throws -> Data {
        guard let grant else { throw ReviewClientError.unavailable }
        let epoch = generation
        try check(epoch, reviewID)
        let key = "discussion-evidence"
        if let bytes = try await store.image(
            scope: grant.scope,
            review: reviewID,
            digest: digest,
            asset: key,
        ) {
            try check(epoch, reviewID)
            return bytes
        }
        try check(epoch, reviewID)
        do {
            let bytes = try await grant.transport.evidence(reviewID: reviewID, digest: digest)
            try check(epoch, reviewID)
            try await store.saveImage(
                bytes,
                scope: grant.scope,
                review: reviewID,
                digest: digest,
                asset: key,
            )
            try check(epoch, reviewID)
            return bytes
        } catch {
            try check(epoch, reviewID)
            if (error as? ReviewClientError) == .rejected {
                await handle(error)
            }
            throw error
        }
    }

    public func outbox(_ reviewID: String) -> ReviewOutbox {
        queues[reviewID] ?? ReviewOutbox()
    }

    func pruneQueues() {
        let present = Set(reviews.map(\.id))
        queues = queues.filter { present.contains($0.key) }
    }

    public func saveDraft(_ draft: ReviewDraft, reviewID: String) async throws {
        try await update(reviewID) { box in
            if let existing = box.drafts.first(where: { $0.versionID == draft.versionID }) {
                guard existing == draft else { throw ReviewClientError.changed }
                return
            }
            box.changes.append(.save(draft))
        }
    }

    public func discardDraft(_ draft: ReviewDraft, reviewID: String) async throws {
        try await update(reviewID) {
            $0.changes.append(.remove(draftID: draft.draftID, versionID: draft.versionID))
        }
    }

    public func submit(
        _ mutation: DiscussionMutation,
        reviewID: String,
        draft: ReviewDraft? = nil,
    ) async throws {
        try await update(reviewID) { try $0.enqueue(mutation, draft: draft) }
    }

    /// A missing receipt can mean the checkout already contains the post.
    /// Only a definitive refusal lets the editor abandon this operation.
    public func discardPending(_ id: String, reviewID: String) async throws {
        try await update(reviewID) { try $0.returnToDrafts(id) }
    }

    public func retryPending(_ id: String, reviewID: String) async throws {
        try await update(reviewID) { box in
            guard box.problems.removeValue(forKey: id) != nil
            else { throw ReviewClientError.changed }
        }
    }

    func update(
        _ id: String,
        schedulingPull: Bool = true,
        change: @Sendable @escaping (inout ReviewOutbox) throws -> Void,
    ) async throws {
        guard let grant,
              reviews.contains(where: { $0.id == id })
        else { throw ReviewClientError.unavailable }
        let epoch = generation
        let value = try await store.edit(scope: grant.scope, review: id, change: change)
        // The store may have committed even if the originating view disappeared.
        guard epoch == generation,
              reviews.contains(where: { $0.id == id })
        else { throw ReviewClientError.superseded }
        if value.sequence > outbox(id).sequence {
            queues[id] = value
        }
        if schedulingPull {
            scheduleDiscussion { [weak self] in
                guard self?.generation == epoch else { return }
                await self?.checkForChanges()
            }
        }
    }

    /// Only the session's serialized inventory pull drains queues. A new edit
    /// during an await requests another pass. A rejected post stays available
    /// for inspection while unrelated sends can continue.
    func synchronizeDiscussion(_ grant: Grant, epoch: UUID) async throws -> Bool {
        var published = false
        for review in reviews {
            // A maintenance pause preserves the registration and queued work until reads resume.
            guard !review.paused else { continue }
            let id = review.id
            try check(epoch, id)
            do {
                for send in outbox(id).sends where outbox(id).problems[send.mutation.id] == nil {
                    let operation = send.mutation.id
                    do {
                        let receipt = try await grant.transport.send(
                            reviewID: id,
                            mutation: send.mutation,
                        )
                        try check(epoch, id)
                        try await update(id, schedulingPull: false) { $0.delivered(
                            operation,
                            receipt: receipt,
                        ) }
                        published = true
                    } catch let refusal as DiscussionError {
                        try check(epoch, id)
                        try await update(id, schedulingPull: false) {
                            $0.problems[operation] = refusal.localizedDescription
                        }
                    }
                    try check(epoch, id)
                }
                try await syncDrafts(grant, epoch: epoch, review: review)
            } catch {
                try check(epoch, id)
                if let issue = error as? ReviewClientError {
                    // The whole connection changed after the inventory pull.
                    // Stop draining other plans and let refresh report the cause.
                    if issue == .replacedStore || issue == .rejected || issue == .server(401) ||
                        issue == .server(403)
                    {
                        throw issue
                    }
                    if case .differentBuild = issue {
                        throw issue
                    }
                }
                let message = (error as? DiscussionError)?.localizedDescription ?? "Couldn’t sync this review. Check the Mac connection and checkout branch. Pending work is still on this device."
                if outbox(id).syncIssue != message {
                    try await update(id, schedulingPull: false) { $0.syncIssue = message }
                }
                if error is URLError {
                    throw error
                }
            }
        }
        return published
    }

    private func syncDrafts(_ grant: Grant, epoch: UUID, review: ReviewSummary) async throws {
        let id = review.id
        var refusal: DiscussionError?
        for change in outbox(id).changes {
            let tips: [ReviewDraft]
            do {
                tips = try await grant.transport.drafts(reviewID: id, change: change)
            } catch let error as DiscussionError {
                // A rejected save (for example a full draft store) must not
                // prevent the owner's next discard from freeing space.
                try check(epoch, id)
                refusal = error
                continue
            }
            try check(epoch, id)
            try await update(id, schedulingPull: false) { box in
                guard let index = box.changes.firstIndex(of: change)
                else { throw ReviewClientError.changed }
                box.changes.remove(at: index)
                if case let .remove(draft, version) = change {
                    box.changes.removeAll {
                        guard case let .save(value) = $0 else { return false }
                        return value.draftID == draft && value.versionID == version
                    }
                }
                box.remote = tips
                box.fetchedDigest = nil
                box.syncIssue = nil
            }
            try check(epoch, id)
        }
        if let refusal, !outbox(id).changes.isEmpty {
            throw refusal
        }
        // nil is also the server digest for an empty draft list. A write
        // response can still contain tips that another device has just removed.
        let box = outbox(id)
        if box.fetchedDigest != review.draftsDigest || box.syncIssue != nil ||
            (box.fetchedDigest == nil && !box.remote.isEmpty)
        {
            let tips = try await grant.transport.drafts(reviewID: id, change: nil)
            try check(epoch, id)
            try await update(id, schedulingPull: false) {
                $0.remote = tips
                $0.fetchedDigest = review.draftsDigest
                $0.syncIssue = nil
            }
        }
    }
}

import Foundation
import MrReviewAPI

extension Library {
    func inbox(
        _ request: InboxRequest,
        token: String,
        refreshPlans: Bool = false,
    ) async throws -> InboxPage {
        _ = try authorize(token)
        _ = try await pullCatalog(token: token)
        let initial = state.inbox ?? InboxState()
        if case let .opened(open) = request {
            let source = try pullSource(id: open.pull, token: token)
            guard source.registration == open.registration, source.name == open.pull.repository
            else { throw Access.stale }
            _ = try await verifyPullAccess(id: open.pull, token: token)
        }
        if case let .save(change) = request, try !initial.choices.replay(request) {
            // Re-read GitHub before hiding a discussion. An edited reply can
            // arrive between display and save without either commit changing.
            if let target = initial.activity[change.rowID]?.remote {
                let source = try pullSource(id: target.id, token: token)
                guard source.registration == target.registration else { throw Access.stale }
                let summary = initial.listings[source.registration]?.pulls
                    .first { $0.id == target.id }
                if target.inventory {
                    let fresh = try await pullMetadata(id: target.id, token: token)
                    guard fresh.summary == summary else { throw Access.stale }
                } else {
                    try await checkInbox(
                        InboxProbe(source: source, number: target.id.number, membership: true),
                        token: token,
                    )
                }
            }
        }
        // Reads project the published index. Before saving a decision, also
        // catch local edits that may still be waiting for a filesystem hint.
        let refresh = switch request {
            case .read, .opened: refreshPlans || needsReconciliation()
            case .save, .copied: true
        }
        if refresh {
            _ = try authorize(token)
            try await reconcilePlans()
            guard !needsReconciliation() else { throw Access.stale }
        }
        let grant = try authorize(token)
        var copied: [InboxAssignment] = []
        if case let .copied(value) = request,
           try !(state.inbox ?? InboxState()).choices.replay(request)
        {
            copied = try inboxCopy(value, token: token)
        }
        let now = Date()
        var choices = state.inbox?.choices ?? InboxChoices()
        if case let .copied(value) = request {
            try choices.record(value, assignments: copied)
        }
        let plans = try inboxPlans(
            token: token,
            copied: choices.copied,
            previous: state.inbox?.plans ?? [:],
            now: now,
        )
        let sources = try pullSources(token: token)
        let bookmarks = homeBookmarks(grant: grant)
        return try projectInbox(
            request,
            token: token,
            plans: plans,
            sources: sources,
            bookmarks: bookmarks,
            choices: choices,
            now: now,
        )
    }

    private func projectInbox(
        _ request: InboxRequest,
        token: String,
        plans: InboxPlans,
        sources: [PullRepository],
        bookmarks: [ProgressBookmark],
        choices: InboxChoices,
        now: Date,
    ) throws -> InboxPage {
        var next = state
        var inbox = state.inbox ?? InboxState()
        inbox.choices = choices
        inbox.plans = plans.cache
        let allowed = Set(sources.map(\.registration))
        inbox.listings = inbox.listings.filter { allowed.contains($0.key) }
        inbox.details = inbox.details.filter { key, _ in
            guard let suffix = key.split(separator: "/").last,
                  let number = Int(suffix) else { return false }
            return sources.contains { Self.codeKey($0, number) == key }
        }
        expiredDiscussions.formIntersection(inbox.details.keys)
        deferredInboxDetails = deferredInboxDetails.filter { inbox.details[$0.key] != nil }
        var didOpen = false
        if case let .opened(open) = request {
            guard let source = sources.first(where: { $0.registration == open.registration }),
                  source.name == open.pull.repository,
                  inbox.details[Self.codeKey(source, open.pull.number)]?.inaccessible != true
            else { throw Access.stale }
            didOpen = inbox.acknowledge(open)
        }
        var projection = InboxProjection()
        projection.emptySelection = plans.ids.isEmpty && sources.isEmpty
        projection.facts = plans.facts
        projection.issues = plans.issues
        var probes = [InboxProbe]()
        for source in sources {
            guard let listing = pullObservations[source.registration]?.latest,
                  listing.repository == source,!listing.denied else { throw Access.stale }
            probes += try inboxRepository(listing, now: now, state: &inbox, projection: &projection)
        }
        if (state.pulls?.repositories.count ?? 0) != sources.count {
            projection.issues.append("A repository is unavailable. Check access on the mini.")
        }
        for bookmark in bookmarks {
            let key: String
            let title: String
            let remaining: Int?
            let stale: Bool
            switch bookmark.location {
                case let .pull(pin):
                    guard allowed.contains(pin.registration),
                          let source = sources
                              .first(where: { $0.registration == pin.registration })
                    else { continue }
                    key = Self.codeKey(source, pin.id.number)
                    guard inbox.details[key]?.inaccessible != true else { continue }
                    // Until the first complete listing, a direct read may be our
                    // only evidence. Never fall back after a confirmed closure.
                    let summary: PullSummary? = if let listing = inbox.listings[pin.registration] {
                        listing.pulls.first { $0.id == pin.id }
                    } else {
                        state.progress?.reviews[.pull(pin.registration, pin.id.number)]?.inventory?
                            .summary
                    }
                    guard let summary, summary.state == "OPEN" else { continue }
                    stale = pullObservations[pin.registration]?.latest?.issue != nil
                    title = "\(pin.id.repository) #\(pin.id.number) · \(summary.title)"
                    remaining = self.remaining(source: source, summary: summary)
                case let .plan(page):
                    guard plans.ids.contains(page.reviewID) else { continue }
                    key = page.reviewID
                    title = plans.names[key] ?? "Plan"
                    remaining = plans.remaining[key]
                    stale = false
            }
            try projection.facts.append(InboxFact(
                key: [key, "bookmark", bookmark.deviceID],
                version: String(bookmark.sequence),
                section: .resume,
                source: bookmark.deviceName,
                title: title,
                reason: "Continue reviewing",
                target: .bookmark(bookmark),
                remaining: remaining,
                stale: stale,
            ))
        }
        try projection.ordered(activity: &inbox.activity, now: now)
        let after: String?
        switch request {
            case let .read(cursor): after = cursor
            case .copied, .opened: after = nil
            case let .save(value):
                try inbox.choices.save(value, rows: projection.facts)
                after = nil
        }
        if let retryInboxAfter, now < retryInboxAfter, !probes.isEmpty {
            probes.removeAll()
            projection.issues
                .append("The mini could not finish checking discussions. It will retry.")
        }
        projection.refreshing = inboxTask != nil || !probes.isEmpty
        let page = try projection.page(choices: inbox.choices, after: after, now: now)
        let changed = didOpen || next.inbox?.choices != inbox.choices
        if next.inbox != inbox {
            next.inbox = inbox
            try store.save(next)
            notify(changed: changed, resource: .inbox)
        }
        scheduleInbox(probes, token: token)
        return page
    }
}

import Foundation
import MrReviewAPI

struct InboxProbe: Sendable {
    let source: PullRepository
    let number: Int
    let membership: Bool
}

/// Check conversations off the library executor. All windows share the
/// sweep. Opening a PR directly never needs to wait for this queue.
extension Library {
    func scheduleInbox(_ probes: [InboxProbe], token: String) {
        guard inboxTask == nil,!probes.isEmpty else { return }
        inboxTask = Task {
            defer {
                inboxTask = nil
                let changed = deferredInboxDetails.contains { key, previous in
                    state.inbox?.details[key]?.matchesContent(of: previous) == false
                }
                deferredInboxDetails.removeAll()
                // Even an unchanged or interrupted check must retire the
                // refreshing indicator on clients that saw this sweep start.
                notify(changed: true, resource: changed ? .pulls : .inbox)
            }
            for probe in probes {
                guard !Task.isCancelled,!isStopped else { return }
                // A notification tap or snooze can already be checking this PR.
                // A queued background probe must not supersede that confirmation.
                guard inboxChecks[Self.codeKey(probe.source, probe.number)] == nil else { continue }
                do { try await checkInbox(probe, token: token, useInventory: true) }
                catch {
                    if (try? authorize(token)) == nil {
                        return
                    }
                    diagnostics.record(.scanFailed, .zero)
                }
            }
        }
    }

    func checkInbox(_ probe: InboxProbe, token: String, useInventory: Bool = false) async throws {
        let id = PullID(repository: probe.source.name, number: probe.number)
        guard try pullSource(id: id, token: token) == probe.source else { throw Access.stale }
        let repository = try enabled(id.repository)
        let key = Self.codeKey(probe.source, id.number)
        // A targeted confirmation can overtake the periodic probe. Only the
        // newest read for this exact registration may update its private cache.
        let request = UUID()
        inboxChecks[key] = request
        defer {
            if inboxChecks[key] == request {
                inboxChecks.removeValue(forKey: key)
            }
        }
        let client = discussionClient
        // Only scheduled probes may share discovery's complete stack. Once a
        // targeted check sees a closure, require another direct read to reopen
        // the PR. A queued probe can still have the old open list.
        let prior = state.inbox?.details[key]?.summary
        let useListing = useInventory && (prior == nil || prior?.state == "OPEN")
        let observed: PullMetadata? = if useListing, probe.membership,
                                         let observation =
                                         pullObservations[probe.source.registration],
                                         observation.nextCheck > catalogTime()
        {
            observation.metadata[id.number]
        } else {
            nil
        }
        var metadata: PullMetadata?
        let feedback: CodeFeedback?
        var unavailable = false
        do {
            if !probe.membership {
                metadata = nil
            } else if let observed {
                metadata = observed
            } else {
                metadata = try await pullMetadata(id: id, token: token)
            }
        } catch {
            handleDenial(error, source: probe.source)
            unavailable = (error as? Access) == .missing
            metadata = nil
        }
        guard inboxChecks[key] == request,
              try pullSource(id: id, token: token) == probe.source else { throw Access.stale }
        do {
            if unavailable {
                feedback = nil
            } else {
                feedback = try await inboxWork.run { try client.read(
                    repository,
                    number: id.number,
                ) }
            }
        } catch {
            handleDenial(error, source: probe.source)
            unavailable = (error as? Access) == .missing
            feedback = nil
            // A missing PR can also appear as an incomplete discussion page.
            // Distinguish an explicit loss of access from a transient outage
            // before showing any previously known private details.
            if !unavailable {
                do { _ = try await pullMetadata(id: id, token: token) }
                catch { unavailable = (error as? Access) == .missing }
            }
        }
        guard inboxChecks[key] == request,
              try pullSource(id: id, token: token) == probe.source else { throw Access.stale }
        try Task.checkCancellation()
        var next = state
        var inbox = next.inbox ?? InboxState()
        let previous = inbox.details[key]
        var detail = previous ?? InboxDetail()
        let now = Date()
        // A closure or partial restack can remove the very entry borrowed
        // above. Discard that stack but preserve any new evidence of denied
        // access. A targeted read can still cover an unlisted PR.
        let current = pullObservations[probe.source.registration]?.metadata[id.number]
        if useListing, observed != nil || current != nil, current != metadata {
            metadata = nil
        }
        if let metadata {
            detail.summary = metadata.summary
            detail.stack = metadata.stack
            detail.stackIssue = metadata.issue
            detail.membershipChecked = now
        } else if probe.membership {
            detail.stack = []
            detail.stackIssue = "Stack membership could not be verified."
            detail.membershipChecked = nil
        }
        if let feedback {
            detail.feedback = feedback
            detail.checked = now
        }
        detail.failed = feedback == nil || (probe.membership && metadata == nil) ? now : nil
        detail.inaccessible = unavailable || (detail.inaccessible && feedback == nil)
        if unavailable {
            detail.feedback = nil
        }
        inbox.details[key] = detail
        next.inbox = inbox
        do {
            try store.save(next)
        } catch {
            // GitHub failures normally carry a saved retry date. Without a
            // checkpoint the final wakeup would retry immediately. Apply the
            // same minute delay and fail closed if a denial could not be saved.
            retryInboxAfter = Date().addingTimeInterval(60)
            if unavailable {
                lostAccess(probe.source)
            }
            throw error
        }
        // A second window, a plan edit or an unrelated hint can read Home
        // mid-sweep. Keep projecting the prior discussion until publication.
        // A targeted confirmation must see its fresh result immediately.
        let wasExpired = expiredDiscussions.remove(key) != nil
        let known = previous?.feedback ?? state.code?[key]?.feedback
        if useInventory, inboxTask != nil, !detail.inaccessible,
           previous?.inaccessible != true,
           feedback?.hasIncomingMessage(since: known) != true
        {
            deferredInboxDetails[key] = previous ?? InboxDetail()
        } else {
            let visible = deferredInboxDetails.removeValue(forKey: key) ?? previous
            if !detail.matchesContent(of: visible) {
                notify(changed: true, resource: .pulls)
            } else if wasExpired {
                notify(changed: true, resource: .inbox)
            }
        }
    }

    /// Enrollment belongs to the first successful catalog poll, even if nobody opens
    /// Home until weeks later. Subsequent discoveries stay new until the owner reads them.
    func enrollNewReviews(_ inventory: GitHubPulls.Inventory, registration: UUID) throws {
        var next = state
        var inbox = next.inbox ?? InboxState()
        var known = inbox.knownReviews?[registration] ?? KnownPullReviews()
        guard !known.seeded else { return }
        let cutoff = Date.now.addingTimeInterval(-7 * 24 * 60 * 60)
        for pull in inventory.pulls
            where (inventory.creationDates[pull.id.number] ?? .distantPast) < cutoff
        {
            known.numbers.insert(pull.id.number)
        }
        known.seeded = true
        if inbox.knownReviews == nil {
            inbox.knownReviews = [:]
        }
        inbox.knownReviews?[registration] = known
        next.inbox = inbox
        try store.save(next)
    }

    /// Keep checking unlisted PRs only while the owner has saved work or a delivery to check.
    /// Never expand discovery beyond the explicitly enabled registrations.
    func inboxRepository(
        _ listing: PullListing,
        now: Date,
        state inbox: inout InboxState,
        projection: inout InboxProjection,
    ) throws -> [InboxProbe] {
        let source = listing.repository
        let enabledRepository = try enabled(source.name)
        let registration = source.registration
        let stale = listing.issue != nil
        if let issue = listing.issue {
            var message = "\(source.name) · \(issue)"
            if let last = inbox.listings[registration]?.checked {
                message += " Last verified \(last.formatted())."
            }
            projection.issues.append(message)
        } else {
            let checked = pullObservations[registration]?.checked ?? now
            inbox.listings[registration] = InboxListing(
                pulls: listing.pulls,
                checked: checked,
                creationDates: pullObservations[registration]?.creationDates,
            )
        }
        let inventory = inbox.listings[registration]
        let open = inventory?.pulls ?? []
        let summaries = Dictionary(uniqueKeysWithValues: open.map { ($0.id.number, $0) })
        var numbers = Set(summaries.keys)
        for key in Set(inbox.details.keys).union(state.code?.keys.map(\.self) ?? []) {
            guard let suffix = key.split(separator: "/").last, let number = Int(suffix),
                  Self.codeKey(source, number) == key else { continue }
            numbers.insert(number)
        }
        var details = [Int: InboxDetail]()
        for number in numbers {
            let key = Self.codeKey(source, number)
            details[number] = deferredInboxDetails[key] ?? inbox.details[key]
        }
        let groups = stale ? [:] : try InboxStack.groups(
            repository: source,
            open: open,
            details: details,
        )
        var probes = [InboxProbe]()
        for number in numbers.sorted() {
            let key = Self.codeKey(source, number)
            let summary = summaries[number]
            let detail = details[number] ?? InboxDetail()
            let id = PullID(repository: source.name, number: number)
            let title = summary?.title ?? detail.summary?.title ?? "Pull request #\(number)"
            let label = "\(source.name) #\(number)"
            let lastAttempt = detail.failed ?? detail.checked ?? .distantPast
            let interval: TimeInterval = summary == nil ? 1800 : 180
            // A listing can lag a newer metadata read. Avoid refreshing it
            // repeatedly while the repository catalog catches up.
            let changed = summary != nil && summary != detail.summary && now
                .timeIntervalSince(lastAttempt) >= 15
            let refreshMembership = changed || now
                .timeIntervalSince(detail.membershipChecked ?? .distantPast) >= 900
            var journal = state.code?[key] ?? CodeJournal()
            if let saved = detail.feedback,
               (journal.feedback?.refreshed ?? .distantPast) < saved.refreshed
            {
                journal.feedback = saved
            }
            journal.questions = questions(journal)
            let lane = Self.deliveryLane(enabledRepository, number)
            let failed = detail.failed != nil
            let expired = now
                .timeIntervalSince(journal.feedback?.refreshed ?? .distantPast) >= interval
            // A targeted check can see a merge before the next open list.
            // A direct read may also precede the first list, but cannot
            // restore a thread absent from a later complete inventory.
            let includeThreads = (inventory == nil || summary != nil) &&
                journal.feedback?.scope.state == "OPEN" &&
                (detail.summary == nil || detail.summary?.state == "OPEN")
            let reasons = try InboxCodeReasons(
                repository: source,
                id: id,
                title: title,
                stale: stale || failed || expired,
            ).facts(journal, active: codeBusy[lane], includeThreads: includeThreads)
            let outstanding = reasons.contains { $0.section != .activity }
            guard summary != nil || outstanding else { continue }
            if !stale, inboxChecks[key] == nil,
               now
                   .timeIntervalSince(lastAttempt) >= (failed ? 60 : interval) ||
                   (changed && !failed)
            {
                probes.append(InboxProbe(
                    source: source,
                    number: number,
                    membership: refreshMembership || detail.inaccessible,
                ))
            }
            if detail.inaccessible {
                projection.issues
                    .append("\(source.name) · A previously selected PR is unavailable.")
                continue
            }
            if failed {
                var message = "\(label) · Discussion refresh incomplete."
                if let last = journal.feedback?
                    .refreshed
                {
                    message += " Last verified \(last.formatted())."
                }
                projection.issues.append(message)
            }
            if expired || stale || failed {
                projection.pendingDiscussions.append(id)
            }
            if expired {
                expiredDiscussions.insert(key)
                if journal.feedback == nil {
                    projection.baselinePending = true
                }
            }
            if !stale, groups[number] == nil, detail.stackIssue == nil, !detail.stack.isEmpty,
               summary != nil
            {
                projection.issues
                    .append(
                        "\(label) · The stack no longer matches the open PRs. Showing this PR separately.",
                    )
            }
            if let issue = detail.stackIssue,
               summary != nil
            {
                projection.issues.append("\(label) · \(issue)")
            }
            projection.facts += reasons
            guard let summary else { continue }
            // A failed listing leaves the last verified inventory in place.
            // Changing its count to unknown would cancel an unchanged snooze.
            let count = remaining(source: source, summary: summary)
            let newDate = inbox.newReviewDate(for: number, registration: registration)
            let hasWork = count != 0 || stale
            guard hasWork || newDate != nil else { continue }
            let reason = count == nil ? "Open to review files" : "Files remaining"
            let version = try inboxDigest([inboxDigest(summary), String(count ?? -1)])
            var ready = try InboxFact(
                key: [key, "ready"],
                version: version,
                section: .ready,
                source: label,
                title: title,
                reason: summary.draft ? "Draft · " + reason : reason,
                target: .pull(id, registration: registration),
                remaining: count,
                stackID: groups[number]?.id,
                position: groups[number]?.position,
                stale: stale,
            )
            // Wait for a discussion or inventory on first discovery. An older
            // mini could already have shown this exact row. Removing it even
            // briefly would invalidate its reminder when the check finishes.
            let previous = inbox.activity[ready.id]
            let keepReminder = inbox.choices.hasReminder(
                for: ready.id,
                generation: previous?.generation,
            )
            let wasReady = previous?
                .version == version &&
                (previous?.catalogOnly != true || (newDate == nil && keepReminder))
            ready.newReviewCreatedAt = newDate
            if hasWork, journal.feedback != nil || count != nil || wasReady {
                projection.facts.append(ready)
            } else if newDate != nil {
                // Older readers skip activity rows. A current reader can open this real
                // catalog entry while the mini finishes checking for review work.
                ready.section = .activity
                projection.facts.append(ready)
            }
        }
        return probes
    }
}

/// A successful recheck advances the polling deadline. Only changes a reader
/// can act on should wake every connected device. Keep the last verified time
/// for partial reads because the warning shows it to the owner.
extension InboxDetail {
    func matchesContent(of previous: InboxDetail?) -> Bool {
        guard let previous,
              summary == previous.summary,
              stack == previous.stack,
              stackIssue == previous.stackIssue,
              inaccessible == previous.inaccessible,
              (membershipChecked == nil) == (previous.membershipChecked == nil),
              (failed == nil) == (previous.failed == nil),
              failed == nil || checked == previous.checked else { return false }
        return CodeFeedback.sameDiscussion(feedback, previous.feedback)
    }
}

extension CodeFeedback {
    /// Importing existing conversations establishes a quiet baseline.
    /// A later reply or edit by another reviewer can need attention now.
    func hasIncomingMessage(since previous: Self?) -> Bool {
        guard let previous else { return false }
        func incoming(_ value: Self) -> Set<CodeMessage> {
            let reviews = value.reviews.flatMap { [$0.summary] + $0.messages }
            let messages = value.conversation + reviews + value.threads.flatMap(\.messages)
            return Set(messages.filter { !$0.mine && $0.state != "PENDING" })
        }
        return !incoming(self).isSubset(of: incoming(previous))
    }

    static func sameDiscussion(_ lhs: Self?, _ rhs: Self?) -> Bool {
        lhs?.scope == rhs?.scope && lhs?.threads == rhs?.threads &&
            lhs?.reviews == rhs?.reviews && lhs?.conversation == rhs?.conversation
    }
}

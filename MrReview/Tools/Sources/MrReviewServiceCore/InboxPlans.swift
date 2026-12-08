import Foundation
import MrReviewAPI
import MrReviewDocuments

/// A series name can appear in several checkouts. Use its exact review ID for
/// reminders, pending drafts and the last verified conversation.
struct InboxPlans: Sendable {
    var ids = Set<String>()
    var names = [String: String]()
    var remaining = [String: Int]()
    var facts = [InboxFact]()
    var issues = [String]()
    var cache = [String: InboxPlanCache]()
}

extension Library {
    func inboxCopy(_ value: InboxCopy, token: String) throws -> [InboxAssignment] {
        let (source, series) = try plan(selected(value.reviewID, token: token))
        let inspected = try source.documents.inspectBatch(series: series, requestID: value.batchID)
        guard inspected.batch.id == value.batchID,
              inspected.batch.requestIDs.sorted() == value.requests.sorted(),
              inspected.assignments.map(\.id).sorted() == value.requests.sorted()
        else { throw Access.stale }
        try selected(value.reviewID, token: token)
        return inspected.assignments.map { InboxAssignment(
            reviewID: value.reviewID,
            assignment: $0.assignmentID,
        ) }
    }

    func inboxPlans(
        token: String,
        copied: Set<InboxAssignment>,
        previous: [String: InboxPlanCache],
        now: Date,
    ) throws -> InboxPlans {
        _ = try authorize(token)
        try refresh()
        var result = InboxPlans()
        result.issues += worktreeIssues.values.sorted()
        var checked = [URL: InboxPlanChanges]()
        var unavailable = Set<URL>()
        let keys = Dictionary(uniqueKeysWithValues: state.registrations
            .map { ($0.value.id, $0.key) })
        for summary in summaries {
            let id = summary.id
            guard let key = keys[id] else { throw Access.stale }
            let (location, series) = try plan(key)
            let documents = location.documents
            let root = location.installation.checkout
            let label = location.selection?.label ?? root.deletingLastPathComponent()
                .lastPathComponent + "/" + root.lastPathComponent
            let source = label + " · " + series
            if checked[root] == nil, !unavailable.contains(root) {
                do { checked[root] = try InboxPlanChanges(checkout: root) }
                catch {
                    unavailable.insert(root)
                    result.issues
                        .append(
                            "\(label) · Could not compare local plan changes with the checkout commit.",
                        )
                }
            }
            let changes = checked[root]
            result.ids.insert(id)
            let remaining = remaining(reviewID: id, digest: summary.digest)
            result.names[id] = summary.title
            result.remaining[id] = remaining
            let problems = [summary.issue, summary.historyIssue, summary.discussionIssue]
                .compactMap(\.self)
            for problem in problems {
                result.issues.append("\(source) · \(problem)")
            }
            if remaining != 0 || !problems.isEmpty {
                let reason = problems
                    .first ??
                    (remaining == nil ? "Check the plan inventory" : "Plan pages remaining")
                try result.facts.append(InboxFact(
                    key: [id, "ready"],
                    version: inboxDigest([summary.digest, String(remaining ?? -1)]),
                    section: .ready,
                    source: source,
                    title: summary.title,
                    reason: reason,
                    target: .plan(id),
                    remaining: remaining,
                    stale:!problems.isEmpty,
                ))
            }
            guard !summary.paused else { continue }
            try selected(id, token: token)
            for draft in state.drafts[id]?.drafts ?? [] {
                try result.facts.append(InboxFact(
                    key: [id, "draft", draft.versionID],
                    version: draft.versionID,
                    section: .saved,
                    source: source,
                    title: summary.title,
                    reason: "Private plan draft",
                    target: .draft(
                        reviewID: id,
                        draftID: draft.draftID,
                        versionID: draft.versionID,
                        destination: draft.destination,
                    ),
                ))
            }
            do {
                let inputs = try documents.inboxInputs(series: summary.series)
                try selected(id, token: token)
                let discussion = inputs.discussion
                guard inputs.content.digest == summary.digest,
                      discussion.digest == summary.discussionDigest,
                      discussion.guidanceDigest == summary.guidanceDigest
                else { throw Access.stale }
                if changes?.differs(inputs, series: summary.series) == true {
                    let version = try inboxDigest([
                        summary.digest,
                        discussion.digest,
                        discussion.guidanceDigest,
                    ])
                    try result.facts.append(InboxFact(
                        key: [id, "local"],
                        version: version,
                        section: .saved,
                        source: source,
                        title: summary.title,
                        reason: "Local plan or discussion changes differ from the checkout commit",
                        target: .batch(id),
                    ))
                }
                let answers = (state.answers[id] ?? AnswerLedger()).report(discussion, agent: nil)
                let facts = try InboxPlanReasons(summary: summary, source: source, copied: copied)
                    .facts(
                        discussion,
                        answers: answers,
                    )
                result.facts += facts
                if discussion.issues.isEmpty {
                    let last = previous[id]
                    result.cache[id] = last?.facts == facts ? last : InboxPlanCache(
                        facts: facts,
                        checked: now,
                    )
                } else {
                    result.issues += discussion.issues.map { "\(source) · \($0)" }
                    result.retain(id, from: previous, excluding: Set(facts.map(\.id)))
                }
            } catch {
                try selected(id, token: token)
                result.issues.append("\(source) · The discussion could not be refreshed.")
                result.retain(id, from: previous, excluding: [])
            }
        }
        return result
    }
}

extension InboxPlans {
    fileprivate mutating func retain(
        _ id: String,
        from previous: [String: InboxPlanCache],
        excluding: Set<String>,
    ) {
        guard let old = previous[id] else { return }
        cache[id] = old
        issues.append("Some plan items were last verified \(old.checked.formatted()).")
        for var fact in old.facts where !excluding.contains(fact.id) {
            fact.stale = true
            facts.append(fact)
        }
    }
}

struct InboxPlanReasons {
    let summary: ReviewSummary
    let source: String
    let copied: Set<InboxAssignment>

    func facts(_ discussion: ReviewDiscussion, answers: ImmediateAnswers) throws -> [InboxFact] {
        var facts = [InboxFact]()
        let id = summary.id
        func add(
            _ key: [String],
            _ version: String,
            _ section: InboxSection,
            _ reason: String,
            _ target: InboxTarget,
            alert: Bool = false,
        ) throws {
            try facts.append(InboxFact(
                key: [id] + key,
                version: version,
                section: section,
                source: source,
                title: summary.title,
                reason: reason,
                target: target,
                alert: alert,
            ))
        }
        func requests(
            _ pending: [DiscussionRequest],
            record: String,
            version: String,
            target: InboxTarget,
        ) throws {
            for request in pending {
                let key = [record, "request", request.id]
                let assignment = InboxAssignment(reviewID: id, assignment: request.assignmentID)
                switch request.handler {
                    case .batch:
                        if request.started {
                            try add(key, version, .agent, "Batch work started", target)
                        } else if copied.contains(assignment) {
                            try add(
                                key,
                                inboxDigest([version, "copied"]),
                                .owner,
                                "Batch copied. Check whether the agent received it.",
                                target,
                            )
                        } else {
                            try add(
                                key,
                                version,
                                .owner,
                                "Include this request in a batch",
                                .batch(id),
                            )
                        }
                    case .immediate:
                        let job = answers.jobs
                            .first {
                                $0.assignmentID == request.assignmentID && $0.requestID == request
                                    .id
                            }
                        let state = try inboxDigest([
                            version,
                            job?.state.rawValue ?? "unknown",
                            job?.message ?? "",
                        ])
                        switch job?.state {
                            case .queued: try add(key, state, .agent, "Ask now is queued", target)
                            case .answering: try add(
                                    key,
                                    state,
                                    .agent,
                                    "The agent is answering",
                                    target,
                                )
                            case .failed, .needsPermission, .cancelled, .answered, nil:
                                try add(
                                    key,
                                    state,
                                    .owner,
                                    job?.message ?? "Check the status of this question",
                                    target,
                                    alert: true,
                                )
                        }
                }
            }
        }

        for thread in discussion.threads where !thread.resolved {
            let anchor = thread.placement ?? thread.anchor
            let target = InboxTarget.passage(ReviewDestination(
                reviewID: id,
                pageID: PlanLibrary.discussionPageID(anchor.page),
                revision: thread.placement == nil ? anchor.revision : nil,
                thread: thread.id,
            ))
            let version = try inboxDigest([
                inboxDigest(thread.events),
                thread.openingID,
                String(thread.placement == nil),
                String(thread.editsNeedReview),
            ])
            if thread.placement == nil {
                try add(
                    [thread.id, "placement"],
                    version,
                    .owner,
                    "Choose where this plan thread belongs",
                    target,
                    alert: true,
                )
            }
            if thread.editsNeedReview {
                try add(
                    [thread.id, "edits"],
                    version,
                    .owner,
                    "Check edits left by the previous assignment",
                    target,
                    alert: true,
                )
            }
            try requests(thread.pending, record: thread.id, version: version, target: target)
            let latestReply = thread.events.last { event in
                if case let .reply(_, _, _, opening, _) = event
                    .action
                {
                    return opening == thread.openingID
                }
                return false
            }
            // A reply can coexist with a different request still being answered.
            // A later owner follow-up already acted on that reply.
            let ownerFollowedUp = thread.events.reversed().prefix { $0.id != latestReply?.id }
                .contains { event in
                    if case .post = event.action {
                        return true
                    }
                    return false
                }
            if thread.pending.isEmpty || (latestReply != nil && !ownerFollowedUp) {
                try add(
                    [thread.id, "decision"],
                    version,
                    .owner,
                    "Decision open on a plan thread",
                    target,
                    alert: true,
                )
            }
        }
        for note in discussion.guidance {
            let anchor = note.placement ?? note.anchor
            let target = InboxTarget.passage(ReviewDestination(
                reviewID: id,
                pageID: PlanLibrary.discussionPageID(anchor?.page ?? "README.md"),
                note: note.id,
            ))
            let version = try inboxDigest([
                inboxDigest(note.events),
                String(note.placement == nil),
                String(note.editsNeedReview),
            ])
            if note.proposal != nil {
                try add(
                    [note.id, "proposal"],
                    version,
                    .owner,
                    "Decide whether to adopt this guidance",
                    target,
                    alert: true,
                )
            }
            if note
                .editsNeedReview ||
                (note.anchor != nil && note.placement == nil && note.effective != nil)
            {
                try add(
                    [note.id, "guidance"],
                    version,
                    .owner,
                    "Check the placement or edits for this guidance",
                    target,
                    alert: true,
                )
            }
            try requests(note.pending, record: note.id, version: version, target: target)
        }
        return facts
    }
}

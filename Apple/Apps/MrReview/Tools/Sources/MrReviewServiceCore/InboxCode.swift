import Foundation
import MrReviewAPI

struct InboxCodeReasons {
    let repository: PullRepository
    let id: PullID
    let title: String
    let stale: Bool

    func facts(
        _ journal: CodeJournal,
        active: CodeActivity?,
        includeThreads: Bool,
    ) throws -> [InboxFact] {
        let prefix = [repository.registration.uuidString, String(id.number)]
        let source = "\(id.repository) #\(id.number)"
        var result = [InboxFact]()
        func add(
            _ key: [String],
            _ version: String,
            _ section: InboxSection,
            _ reason: String,
            _ target: InboxCodeTarget,
            remote: Bool = false,
            alert: Bool = false,
            signal: String? = nil,
        ) throws {
            try result.append(InboxFact(
                key: prefix + key,
                version: version,
                section: section,
                source: source,
                title: title,
                reason: reason,
                target: .code(target),
                alert: alert,
                signal: signal,
                stale: remote && stale,
            ))
        }
        let registration = repository.registration
        func belongs(_ anchor: CodeAnchor) -> Bool {
            anchor.target.registration == registration && anchor.target.id == id
        }
        for draft in journal.drafts.values where belongs(draft.anchor) {
            let target = InboxCodeTarget(
                id: id,
                registration: registration,
                threadID: draft.threadID,
                anchor: draft.anchor,
                draft: draft.version,
            )
            try add(
                ["draft", draft.version.uuidString],
                draft.version.uuidString,
                .saved,
                "Private GitHub draft",
                target,
            )
        }
        for exchange in journal.questions where belongs(exchange.question.anchor) {
            let key = ["question", exchange.id.uuidString]
            let version = try inboxDigest(exchange)
            let target = InboxCodeTarget(
                id: id,
                registration: registration,
                anchor: exchange.question.anchor,
                question: exchange.id,
            )
            if exchange.issue != nil {
                try add(
                    key,
                    version,
                    .owner,
                    "Check a failed private code question",
                    target,
                    alert: true,
                )
            } else if exchange.answer != nil {
                try add(key, version, .activity, "Private code answer", target, alert: true)
            } else {
                try add(key, version, .agent, "Waiting for a private code answer", target)
            }
        }
        for submission in journal.submissions
            where submission.preview.scope.repository == repository && submission.preview.scope
            .id == id
        {
            guard active != .submit(submission.id),
                  submission
                      .holdsDrafts || (submission.stage == .submitted && submission.issue != nil)
            else { continue }
            let target = InboxCodeTarget(
                id: id,
                registration: registration,
                submission: submission.id,
            )
            try add(
                ["submission", submission.id.uuidString],
                inboxDigest(submission),
                .owner,
                submission.issue ?? "Check the pending GitHub submission",
                target,
                alert: submission.issue != nil,
            )
        }
        var newerActions = Set<String>()
        for action in journal.actions.reversed()
            where action.scope.repository == repository && action.scope.id == id
        {
            // A later action supersedes a changed-state warning on this
            // thread. A genuinely uncertain write still needs reconciliation.
            let latest = newerActions.insert(action.thread.id).inserted
            guard active != .thread(action.id),
                  action.stage == .uncertain || (latest && action.stage == .changed)
            else { continue }
            let target = InboxCodeTarget(
                id: id,
                registration: registration,
                threadID: action.thread.id,
                action: action.id,
            )
            try add(
                ["action", action.id.uuidString],
                inboxDigest(action),
                .owner,
                "Check the GitHub thread action",
                target,
                alert: true,
            )
        }
        guard let feedback = journal.feedback, feedback.scope.repository == repository,
              feedback.scope.id == id else { return result }
        for pending in feedback.pending
            where !journal.submissions.contains(where: { $0.reviewID == pending.id })
        {
            let target = InboxCodeTarget(
                id: id,
                registration: registration,
                url: pending.summary.url,
            )
            try add(
                ["pending", pending.id],
                inboxDigest(pending),
                .owner,
                "Finish the pending review on GitHub",
                target,
                remote: true,
            )
        }
        // GitHub can still allow resolving threads after merge. A saved draft
        // or pending delivery above should not bring those decisions back.
        guard includeThreads else { return result }
        for thread in feedback.threads {
            let visible = thread.messages.filter { $0.state != "PENDING" }
            guard let first = visible.first, let last = visible.last else { continue }
            let direct = !last.mine && visible.dropLast().contains(where: \.mine)
            let decision = !thread.resolved && thread.canResolve
            guard decision || direct else { continue }
            let target = InboxCodeTarget(
                id: id,
                registration: registration,
                threadID: thread.id,
                messageID: last.id,
                url: last.url,
            )
            let reason = decision ?
                (thread
                    .outdated ? "Decision open on an outdated GitHub thread" :
                    "Decision open on a GitHub thread") : "GitHub reply"
            // A push may move the displayed line or mark a thread outdated.
            // Only a new contribution or a resolution change merits an alert.
            let version = try inboxDigest([inboxDigest(visible), String(thread.resolved)])
            try add(
                ["thread", thread.id],
                version,
                decision ? .owner : .activity,
                reason + " · " + thread.inboxDetail(opening: first.body),
                target,
                remote: true,
                alert: decision && !last.mine,
                signal: direct ? inboxDigest(last) : nil,
            )
        }
        return result
    }
}

extension CodeThread {
    /// A thread can move without new activity. Keep its display location out
    /// of the version used for reminders and the signal used for alerts.
    fileprivate func inboxDetail(opening: String) -> String {
        var location = path.components(separatedBy: .newlines).joined(separator: " ")
        if let range = lines ?? originalLines {
            location += ":\(range.lowerBound)"
            if range.lowerBound != range.upperBound {
                location += "–\(range.upperBound)"
            }
            if lines == nil {
                location += " (original)"
            }
        }

        // Two threads can share a line. Include a short preview of the first
        // published message. Bound the work even for long combining sequences.
        let limit = 96
        let prefix = opening.unicodeScalars.prefix(limit)
        var preview = String(prefix).split(whereSeparator: \.isWhitespace).joined(separator: " ")
        if prefix.endIndex != opening.endIndex {
            preview += "…"
        }
        return preview.isEmpty ? location : location + " · " + preview
    }
}

/// Every open stack member must still match the exact metadata captured in
/// the verified ordering. A retarget, unknown parent or split leaves each PR
/// reachable on its own until the new membership can be verified.
struct InboxStack {
    let id: String
    let position: Int

    static func groups(
        repository: PullRepository,
        open: [PullSummary],
        details: [Int: InboxDetail],
    ) throws -> [Int: Self] {
        var groups = [Int: Self]()
        var conflicts = Set<Int>()
        for detail in details.values
            where detail.failed == nil && !detail.inaccessible && detail
            .stackIssue == nil && !detail.stack.isEmpty
        {
            let members = detail.stack.filter { $0.state == "OPEN" }
            guard members.allSatisfy({ member in
                guard open.contains(member) else { return false }
                guard let observed = details[member.id.number] else { return true }
                guard !observed.inaccessible, observed.failed == nil, observed.stackIssue == nil
                else { return false }
                // A PR can leave a stack without changing its title, base or head.
                // Keep conflicting membership reads separate until they agree.
                guard observed.membershipChecked != nil else { return true }
                return observed.stack.filter { $0.state == "OPEN" } == members
            }) else { continue }
            let id = try inboxDigest([repository.registration.uuidString] + members
                .map { String($0.id.number) })
            for (index, member) in members.enumerated() {
                let number = member.id.number
                if let existing = groups[number], existing.id != id {
                    conflicts.insert(number)
                }
                groups[number] = Self(id: id, position: index)
            }
        }
        if !conflicts.isEmpty {
            return [:]
        }
        return groups
    }
}

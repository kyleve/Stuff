import Foundation
import MrReviewAPI

struct BatchItem: Identifiable, Equatable {
    let id: String
    let assignment: String
    let record: DiscussionItem
    let label: String
    let body: String
    let started: Bool
}

/// Pin what the reviewer can inspect. The checkout also compares every input
/// under its lock when the agent opens the copied reference and publishes.
struct BatchInputs: Equatable {
    struct Record: Identifiable, Equatable {
        let id: DiscussionItem
        let label: String
        let events: [DiscussionEvent]
    }

    let discussionDigest: String
    let guidanceDigest: String
    let worktree: UUID?
    let series: String
    let registration: String?
    let draft: String
    let history: String?
    let latest: [String: String]
    let items: [BatchItem]
    let interrupted: [String]
    let issues: [String]
    let records: [Record]

    init(summary: ReviewSummary, discussion: ReviewDiscussion) {
        worktree = summary.worktree
        series = summary.series
        registration = summary.seriesIdentity
        draft = summary.digest
        history = summary.historyDigest
        discussionDigest = discussion.digest
        guidanceDigest = discussion.guidanceDigest
        let mismatch = summary.discussionDigest != discussionDigest || summary
            .guidanceDigest != guidanceDigest
        issues =
            (mismatch ?
                ["The loaded discussion differs from the library. Refresh both before copying."] :
                []) +
            discussion.issues + [
                summary.issue,
                summary.historyIssue,
                summary.discussionIssue,
            ]
            .compactMap(\.self)
        var versions: [String: String] = [:]
        var pending: [BatchItem] = []
        var warnings: [String] = []
        var records: [Record] = []
        for thread in discussion.threads {
            versions[thread.id] = thread.latest
            records.append(Record(
                id: .thread(thread.id),
                label: thread.label,
                events: thread.events,
            ))
            if thread.editsNeedReview {
                warnings.append(thread.label)
            }
            for request in thread.pending where request.handler == .batch {
                let message = thread.events.first { $0.id == request.id }
                pending.append(BatchItem(
                    id: request.id,
                    assignment: request.assignmentID,
                    record: .thread(thread.id),
                    label: thread.anchor.page,
                    body: message?.body ?? "Missing request text",
                    started: request.started,
                ))
            }
        }
        for note in discussion.guidance {
            versions[note.id] = note.latest
            records.append(Record(id: .note(note.id), label: note.label, events: note.events))
            if note.editsNeedReview {
                warnings.append(note.label)
            }
            for request in note.pending where request.handler == .batch {
                let wording = note.events.first { $0.id == request.openingID }
                pending.append(BatchItem(
                    id: request.id,
                    assignment: request.assignmentID,
                    record: .note(note.id),
                    label: "Guidance edit · " +
                        (wording?.guidance?.scope.label ?? "Unknown scope"),
                    body: wording?.body ?? "Missing guidance text",
                    started: request.started,
                ))
            }
        }
        latest = versions
        items = pending
        interrupted = warnings
        self.records = records
    }
}

struct BatchPreview: Identifiable {
    let inputs: BatchInputs
    let selected: Set<String>
    let batch: ReviewBatch
    var id: String {
        batch.id
    }

    var problems: [String] {
        var result = inputs.issues + batch.issues
        if inputs.registration == nil || batch.branch.isEmpty || batch.id.isEmpty {
            result.append("Check the registered checkout and branch.")
        }
        if batch.registration != inputs.registration || batch.draftDigest != inputs.draft ||
            batch.historyDigest != inputs.history || batch.discussionDigest != inputs
            .discussionDigest ||
            batch.guidanceDigest != inputs.guidanceDigest
        {
            result
                .append("The checkout, plan, history or review changed. Refresh and preview again.")
        }
        if inputs.latest != batch.latestEvents || Set(batch.requestIDs) != selected ||
            !selected.isSubset(of: inputs.items.map(\.id))
        {
            result
                .append(
                    "The Mac has different discussion or assignments. Refresh and preview again.",
                )
        }
        if !inputs.interrupted
            .isEmpty
        {
            result.append("Review interrupted edits before publication.")
        }
        return result
    }

    func request(current: BatchInputs?) -> String? {
        guard current == inputs, problems.isEmpty,
              let text = batch.handoff(series: inputs.series) else { return nil }
        return Self.handoff(text, worktree: inputs.worktree)
    }

    static func handoff(_ text: String, worktree: UUID?) -> String {
        guard let worktree else { return text }
        return "Use worktree \(worktree.uuidString) on the mini. Run mr-review worktree list there to find its checkout path.\n\n" +
            text
    }
}

import Foundation
import MrReviewAPI

public struct BatchInspection: Codable, Sendable {
    public let batch: ReviewBatch
    public let assignments: [DiscussionRequest]
    public let previewDraft: String
    public let previewRevisions: [String]
    public let current: ReviewScope
}

private struct BatchPrefix: Codable {
    let count: Int
    let digest: String
}

private struct SavedBatch: Codable {
    let head: String?
    let batch: ReviewBatch
    let registration: String
    let draft: String
    let revisions: [String]
    let files: [String: String]
    let prefixes: [String: BatchPrefix]
    let assignments: [DiscussionRequest]
}

extension ReviewScope {
    fileprivate var requests: [DiscussionRequest] {
        discussion.threads.flatMap(\.pending) + discussion.guidance.flatMap(\.pending)
    }

    fileprivate var interrupted: Bool {
        discussion.threads.contains(where: \.editsNeedReview) || discussion.guidance
            .contains(where: \.editsNeedReview)
    }
}

/// A private request freezes the original file prefixes and selected assignments.
/// A subsequent append belongs to this pass only when the writer recorded its
/// exact bytes privately before installation. This works after a lost receipt
/// without trusting a batch label inside a checkout file.
private struct BatchStore {
    let directory: FileTree
    let saved: SavedBatch

    static func folder(_ id: String) throws -> String {
        guard RevisionEntry.validID(id)
        else { throw DiscussionError.invalid("Invalid batch reference.") }
        return "mr-review-batch-" + id
    }

    init(admin: FileTree, id: String) throws {
        directory = try admin.directory(Self.folder(id))
        saved = try JSONDecoder().decode(
            SavedBatch.self,
            from: directory.read("request.json", limit: SeriesMap.maxSeries),
        )
        guard saved.batch.id == id
        else { throw DiscussionError.conflict("Batch reference changed.") }
    }

    private func permit(_ event: DiscussionEvent) throws -> String {
        try Identity.digest(discussionJSON(event))
    }

    func authorize(_ event: DiscussionEvent) throws {
        let name = try permit(event)
        if try !directory.exists(name, directory: false) {
            try directory.writeNew(name, bytes: Data())
            try directory.syncDirectory()
        }
    }

    func owns(_ event: DiscussionEvent) throws -> Bool {
        try directory.isRegular(permit(event))
    }

    func inspect(
        _ current: ReviewScope,
        root: FileTree,
        publishing: Bool = true,
    ) throws -> BatchInspection {
        guard current.registration == saved.registration else {
            throw DiscussionError.conflict("This request belongs to another checkout or branch.")
        }
        var issues = current.draft.issues
        if publishing,
           current.interrupted
        {
            issues.append("Reconcile interrupted edits before publication.")
        }
        if current.draft.digest != saved.draft || current.revisions != saved.revisions {
            issues
                .append(
                    "Plan or history changed. Review the new comparison and request a fresh batch.",
                )
        }
        let index = try DiscussionIndex(root: root, series: current.series)
        try index.requireValid()
        let paths = Set(index.sortedFiles.map(\.record.path))
        if paths != Set(saved.prefixes.keys)
            || current.files.filter({ !paths.contains($0.key) }) != saved.files
            .filter({ !paths.contains($0.key) })
        {
            issues.append("Files changed outside the requested pass. Refresh the preview.")
        }
        for file in index.sortedFiles {
            let path = file.record.path
            guard let prefix = saved.prefixes[path], prefix.count > 0,
                  Identity.digest(file.bytes.prefix(prefix.count)) == prefix.digest,
                  let latest = saved.batch.latestEvents[file.record.id],
                  let end = file.record.events.firstIndex(where: { $0.id == latest })
            else {
                issues.append("Review the changed prefix of \(path).")
                continue
            }
            for event in file.record.events.dropFirst(end + 1) where try !owns(event) {
                issues
                    .append(
                        "Leave later arrival \(event.id) in \(path) local and request fresh review.",
                    )
            }
        }
        let batch = ReviewBatch(
            id: saved.batch.id,
            fingerprint: saved.batch.fingerprint,
            requestIDs: saved.batch.requestIDs,
            latestEvents: saved.batch.latestEvents,
            issues: issues,
            branch: saved.batch.branch,
            files: saved.batch.files,
            removedInputs: saved.batch.removedInputs,
            registration: saved.batch.registration,
            draftDigest: saved.batch.draftDigest,
            historyDigest: saved.batch.historyDigest,
            discussionDigest: saved.batch.discussionDigest,
            guidanceDigest: saved.batch.guidanceDigest,
        )
        return BatchInspection(
            batch: batch,
            assignments: saved.assignments,
            previewDraft: saved.draft,
            previewRevisions: saved.revisions,
            current: current,
        )
    }

    func validate(_ action: DiscussionAction, current: ReviewScope, root: FileTree) throws {
        let id: String
        switch action {
            case let .reply(_, request, _, _, _), let .startEdit(_, request, _), let .evidence(
                _,
                _,
                _,
                request?,
            ):
                id = request
            default: throw DiscussionError
            .forbidden(
                "Only explicit batch answers, edit starts and requested evidence are allowed.",
            )
        }
        guard let selected = saved.assignments.first(where: { $0.id == id }),
              let live = current.requests.first(where: { $0.id == id }),
              live.assignmentID == selected.assignmentID, live.openingID == selected.openingID,
              live.handler == .batch
        else {
            throw DiscussionError.conflict("This assignment is outside the current batch.")
        }
        let report = try inspect(current, root: root, publishing: false)
        guard report.batch.issues.isEmpty
        else { throw DiscussionError.conflict(report.batch.issues.joined(separator: "\n")) }
    }
}

extension PlanLibrary {
    public func previewBatch(
        series: String,
        requestIDs: [String]? = nil,
        publishedInputs: [String: String] = [:],
        publishedHead: String? = nil,
    ) throws -> ReviewBatch {
        let transaction = try DiscussionTransaction(library: self, series: series)
        defer { withExtendedLifetime(transaction) {} }
        let current = try scope(series: series, transaction: transaction)
        let available = current.requests.filter { $0.handler == .batch }
        let selected = Set(requestIDs ?? available.map(\.id))
        let assignments = available.filter { selected.contains($0.id) }
        guard assignments.count == selected.count,
              requestIDs == nil || requestIDs?.count == selected.count
        else {
            throw DiscussionError.conflict("Select distinct outstanding batch items.")
        }
        let id = UUID().uuidString.lowercased()
        let head = try String(decoding: transaction.admin.read("HEAD", limit: 8192), as: UTF8.self)
            .trimmingCharacters(in: .newlines)
        let prefix = "ref: refs/heads/"
        let branch = head.hasPrefix(prefix) ? String(head.dropFirst(prefix.count)) : head
        let batch = try ReviewBatch(
            id: id,
            fingerprint: current.fingerprint,
            requestIDs: selected.sorted(),
            latestEvents: current.latestEvents,
            issues: current.draft.issues +
                (current
                    .interrupted ?
                    ["Reconcile interrupted edits before publication."] : []),
            branch: branch,
            files: current.files.keys.sorted(),
            removedInputs: deletedInputs(
                series: series,
                published: publishedInputs,
                current: current,
            ),
            registration: current.registration,
            draftDigest: current.draft.digest,
            historyDigest: current.historyDigest,
            discussionDigest: current.discussion.digest,
            guidanceDigest: current.discussion.guidanceDigest,
        )
        var prefixes: [String: BatchPrefix] = [:]
        let index = try DiscussionIndex(root: transaction.root, series: series)
        try index.requireValid()
        for file in index.sortedFiles {
            prefixes[file.record.path] = BatchPrefix(
                count: file.bytes.count,
                digest: Identity.digest(file.bytes),
            )
        }
        let saved = SavedBatch(
            head: publishedHead,
            batch: batch,
            registration: current.registration,
            draft: current.draft.digest,
            revisions: current.revisions,
            files: current.files,
            prefixes: prefixes,
            assignments: assignments,
        )
        let directory = try transaction.admin.createDirectory(
            BatchStore.folder(id),
            exclusive: true,
        )
        try directory.writeNew("request.json", bytes: discussionJSON(saved))
        try directory.syncDirectory()
        try transaction.admin.syncDirectory()
        guard try scope(series: series, transaction: transaction).fingerprint == current
            .fingerprint
        else {
            throw DiscussionError.conflict("Inputs changed during preview. Review again.")
        }
        return batch
    }

    public func inspectBatch(series: String, requestID: String) throws -> BatchInspection {
        try withReviewScope(series: series) { current in
            let store = try BatchStore(admin: FileTree(root: checkout.git), id: requestID)
            return try store.inspect(current, root: directory(series: series))
        }
    }

    /// Recheck the private preview before giving the original agent a turn.
    /// A partial pass requires reconciliation, even if the remaining items look unchanged.
    public func validateBatchDispatch(
        series: String,
        requestID: String,
        head: String?,
        reserve: Bool,
    ) throws -> ReviewBatch {
        try withReviewScope(series: series) { current in
            let store = try BatchStore(admin: FileTree(root: checkout.git), id: requestID)
            let report = try store.inspect(current, root: directory(series: series))
            guard store.saved.head == head, report.batch.issues.isEmpty,
                  report.batch.latestEvents == current.latestEvents
            else {
                throw DiscussionError
                    .conflict(
                        "The reviewed batch changed. Inspect a new preview before sending it.",
                    )
            }
            // An interrupted agent may already have edited files. Keep this
            // receipt with the request across app resets and changed bindings.
            let marker = "acp-dispatched"
            guard try !store.directory.exists(marker, directory: false) else {
                throw DiscussionError
                    .conflict(
                        "This batch may already have been sent. Inspect Codex and the checkout before requesting another preview.",
                    )
            }
            if reserve {
                try store.directory.writeNew(marker, bytes: Data())
                try store.directory.syncDirectory()
            }
            return report.batch
        }
    }

    public func applyBatch(
        series: String,
        requestID: String,
        mutation: DiscussionMutation,
        agent: String,
    ) throws -> DiscussionReceipt {
        let store = try BatchStore(admin: FileTree(root: checkout.git), id: requestID)
        guard try seriesIdentity(series: series) == store.saved.registration else {
            throw DiscussionError.conflict("This request belongs to another checkout or branch.")
        }
        let receipt = try apply(
            series: series,
            mutation: mutation,
            actor: .agent(agent),
            validate: { current in
                try store.validate(
                    mutation.action,
                    current: current,
                    root: directory(series: series),
                )
            },
            beforeInstall: { _, _, event in
                try store.authorize(event)
            },
        )
        if receipt.replayed {
            let transaction = try DiscussionTransaction(library: self, series: series)
            defer { withExtendedLifetime(transaction) {} }
            let index = try DiscussionIndex(root: transaction.root, series: series)
            guard let event = index.files[receipt.recordID]?.record.events
                .first(where: { $0.id == receipt.eventID }),
                try store.owns(event)
            else { throw DiscussionError.conflict("That operation belongs to another pass.") }
        }
        return receipt
    }

    public func withBatchForPublication<Result>(
        series: String,
        requestID: String,
        head: String? = nil,
        _ body: (ReviewScope, ReviewBatch) throws -> Result,
    ) throws
        -> Result
    {
        try withReviewScope(series: series) { current in
            let store = try BatchStore(admin: FileTree(root: checkout.git), id: requestID)
            guard store.saved.head == head else {
                throw DiscussionError
                    .conflict(
                        "The branch advanced since preview. Review the outgoing commits and request a fresh batch.",
                    )
            }
            let report = try store.inspect(current, root: directory(series: series))
            guard report.batch.issues.isEmpty
            else { throw DiscussionError.conflict(report.batch.issues.joined(separator: "\n")) }
            let outstanding = Set(current.requests.map(\.id)).intersection(report.batch.requestIDs)
            guard outstanding.isEmpty
            else {
                throw DiscussionError
                    .conflict("Answer the selected items before publishing this pass.")
            }
            return try body(current, report.batch)
        }
    }
}

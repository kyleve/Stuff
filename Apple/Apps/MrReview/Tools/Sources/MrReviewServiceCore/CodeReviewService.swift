import Foundation
import MrReviewAPI

/// A persisted intent needs recovery only after its own writer stops.
/// Reading or reconciling another operation on the same PR cannot hide it.
enum CodeActivity: Equatable {
    case inspect
    case submit(UUID)
    case thread(UUID)
}

extension Library {
    func questions(_ record: CodeJournal) -> [CodeExchange] {
        record.questions.map { entry in
            if entry.issue == nil, entry.answer == nil, codeTasks[entry.id] == nil {
                return CodeExchange(
                    question: entry.question,
                    answer: nil,
                    issue: "The answer was interrupted. Ask again to start a new request.",
                )
            }
            return entry
        }
    }

    static func codeKey(_ repository: PullRepository, _ number: Int) -> String {
        "pull/" + repository.registration.uuidString + "/" + String(number)
    }

    func codeJournal(_ key: String) -> CodeJournal {
        state.code?[key] ?? CodeJournal()
    }

    func saveCode(_ key: String, _ journal: CodeJournal, announce: Bool = true) throws {
        guard state.code?[key] != journal else { return }
        var next = state
        if next.code == nil {
            next.code = [:]
        }
        next.code?[key] = journal
        try store.save(next)
        notify(changed: announce, resource: .pulls)
    }

    /// A discussion read can discover an account change while the GitHub
    /// access lease is still valid. Recheck the original registration after
    /// success and failure, before a caller can fall back to saved feedback.
    func checkedDiscussion<Value: Sendable>(
        _ source: PullRepository,
        id: PullID,
        token: String?,
        read: @escaping @Sendable (GitHubDiscussion) throws -> Value,
    ) async throws -> Value {
        let client = discussionClient
        let result: Result<Value, any Error>
        do { result = try await .success(codeWork.run { try read(client) }) }
        catch {
            handleDenial(error, source: source)
            result = .failure(error)
        }
        guard try pullSource(id: id, token: token) == source else { throw Access.stale }
        return try result.get()
    }

    private func codeFeedback(
        _ enabled: EnabledRepository,
        id: PullID,
        token: String,
    ) async throws -> CodeFeedback {
        try await checkedDiscussion(enabled.source, id: id, token: token) { client in
            try client.read(enabled, number: id.number)
        }
    }

    private func checkedAnchor(
        _ anchor: CodeAnchor,
        source: PullRepository,
        token: String,
    ) async throws {
        let target = anchor.target
        guard target.registration == source.registration,
              anchor.quote.utf8.count <= 16384 else { throw Access.invalid }
        try await checkedPull(target.id, source, token) { files in
            let pin = try files.read(target.comparison, id: target.id)
            guard let file = pin.diff.files.first(where: { $0.id == target.fileID }),
                  anchor.commit == (anchor.side == .old ? pin.diff.mergeBase : pin.diff.head)
            else { throw Access.stale }
            guard let side = anchor.side, let lines = anchor.lines else {
                guard anchor.side == nil, anchor.lines == nil,
                      anchor.quote.isEmpty else { throw Access.invalid }
                guard file.path.utf8.elementsEqual(anchor.path.utf8) else { throw Access.stale }
                return
            }
            guard lines.lowerBound > 0, lines.upperBound - lines.lowerBound < 200,
                  let blob = file[side],
                  blob.rawPath == Data(blob.path.utf8) else { throw Access.invalid }
            guard blob.rawPath.elementsEqual(anchor.path.utf8) else { throw Access.stale }
            let bytes = try files.git.blob(commit: anchor.commit, path: blob.path)
            var rows = bytes.split(separator: 10, omittingEmptySubsequences: false)
            if bytes.isEmpty || bytes.last == 10 {
                rows.removeLast()
            }
            guard lines.upperBound <= rows.count else { throw Access.invalid }
            let quote = rows[(lines.lowerBound - 1) ..< lines.upperBound].map { row in
                String(decoding: row.last == 13 ? row.dropLast() : row[...], as: UTF8.self)
            }.joined(separator: "\n")
            guard quote.utf8.elementsEqual(anchor.quote.utf8) else { throw Access.stale }
        }
    }

    func code(
        _ destination: PullDestination,
        operation: CodeOperation,
        token: String,
    ) async throws -> Data {
        let id = destination.id
        let source = try await verifyPullAccess(id: id, token: token)
        guard source.registration == destination.registration,
              let enabled = state.pulls?.repositories[source.name.lowercased()]
        else { throw Access.stale }
        let key = Self.codeKey(source, id.number)
        let lane = Self.deliveryLane(enabled, id.number)
        let pin = try await checkedPull(id, source, token) { try $0.read(
            destination.comparison,
            id: id,
        ) }
        let review = pin.review(source: source, comparison: destination.comparison, plans: [])
        let encoder = JSONEncoder()
        let client = discussionClient
        func workspace() throws -> Data {
            guard try pullSource(id: id, token: token) == source else { throw Access.stale }
            let record = codeJournal(key)
            var snapshot = CodeWorkspace(
                drafts: record.drafts.values
                    .sorted { $0.version.uuidString < $1.version.uuidString },
                origins: codeOrigins(pin, source: source).map(\.0),
                questions: questions(record),
                feedback: record.feedback,
                issue: retiredHolds(enabled, id.number).isEmpty ? record.issue :
                    "An earlier registration has an unfinished GitHub review. Inspect it on the mini with code-recover before submitting.",
                submissions: record.submissions,
                actions: record.actions,
            )
            snapshot.captureOrder = nextDiscussionOrder()
            snapshot.originComparison = destination.comparison
            return try encoder.encode(snapshot)
        }
        switch operation {
            case let .save(draft):
                guard draft.anchor.target.id == id,
                      draft.anchor.target.comparison == destination.comparison
                else { throw Access.stale }
                try await checkedAnchor(draft.anchor, source: source, token: token)
                var record = codeJournal(key)
                try record.save(draft)
                try saveCode(key, record)
            case let .discard(version):
                var record = codeJournal(key)
                try record.discard(version)
                try saveCode(key, record)
            case let .ask(question):
                guard question.anchor.target.id == id,
                      question.anchor.target.comparison == destination.comparison
                else { throw Access.stale }
                try await checkedAnchor(question.anchor, source: source, token: token)
                try await askCode(question, source: source, token: token)
            case .read:
                if codeBusy[lane] == nil {
                    codeBusy[lane] = .inspect
                    defer { codeBusy[lane] = nil }
                    do {
                        let feedback = try await codeFeedback(enabled, id: id, token: token)
                        var record = codeJournal(key)
                        // Other windows need new replies and cleared errors.
                        // Waking them for a timestamp alone causes a read loop.
                        let changed = record.issue != nil ||
                            !CodeFeedback.sameDiscussion(record.feedback, feedback)
                        record.feedback = feedback
                        record.issue = nil
                        try saveCode(key, record, announce: changed)
                    } catch {
                        guard try pullSource(id: id, token: token) == source
                        else { throw Access.stale }
                        var record = codeJournal(key)
                        record.issue = "GitHub discussion is incomplete or unavailable. Refresh before acting."
                        try saveCode(key, record)
                    }
                }
            case let .preview(versions):
                let drafts = try codeJournal(key).selected(versions)
                guard drafts.allSatisfy({ $0.anchor.target.comparison == destination.comparison })
                else { throw Access.stale }
                let feedback = try await codeFeedback(enabled, id: id, token: token)
                let preview = try await checkedDiscussion(source, id: id, token: token) { client in
                    try client.preview(
                        source: enabled,
                        review: review,
                        feedback: feedback,
                        drafts: drafts,
                    )
                }
                guard try codeJournal(key).selected(versions) == drafts else { throw Access.stale }
                var record = codeJournal(key)
                record.previews = Array((record.previews + [preview]).suffix(12))
                try saveCode(key, record)
                return try encoder.encode(preview)
            case let .submit(operationID, preview):
                guard client.writesEnabled, preview.comparison == destination.comparison,
                      codeBusy[lane] == nil else { throw Access.stale }
                codeBusy[lane] = .submit(operationID)
                defer {
                    codeBusy[lane] = nil
                    notify(changed: true, resource: .pulls)
                }
                var record = codeJournal(key)
                guard retiredHolds(enabled, id.number).isEmpty else { throw Access.stale }
                if let existing = record.submissions.first(where: { $0.id == operationID }) {
                    guard try existing.preview.matchesExactly(preview) else { throw Access.stale }
                    if existing.stage == .submitted {
                        return try workspace()
                    }
                } else {
                    guard try record.previews.contains(where: { try $0.matchesExactly(preview) }),
                          try record.selected(preview.drafts.map(\.version)) == preview.drafts,
                          !record.submissions.contains(where: \.holdsDrafts)
                    else { throw Access.stale }
                    record.previews.removeAll()
                    record.submissions.append(CodeSubmission(id: operationID, preview: preview))
                    try saveCode(key, record)
                }
                try await deliver(
                    operationID,
                    key: key,
                    enabled: enabled,
                    review: review,
                    token: token,
                )
            case let .confirmDiscard(operationID):
                guard codeBusy[lane] == nil else { throw Access.stale }
                codeBusy[lane] = .inspect
                defer { codeBusy[lane] = nil }
                guard let original = codeJournal(key).submissions
                    .first(where: { $0.id == operationID }) else { throw Access.missing }
                let confirmed = try await checkedDiscussion(
                    source,
                    id: id,
                    token: token,
                ) { client in
                    try client.confirmDiscard(original, source: enabled)
                }
                var record = codeJournal(key)
                guard let i = record.submissions.firstIndex(of: original)
                else { throw Access.stale }
                record.submissions[i] = confirmed
                try saveCode(key, record)
            case let .reconcile(operationID):
                guard codeBusy[lane] == nil else { throw Access.stale }
                codeBusy[lane] = .inspect
                defer { codeBusy[lane] = nil }
                let feedback = try await codeFeedback(enabled, id: id, token: token)
                var record = codeJournal(key)
                if let i = record.submissions.firstIndex(where: { $0.id == operationID }) {
                    record.submissions[i].reconcile(feedback)
                    record.consumePublished()
                } else if let i = record.actions.firstIndex(where: { $0.id == operationID }) {
                    record.actions[i].reconcile(feedback)
                } else {
                    throw Access.missing
                }
                record.feedback = feedback
                try saveCode(key, record)
            case let .thread(operationID, thread, resolve):
                guard client.writesEnabled,
                      codeBusy[lane] == nil else { throw Access.stale }
                codeBusy[lane] = .thread(operationID)
                defer {
                    codeBusy[lane] = nil
                    notify(changed: true, resource: .pulls)
                }
                if codeJournal(key).actions
                    .contains(where: { $0.id == operationID })
                {
                    return try workspace()
                }
                let fresh = try await codeFeedback(enabled, id: id, token: token)
                guard fresh.scope.head == pin.diff.head, fresh.scope.base == pin.diff.base,
                      codeJournal(key).feedback?.threads.contains(thread) == true
                else { throw Access.stale }
                var action = CodeThreadAction(
                    id: operationID,
                    scope: fresh.scope,
                    thread: thread,
                    resolve: resolve,
                )
                guard let intent = try action.prepare(fresh) else { throw Access.stale }
                var record = codeJournal(key)
                record.actions.append(action)
                _ = try await commitAndDispatch(
                    intent,
                    journal: record,
                    enabled: enabled,
                    id: id,
                    token: token,
                )
                guard try pullSource(id: id, token: token) == enabled.source
                else { throw Access.stale }
                let after = try await codeFeedback(enabled, id: id, token: token)
                record = codeJournal(key)
                guard let i = record.actions.firstIndex(where: { $0.id == operationID })
                else { throw Access.stale }
                record.actions[i].reconcile(after)
                record.feedback = after
                try saveCode(key, record)
        }
        return try workspace()
    }

    /// Cancellation observed at the final check leaves the previous stage intact.
    /// After that check, a successful save hands the write to the worker even
    /// if the caller cancels concurrently.
    private func commitAndDispatch(
        _ intent: CodeWrite,
        journal: CodeJournal,
        enabled: EnabledRepository,
        id: PullID,
        token: String,
    ) async throws -> CodeAcknowledgement {
        let client = discussionClient
        let activity: CodeActivity = switch intent {
            case let .create(operation, _), let .add(operation, _, _), let .submit(operation, _):
                .submit(operation)
            case let .resolve(operation, _, _):
                .thread(operation)
        }
        try Task.checkCancellation()
        guard try pullSource(id: id, token: token) == enabled.source,
              codeBusy[Self.deliveryLane(enabled, id.number)] == activity
        else { throw Access.stale }
        try saveCode(Self.codeKey(enabled.source, id.number), journal)
        do {
            return try await PullWork().run { try client.perform(intent) }
        } catch {
            handleDenial(error, source: enabled.source)
            throw error
        }
    }

    private func deliver(
        _ operation: UUID,
        key: String,
        enabled: EnabledRepository,
        review: PullReview,
        token: String,
    ) async throws {
        let id = review.metadata.summary.id
        while true {
            try Task.checkCancellation()
            var record = codeJournal(key)
            guard let i = record.submissions.firstIndex(where: { $0.id == operation })
            else { throw Access.missing }
            let preview = record.submissions[i].preview
            try await checkedDiscussion(enabled.source, id: id, token: token) { client in
                try client.verifyTargets(source: enabled, review: review, preview: preview)
            }
            let fresh = try await codeFeedback(enabled, id: id, token: token)
            record = codeJournal(key)
            guard preview.drafts.allSatisfy({ record.drafts[$0.version] == $0 })
            else { throw Access.stale }
            let intent = try record.submissions[i].prepare(fresh)
            record.feedback = fresh
            record.consumePublished()
            guard let intent else {
                try saveCode(key, record)
                return
            }
            let ack = try await commitAndDispatch(
                intent,
                journal: record,
                enabled: enabled,
                id: id,
                token: token,
            )
            record = codeJournal(key)
            try record.submissions[i].accept(ack)
            try saveCode(key, record)
            guard try pullSource(id: id, token: token) == enabled.source else { throw Access.stale }
        }
    }
}

extension CodeJournal {
    mutating func consumePublished() {
        for submission in submissions where submission.stage == .submitted {
            for receipt in submission.receipts where receipt.published {
                drafts.removeValue(forKey: receipt.version)
                replaced.insert(receipt.version)
            }
        }
    }
}

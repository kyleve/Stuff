import Foundation
import MrReviewAPI
import OSLog
import SwiftData

/// Private drafts have the same byte and range limits on the mini. Keep a
/// failed local validation editable, without enqueuing an impossible retry.
public enum CodeDraftProblem: Error, Equatable {
    case bodyTooLong
    case sourceTooLong
    case tooManyLines
    case refused(ReviewClientError)

    public static func validation(body: String, anchor: CodeAnchor) -> Self? {
        if body.utf8.count > 60000 {
            return .bodyTooLong
        }
        if anchor.quote.utf8.count > 16384 {
            return .sourceTooLong
        }
        if let lines = anchor.lines,
           lines.lowerBound < 1 || lines.upperBound - lines.lowerBound >= 200
        {
            return .tooManyLines
        }
        return nil
    }
}

private let codeLog = Logger(subsystem: "com.stuff.mrreview", category: "private-drafts")

/// Only private draft saves enter this durable queue. A missing reply to a
/// submission is reconciled against the mini's journal, never replayed here.
@Model
final class PendingCodeText {
    var scope: String
    var version: UUID
    var created: Date
    var bytes: Data
    init(scope: String, draft: CodeDraft, bytes: Data) {
        self.scope = scope
        version = draft.version
        created = .now
        self.bytes = bytes
    }
}

extension CodeDraft {
    fileprivate func replacingParent(with ancestor: UUID?) -> Self {
        Self(
            id: id,
            version: version,
            parent: ancestor,
            anchor: anchor,
            threadID: threadID,
            body: body,
            includesAgentText: includesAgentText,
        )
    }
}

extension DeviceStore {
    func pendingCode(_ scope: String) throws -> [CodeDraft] {
        let request = FetchDescriptor<PendingCodeText>(
            predicate: #Predicate { $0.scope == scope },
            sortBy: [SortDescriptor(\.created)],
        )
        return try modelContext.fetch(request).map { try JSONDecoder().decode(
            CodeDraft.self,
            from: $0.bytes,
        ) }
    }

    func queueCode(_ draft: CodeDraft, scope: String) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let bytes = try encoder.encode(draft)
        try transaction(scope: scope) {
            let version = draft.version
            let query =
                FetchDescriptor<PendingCodeText>(predicate: #Predicate {
                    $0.scope == scope && $0.version == version
                })
            if let existing = try modelContext.fetch(query).first {
                guard existing.bytes == bytes else { throw ReviewClientError.changed }
            } else {
                modelContext.insert(PendingCodeText(scope: scope, draft: draft, bytes: bytes))
            }
        }
    }

    func deliveredCode(_ version: UUID, scope: String) throws {
        try transaction(scope: scope) {
            let query =
                FetchDescriptor<PendingCodeText>(predicate: #Predicate {
                    $0.scope == scope && $0.version == version
                })
            for item in try modelContext.fetch(query) {
                modelContext.delete(item)
            }
        }
    }

    /// The mini never saw the refused versions. Replace them and redirect every
    /// queued sibling in one save, before the first request can lose its reply.
    /// An explicit discard from a stale window must not change an in-flight edit.
    func removeRefusedCode(
        _ draft: CodeDraft,
        refused: Set<UUID>,
        correction: UUID?,
        scope: String,
    ) throws -> (removed: Set<UUID>, replacements: [UUID: CodeDraft]) {
        // A second window can discard a sibling at the same time. Decide
        // which ancestors still have children in the same turn as deletion.
        let queued = try Dictionary(uniqueKeysWithValues: pendingCode(scope)
            .map { ($0.version, $0) })
        guard queued[draft.version] == draft else { throw ReviewClientError.changed }
        var versions: Set = [draft.version]
        var oldest = draft
        while let parent = oldest.parent, refused.contains(parent) {
            // Discard removes only this branch. Another refused edit can
            // still need the common parent to reach its last synced version.
            if correction == nil, queued.values.contains(where: {
                $0.parent == parent && !versions.contains($0.version)
            }) {
                break
            }
            guard let previous = queued[parent], previous.id == draft.id,
                  previous.threadID == draft.threadID,
                  previous.anchor.target == draft.anchor.target,
                  versions.insert(parent).inserted else { throw ReviewClientError.changed }
            oldest = previous
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        var replacements = [UUID: CodeDraft]()
        try transaction(scope: scope) {
            let query =
                FetchDescriptor<PendingCodeText>(predicate: #Predicate { $0.scope == scope })
            let pending = try modelContext.fetch(query)
            guard versions.isSubset(of: pending.map(\.version))
            else { throw ReviewClientError.changed }
            for item in pending {
                if versions.contains(item.version) {
                    modelContext.delete(item)
                    continue
                }
                let child = try JSONDecoder().decode(CodeDraft.self, from: item.bytes)
                guard let parent = child.parent, versions.contains(parent) else { continue }
                guard correction != nil, child.id == oldest.id, child.threadID == oldest.threadID,
                      child.anchor.target == oldest.anchor.target, child.version != oldest.parent
                else { throw ReviewClientError.changed }
                let replacement = child.replacingParent(with: oldest.parent)
                item.bytes = try encoder.encode(replacement)
                replacements[child.version] = replacement
            }
            if let correction, replacements[correction] == nil {
                throw ReviewClientError.changed
            }
        }
        return (versions, replacements)
    }
}

extension DeviceStore {
    /// Publish a response and overlay local drafts in the same actor turn.
    /// Otherwise a save could remove its queue entry between these two reads.
    func codeWorkspace(
        _ destination: PullDestination,
        scope: String,
        response: Data? = nil,
        disconnected: Bool = false,
    ) throws -> CodeWorkspace {
        var remote: CodeWorkspace?
        if let response {
            let result = try JSONDecoder().decode(CodeWorkspace.self, from: response)
            let key = DiscussionKey.code(scope, destination.registration, destination.id.number)
            if accepts(result.captureOrder, for: key) {
                try savePull(
                    response,
                    key: .code(destination.id.number),
                    scope: scope,
                    registration: destination.registration,
                )
                discussionReads[key]?.latest = result.captureOrder
                remote = result
            }
        }
        let value: CodeWorkspace
        if let remote {
            value = remote
        } else if let saved = try savedPull(
            .code(destination.id.number),
            scope: scope,
            registration: destination.registration,
        ) {
            value = try JSONDecoder().decode(CodeWorkspace.self, from: saved.bytes)
        } else {
            // If eviction removed the newer snapshot, never revive an old one.
            guard response == nil else { throw ReviewClientError.superseded }
            value = CodeWorkspace(
                drafts: [],
                origins: [],
                questions: [],
                feedback: nil,
                issue: nil,
                submissions: [],
                actions: [],
            )
        }
        let pending = try pendingCode(scope)
            .filter {
                $0.anchor.target.registration == destination.registration && $0.anchor.target
                    .id == destination.id
            }
        let replaced = Set(pending.compactMap(\.parent))
        var seen = Set<UUID>()
        let drafts = (pending + value.drafts)
            .filter { !replaced.contains($0.version) && seen.insert($0.version).inserted }
        // Two windows can show different PR descriptions. Only offer the
        // conversations verified against this comparison, even on a cache hit.
        let verifiedOrigins = value.originComparison == destination.comparison ||
            (value.originComparison == nil && remote != nil)
        return CodeWorkspace(
            drafts: drafts,
            origins: !disconnected && verifiedOrigins ? value.origins : [],
            questions: value.questions,
            feedback: value.feedback,
            issue: value.issue,
            submissions: value.submissions,
            actions: value.actions,
            unsynced: Set(pending.map(\.version)),
        )
    }
}

extension PullReview {
    var codeDestination: PullDestination {
        PullDestination(
            id: metadata.summary.id,
            registration: repository.registration,
            comparison: diff.id,
            fileID: nil,
            side: nil,
            lines: nil,
        )
    }
}

extension ReviewSession {
    public func unsentCodeText() async throws -> [CodeDraft] {
        guard let grant else { return [] }
        let epoch = generation
        let result = try await store.pendingCode(grant.scope)
        guard epoch == generation else { throw ReviewClientError.superseded }
        return result
    }

    private func codeResponse(
        _ destination: PullDestination,
        _ operation: CodeOperation,
    ) async throws -> CodeWorkspace {
        guard let grant else { throw ReviewClientError.unavailable }
        let epoch = generation
        let key = DiscussionKey.code(grant.scope, destination.registration, destination.id.number)
        await store.beginDiscussion(key)
        defer { Task { await store.finishDiscussion(key) } }
        try validPull(destination.registration, epoch: epoch)
        let bytes = try await pullBytes(
            .code(destination, operation),
            registration: destination.registration,
        )
        let value = try await store.codeWorkspace(destination, scope: grant.scope, response: bytes)
        try validPull(destination.registration, epoch: epoch)
        return value
    }

    private func scheduleCodeDrain(_ grant: Grant, epoch: UUID) {
        if senders.code != nil {
            senders.code?.needsAnotherPass = true
            return
        }
        Task {
            guard generation == epoch else { return }
            do { try await drainCode(grant, epoch: epoch) }
            catch {
                if generation == epoch {
                    await handle(error)
                }
            }
        }
    }

    public func refusal(for draft: CodeDraft) -> CodeDraftProblem? {
        refusedCodeSaves[draft.version]
    }

    private func removeRefusedCode(
        _ draft: CodeDraft,
        correction: UUID?,
        grant: Grant,
        epoch: UUID,
    ) async throws -> [UUID: CodeDraft] {
        try validPull(draft.anchor.target.registration, epoch: epoch)
        let (versions, replacements) = try await store.removeRefusedCode(
            draft,
            refused: Set(refusedCodeSaves.keys),
            correction: correction,
            scope: grant.scope,
        )
        try validPull(draft.anchor.target.registration, epoch: epoch)
        for version in versions {
            refusedCodeSaves[version] = nil
        }
        localCodeRefresh = UUID()
        return replacements
    }

    func drainCode(_ grant: Grant, epoch: UUID) async throws {
        guard generation == epoch else { throw ReviewClientError.superseded }
        let owner = senders
        guard owner.code == nil else { return }
        owner.code = .init()
        defer {
            let repeatDrain = owner.code?.needsAnotherPass == true
            owner.code = nil
            if repeatDrain, generation == epoch {
                scheduleCodeDrain(grant, epoch: epoch)
            }
        }
        var held = Set<UUID>()
        // A discard in another window can clear the refusal while this snapshot
        // is in flight. Never resend that version from the earlier snapshot.
        let refused = Set(refusedCodeSaves.keys)
        let queued = try await store.pendingCode(grant.scope)
        var versions = Dictionary(uniqueKeysWithValues: queued.map { ($0.version, $0) })
        for item in queued {
            var draft = versions[item.version] ?? item
            let target = draft.anchor.target
            guard epoch == generation else { throw ReviewClientError.superseded }
            guard !held.contains(draft.id), !refused.contains(draft.version),
                  pullRegistrations?.contains(target.registration) == true else { continue }
            if let problem = CodeDraftProblem.validation(body: draft.body, anchor: draft.anchor) {
                refusedCodeSaves[draft.version] = problem
                continue
            }
            if let parent = draft.parent, refusedCodeSaves[parent] != nil,
               let rejected = versions[parent]
            {
                let rewritten = try await removeRefusedCode(
                    rejected,
                    correction: draft.version,
                    grant: grant,
                    epoch: epoch,
                )
                versions.merge(rewritten) { _, replacement in replacement }
                guard let corrected = rewritten[draft.version]
                else { throw ReviewClientError.changed }
                draft = corrected
            }
            let destination = PullDestination(
                id: target.id,
                registration: target.registration,
                comparison: target.comparison,
                fileID: target.fileID,
                side: nil,
                lines: nil,
            )
            do {
                _ = try await codeResponse(destination, .save(draft))
            } catch {
                if offline(error) || generation != epoch || Task.isCancelled {
                    throw error
                }
                if let failure = error as? ReviewClientError {
                    switch failure {
                        case .replacedStore, .differentBuild, .rejected, .superseded: throw failure
                        case .changed, .server(400), .server(413), .server(422):
                            codeLog.warning("Private draft refused: \(failure, privacy: .private)")
                            refusedCodeSaves[draft.version] = .refused(failure)
                            continue
                        case .server, .invalidResponse, .unavailable, .storageFormat, .keychain,
                             .invalidCode, .invalidPairing:
                            break
                    }
                }
                // An ambiguous failure may follow a successful save. Keep this
                // exact version ahead of later edits until it is acknowledged.
                held.insert(draft.id)
                continue
            }
            try await store.deliveredCode(draft.version, scope: grant.scope)
            try validPull(target.registration, epoch: epoch)
            localCodeRefresh = UUID()
            pullRefresh = UUID()
        }
    }

    public enum DiscussionRead: Sendable {
        case current(CodeWorkspace)
        case offline(CodeWorkspace, URLError)

        var workspace: CodeWorkspace {
            switch self {
                case let .current(value), let .offline(value, _): value
            }
        }
    }

    /// Connectivity belongs to this read. The saved workspace can have an
    /// independent GitHub problem, or no previous discussion at all.
    public func readDiscussion(_ review: PullReview) async throws -> DiscussionRead {
        guard let grant else { throw ReviewClientError.unavailable }
        let epoch = generation
        let destination = review.codeDestination
        try validPull(destination.registration, epoch: epoch)
        do {
            return try await .current(codeResponse(destination, .read))
        } catch let error as URLError where offline(error) {
            let saved = try await store.codeWorkspace(
                destination,
                scope: grant.scope,
                disconnected: true,
            )
            try validPull(destination.registration, epoch: epoch)
            return .offline(saved, error)
        }
    }

    public func codeWorkspace(_ review: PullReview) async throws -> CodeWorkspace {
        try await readDiscussion(review).workspace
    }

    public func changeCode(
        _ review: PullReview,
        _ operation: CodeOperation,
    ) async throws -> CodeWorkspace {
        guard let grant else { throw ReviewClientError.unavailable }
        let epoch = generation
        let destination = review.codeDestination
        try validPull(destination.registration, epoch: epoch)
        if case .read = operation {
            return try await codeWorkspace(review)
        }
        if case let .save(draft) = operation {
            guard draft.anchor.target.registration == destination.registration,
                  draft.anchor.target.id == destination.id,
                  draft.anchor.target.comparison == destination.comparison
            else { throw ReviewClientError.changed }
            if let problem = CodeDraftProblem.validation(body: draft.body, anchor: draft.anchor) {
                throw problem
            }
            try await store.queueCode(draft, scope: grant.scope)
            try validPull(destination.registration, epoch: epoch)
            localCodeRefresh = UUID()
            scheduleCodeDrain(grant, epoch: epoch)
        } else if case let .discard(version) = operation, refusedCodeSaves[version] != nil {
            let queued = try await store.pendingCode(grant.scope)
            guard let draft = queued.first(where: { $0.version == version }),
                  draft.anchor.target.id == destination.id,
                  draft.anchor.target.registration == destination.registration
            else { throw ReviewClientError.changed }
            _ = try await removeRefusedCode(
                draft,
                correction: nil,
                grant: grant,
                epoch: epoch,
            )
        } else {
            return try await codeResponse(destination, operation)
        }
        // The durable queue owns the text before the editor advances.
        let value = try await store.codeWorkspace(destination, scope: grant.scope)
        try validPull(destination.registration, epoch: epoch)
        return value
    }

    public func previewCode(_ review: PullReview, versions: [UUID]) async throws -> CodePreview {
        let dest = review.codeDestination
        let data = try await pullBytes(
            .code(dest, .preview(versions)),
            registration: dest.registration,
        )
        return try JSONDecoder().decode(CodePreview.self, from: data)
    }
}

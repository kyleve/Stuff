import Foundation
import MrReviewAPI
import SwiftData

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
        let bytes = try await pullBytes(
            .code(destination, operation),
            registration: destination.registration,
        )
        let value = try JSONDecoder().decode(CodeWorkspace.self, from: bytes)
        try await store.savePull(
            bytes,
            key: .code(destination.id.number),
            scope: grant.scope,
            registration: destination.registration,
        )
        try validPull(destination.registration, epoch: epoch)
        return value
    }

    private func scheduleCodeDrain(_ grant: Grant, epoch: UUID) {
        if sendingCode {
            anotherCodeDrain = true; return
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

    func drainCode(_ grant: Grant, epoch: UUID) async throws {
        guard !sendingCode else { return }
        sendingCode = true
        defer {
            sendingCode = false
            if anotherCodeDrain, generation == epoch {
                anotherCodeDrain = false
                scheduleCodeDrain(grant, epoch: epoch)
            }
        }
        var held = Set<UUID>()
        for draft in try await store.pendingCode(grant.scope) {
            let target = draft.anchor.target
            guard epoch == generation else { throw ReviewClientError.superseded }
            guard !held.contains(draft.id),
                  pullRegistrations?.contains(target.registration) == true else { continue }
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
                try await store.deliveredCode(draft.version, scope: grant.scope)
                if generation == epoch {
                    pullRefresh = UUID()
                }
            } catch {
                if let failure = error as? ReviewClientError {
                    switch failure {
                        case .replacedStore, .differentBuild, .rejected: throw failure
                        default: break
                    }
                }
                if offline(error) || generation != epoch {
                    throw error
                }
                held.insert(draft.id)
            }
        }
    }

    public func codeWorkspace(_ review: PullReview) async throws -> CodeWorkspace {
        try await changeCode(review, .read)
    }

    public func changeCode(
        _ review: PullReview,
        _ operation: CodeOperation,
    ) async throws -> CodeWorkspace {
        guard let grant else { throw ReviewClientError.unavailable }
        let epoch = generation
        let destination = review.codeDestination
        try validPull(destination.registration, epoch: epoch)
        let queued: Bool
        if case let .save(draft) = operation {
            guard draft.anchor.target.registration == destination.registration,
                  draft.anchor.target.id == destination.id,
                  draft.anchor.target.comparison == destination.comparison
            else { throw ReviewClientError.changed }
            try await store.queueCode(draft, scope: grant.scope)
            if generation == epoch {
                localCodeRefresh = UUID()
            }
            queued = true
        } else {
            queued = false
        }
        // Never hold the editor behind a GitHub read or a stalled network
        // save. The durable queue owns the text before the editor advances.
        var remote: CodeWorkspace?
        var disconnected = false
        if queued {
            scheduleCodeDrain(grant, epoch: epoch)
        } else {
            do { remote = try await codeResponse(destination, operation) }
            catch {
                guard case .read = operation, offline(error) else { throw error }
                disconnected = true
            }
        }
        let value: CodeWorkspace = if let remote {
            remote
        } else if let saved = try await store.savedPull(
            .code(destination.id.number),
            scope: grant.scope,
            registration: destination.registration,
        ) {
            try JSONDecoder().decode(CodeWorkspace.self, from: saved.bytes)
        } else {
            CodeWorkspace(
                drafts: [],
                origins: [],
                questions: [],
                feedback: nil,
                issue: nil,
                submissions: [],
                actions: [],
            )
        }
        let pending = try await store.pendingCode(grant.scope)
            .filter {
                $0.anchor.target.registration == destination.registration && $0.anchor.target
                    .id == destination.id
            }
        try validPull(destination.registration, epoch: epoch)
        let replaced = Set(pending.compactMap(\.parent))
        var seen = Set<UUID>()
        let drafts = (pending + value.drafts)
            .filter { !replaced.contains($0.version) && seen.insert($0.version).inserted }
        return CodeWorkspace(
            drafts: drafts,
            origins: disconnected ? [] : value.origins,
            questions: value.questions,
            feedback: value.feedback,
            issue: disconnected ? "Showing saved discussion. Reconnect to verify delivery." : value
                .issue,
            submissions: value.submissions,
            actions: value.actions,
            unsynced: Set(pending.map(\.version)),
        )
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

import Foundation
import MrReviewAPI
import SwiftData

@Model
final class DeviceInbox {
    var scope: String
    @Attribute(.externalStorage) var bytes: Data
    init(scope: String, bytes: Data) {
        self.scope = scope; self.bytes = bytes
    }
}

struct InboxQueue: Codable, Sendable {
    var page: InboxPage?
    var sources = Set<UUID>()
    var plans = Set<String>()
    var pending = [InboxRequest]()
    var issues = [UUID: String]()
}

extension InboxRequest {
    var operationID: UUID? {
        switch self {
            case .read: nil
            case let .save(value): value.id
            case let .copied(value): value.id
        }
    }
}

extension DeviceStore {
    private func inboxRow(_ scope: String) throws -> DeviceInbox? {
        try modelContext
            .fetch(FetchDescriptor<DeviceInbox>(predicate: #Predicate { $0.scope == scope })).first
    }

    func inboxQueue(_ scope: String) throws -> InboxQueue {
        guard let row = try inboxRow(scope) else { return InboxQueue() }
        return try JSONDecoder().decode(InboxQueue.self, from: row.bytes)
    }

    func updateInbox(
        _ scope: String,
        _ edit: @Sendable (inout InboxQueue) throws -> Void,
    ) throws -> InboxQueue {
        var queue = try inboxQueue(scope)
        try edit(&queue)
        let data = try JSONEncoder().encode(queue)
        if try inboxRow(scope)?.bytes == data {
            return queue
        }
        try transaction(scope: scope) {
            if let row = try inboxRow(scope) {
                row.bytes = data
            } else {
                modelContext.insert(DeviceInbox(scope: scope, bytes: data))
            }
        }
        return queue
    }
}

extension InboxTarget {
    public func permitted(_ sources: Set<UUID>, plans: Set<String>) -> Bool {
        switch self {
            case let .plan(id), let .batch(id), let .draft(id, _, _, _): plans.contains(id)
            case let .passage(destination): ProgressReview.plan(destination).permitted(
                    sources,
                    plans: plans,
                )
            case let .pull(_, source): sources.contains(source)
            case let .code(target): sources.contains(target.registration)
            case let .bookmark(bookmark): bookmark.location.permitted(sources, plans: plans)
        }
    }
}

extension ReviewSession {
    func presentQueue(_ queue: InboxQueue, epoch: UUID) throws {
        guard generation == epoch else { throw ReviewClientError.superseded }
        pendingInbox = queue.pending
        inboxIssues = queue.issues
    }

    public func retryInboxIssue(_ id: UUID) async throws {
        guard let grant else { throw ReviewClientError.unavailable }
        let epoch = generation
        let queue = try await store.updateInbox(grant.scope) { queue in
            guard queue.issues.removeValue(forKey: id) != nil
            else { throw ReviewClientError.changed }
        }
        try presentQueue(queue, epoch: epoch)
        if let task = readingInbox {
            _ = try? await task.value
        }
        guard generation == epoch else { throw ReviewClientError.superseded }
        _ = try await freshInbox()
    }

    public func dismissInboxIssue(_ id: UUID) async throws {
        guard let grant else { throw ReviewClientError.unavailable }
        let epoch = generation
        let queue = try await store.updateInbox(grant.scope) { queue in
            guard queue.issues.removeValue(forKey: id) != nil
            else { throw ReviewClientError.changed }
            queue.pending.removeAll { $0.operationID == id }
        }
        try presentQueue(queue, epoch: epoch)
    }

    private func transmitInbox(_ grant: Grant, epoch: UUID) async throws {
        guard !sendingInbox else { return }
        sendingInbox = true
        defer { sendingInbox = false }
        while let request = pendingInbox
            .first(where: { $0.operationID.map { inboxIssues[$0] == nil } == true }),
            let id = request.operationID
        {
            guard generation == epoch else { throw ReviewClientError.superseded }
            let issue: String?
            do {
                _ = try await pullBytes(.inbox(request), registration: nil)
                issue = nil
            } catch {
                guard !Task.isCancelled,
                      let problem = error as? ReviewClientError else { throw error }
                switch problem {
                    case .changed, .unavailable, .server(400), .server(403), .server(409):
                        issue = "The item changed. Inspect it before choosing again."
                    case .server, .invalidResponse:
                        // The mini may already have saved this operation. Keep its
                        // identity for retry and continue with unrelated reminders.
                        issue = "The mini could not confirm an inbox change. Retry to check the same request."
                    default: throw error
                }
            }
            guard generation == epoch else { throw ReviewClientError.superseded }
            let queue = try await store.updateInbox(grant.scope) { state in
                if let issue {
                    state.issues[id] = issue
                } else {
                    state.pending.removeAll { $0.operationID == id }
                }
            }
            try presentQueue(queue, epoch: epoch)
        }
    }

    private func readInbox() async throws -> InboxPage {
        var cursor: String?
        var seen = Set<String>()
        var first: InboxPage?
        var rows = [InboxRow]()
        var issues = [String]()
        repeat {
            let data = try await pullBytes(.inbox(.read(after: cursor)), registration: nil)
            let page = try JSONDecoder().decode(InboxPage.self, from: data)
            if let first {
                guard first.revision == page.revision else { throw ReviewClientError.changed }
            } else {
                first = page
            }
            rows.append(contentsOf: page.rows)
            for issue in page.issues where !issues.contains(issue) {
                issues.append(issue)
            }
            cursor = page.next
            if let cursor, !seen.insert(cursor).inserted {
                throw ReviewClientError.invalidResponse
            }
        } while cursor != nil
        guard let first else {
            throw ReviewClientError.invalidResponse
        }
        return InboxPage(
            revision: first.revision,
            next: nil,
            rows: rows,
            refreshed: first.refreshed,
            issues: issues,
            emptySelection: first.emptySelection,
            baselinePending: first.baselinePending,
            pendingDiscussions: first.pendingDiscussions,
            refreshing: first.refreshing,
        )
    }

    func allowedInbox(_ page: InboxPage, offline: Bool) -> InboxPage {
        let sources = pullRegistrations ?? []
        let plans = Set(reviews.map(\.id))
        let rows = page.rows.filter { $0.target.permitted(sources, plans: plans) }
        var issues = page.issues
        if offline {
            issues
                .append(
                    "Offline. Showing the last saved items. Changes await confirmation on the mini.",
                )
        }
        if rows.count != page.rows
            .count
        {
            issues.append("Some destinations need a fresh library check.")
        }
        return InboxPage(
            revision: page.revision,
            next: nil,
            rows: rows,
            refreshed: page.refreshed,
            issues: issues,
            emptySelection: page.emptySelection,
            baselinePending: page.baselinePending,
            pendingDiscussions: page.pendingDiscussions,
            refreshing: page.refreshing,
        )
    }

    /// A poll and several windows can ask for Home at once. They share one
    /// complete read. A save or an access change invalidates an older answer.
    func invalidateInbox() {
        inboxPage = nil
        inboxFailure = nil
        showingSavedInbox = false
        inboxRead = UUID()
        readingInbox?.cancel()
        readingInbox = nil
    }

    /// Diagnostics can mention a source even when it contributed no rows.
    /// Reuse a saved page only while its entire access set is still present.
    func retainedInbox(_ queue: InboxQueue) -> InboxPage? {
        guard let page = queue.page,
              queue.sources.isSubset(of: pullRegistrations ?? []),
              queue.plans.isSubset(of: Set(reviews.map(\.id))) else { return nil }
        return allowedInbox(page, offline: false)
    }

    /// A store request can finish after retirement, even if its task was
    /// cancelled. Check both identities on the same actor turn that shows it.
    func publishInbox(_ page: InboxPage, epoch: UUID, ticket: UUID) throws {
        guard generation == epoch, ticket == inboxRead else { throw ReviewClientError.superseded }
        inboxPage = page
        inboxFailure = nil
        showingSavedInbox = false
    }

    func freshInbox() async throws -> InboxPage {
        guard let grant else { throw ReviewClientError.unavailable }
        if let task = readingInbox {
            return try await task.value
        }
        let epoch = generation
        let ticket = UUID()
        inboxRead = ticket
        let task = Task<InboxPage, Error> {
            defer {
                if inboxRead == ticket {
                    readingInbox = nil
                }
            }
            try await transmitInbox(grant, epoch: epoch)
            let page: InboxPage
            do { page = try await readInbox() }
            catch ReviewClientError.changed { page = try await readInbox() }
            guard generation == epoch,
                  ticket == inboxRead else { throw ReviewClientError.superseded }
            let value = allowedInbox(page, offline: false)
            let sources = pullRegistrations ?? []
            let plans = Set(reviews.map(\.id))
            _ = try await store.updateInbox(grant.scope) { queue in
                queue.page = value
                queue.sources = sources
                queue.plans = plans
            }
            try publishInbox(value, epoch: epoch, ticket: ticket)
            await reconcileAlerts(value, epoch: epoch)
            guard generation == epoch,
                  ticket == inboxRead else { throw ReviewClientError.superseded }
            return value
        }
        readingInbox = task
        do {
            return try await task.value
        } catch {
            if generation == epoch, inboxRead == ticket {
                inboxFailure = error
                showingSavedInbox = inboxPage != nil
            }
            throw error
        }
    }

    public func inbox(_ request: InboxRequest = .read(after: nil)) async throws -> InboxPage {
        guard let grant else { throw ReviewClientError.unavailable }
        let epoch = generation
        if let id = request.operationID {
            let queue = try await store.updateInbox(grant.scope) { queue in
                if let existing = queue.pending.first(where: { $0.operationID == id }) {
                    let encoder = JSONEncoder()
                    encoder.outputFormatting = .sortedKeys
                    guard try encoder.encode(existing) == encoder.encode(request)
                    else { throw ReviewClientError.changed }
                } else {
                    queue.pending.append(request)
                }
            }
            try presentQueue(queue, epoch: epoch)
            // Let a write in flight finish. The next read will drain anything
            // queued after its last check and fetch the confirmed projection.
            if let task = readingInbox {
                _ = try? await task.value
            }
        }
        do {
            guard generation == epoch else { throw ReviewClientError.superseded }
            return try await freshInbox()
        } catch {
            guard offline(error) else { throw error }
            let queue = try await store.inboxQueue(grant.scope)
            guard generation == epoch, let saved = retainedInbox(queue) else { throw error }
            return allowedInbox(saved, offline: true)
        }
    }

    func restrictInbox(_ grant: Grant, epoch: UUID) async throws {
        guard generation == epoch else { throw ReviewClientError.superseded }
        savedListings.removeAll { pullRegistrations?.contains($0.repository.registration) != true }
        inboxAccess = UUID()
        invalidateInbox()
        invalidateAlerts()
        // Even a page with no rows can name a retired source in its diagnostics.
        _ = try await store.updateInbox(grant.scope) { queue in
            queue.page = nil
            queue.sources = []
            queue.plans = []
        }
        guard generation == epoch else { throw ReviewClientError.superseded }
    }
}

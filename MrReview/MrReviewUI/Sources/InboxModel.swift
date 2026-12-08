import Foundation
import MrReviewAPI
import MrReviewCore
import Observation

extension InboxSection {
    var label: String {
        switch self {
            case .owner: "Waiting on me"
            case .ready: "Ready for review"
            case .agent: "Waiting on the agent"
            case .snoozed: "Snoozed"
            case .saved: "Saved drafts"
            case .resume: "Continue reviewing"
            case .activity: "Activity"
        }
    }
}

struct InboxGroup: Identifiable {
    enum ID: Hashable {
        case stack(String)
        case row(String)
    }

    let id: ID
    var rows: [InboxRow]

    static func groups(_ rows: [InboxRow], section: InboxSection, query: String) -> [Self] {
        var result: [Self] = []
        var indices: [ID: Int] = [:]
        for row in rows where row.section == section {
            guard query.isEmpty || [row.title, row.reason, row.source].joined(separator: " ")
                .localizedCaseInsensitiveContains(query) else { continue }
            let key: ID = section == .ready ? row.stackID
                .map(ID.stack) ?? .row(row.id) : .row(row.id)
            if let index = indices[key] {
                result[index].rows.append(row)
            } else {
                indices[key] = result.count; result.append(.init(id: key, rows: [row]))
            }
        }
        for i in result.indices where result[i].rows.count > 1 {
            result[i].rows.sort { ($0.stackPosition ?? .max) < ($1.stackPosition ?? .max) }
        }
        return result
    }
}

extension InboxRow {
    func reminder(_ date: Date?) -> InboxChange {
        .init(rowID: id, version: version, expected: choice, due: date)
    }
}

@MainActor @Observable
final class InboxModel {
    private(set) var page: InboxPage?
    private var privateCode: [CodeDraft] = []
    var problem: String?
    var saving = false
    private(set) var recovering: Set<UUID> = []
    var reminder: InboxRow?
    var alerts = false
    private var reading = UUID()
    private var refreshing = false
    private var again = false

    func rows(_ session: ReviewSession) -> [InboxRow] {
        guard session.paired else { return [] }
        let plans = Set(session.reviews.map(\.id))
        let registrations = session.pullRegistrations ?? []
        let shared = (page?.rows ?? []).filter { $0.target.permitted(registrations, plans: plans) }
        let existing = Set(shared.map(\.target))
        var local: [InboxRow] = []
        for review in session.reviews where !review.paused {
            let box = session.outbox(review.id)
            for draft in box.drafts where box.localVersionIDs.contains(draft.versionID) {
                let target = InboxTarget.draft(
                    reviewID: review.id,
                    draftID: draft.draftID,
                    versionID: draft.versionID,
                    destination: draft.destination,
                )
                guard !existing.contains(target),
                      let form = try? JSONDecoder().decode(
                          DiscussionDraft.self,
                          from: draft.payload,
                      ),
                      form.association.map({ registrations.contains($0.registration) }) ?? true
                else { continue }
                local.append(.init(
                    id: "local-plan-" + draft.versionID,
                    version: draft.versionID,
                    section: .saved,
                    source: review.series,
                    title: review.title,
                    reason: "Private plan draft on this device",
                    target: target,
                ))
            }
        }
        for draft in privateCode where registrations.contains(draft.anchor.target.registration) {
            let pin = draft.anchor.target
            let target = InboxTarget.code(.init(
                id: pin.id,
                registration: pin.registration,
                anchor: draft.anchor,
                draft: draft.version,
            ))
            if shared
                .contains(where: {
                    if case let .code(t) = $0
                        .target
                    {
                        t.registration == pin.registration && t.draft == draft.version
                    } else {
                        false
                    }
                })
            {
                continue
            }
            local.append(.init(
                id: "local-code-" + draft.version.uuidString,
                version: draft.version.uuidString,
                section: .saved,
                source: pin.id.repository,
                title: "#\(pin.id.number) · \(draft.anchor.path)",
                reason: "Private GitHub draft on this device",
                target: target,
            ))
        }
        return local + shared
    }

    func prune(_ session: ReviewSession) {
        reading = UUID()
        let registrations = session.pullRegistrations ?? []
        let plans = Set(session.reviews.map(\.id))
        privateCode.removeAll { !registrations.contains($0.anchor.target.registration) }
        if let page,
           page.rows.contains(where: { !$0.target.permitted(registrations, plans: plans) })
        {
            self.page = nil
            reminder = nil
        }
        requestRefresh(session)
    }

    /// A slow GitHub read can span several hints. Let it finish and coalesce
    /// later hints into one follow-up instead of cancelling each page forever.
    func requestRefresh(_ session: ReviewSession) {
        guard !refreshing else { again = true; return }
        refreshing = true
        Task {
            defer { refreshing = false }
            repeat {
                again = false
                await refresh(session)
            } while again && session.paired
        }
    }

    private func refresh(_ session: ReviewSession) async {
        let id = UUID()
        reading = id
        do {
            let local = try await session.unsentCodeText()
            guard !Task.isCancelled, reading == id else { return }
            privateCode = local
        } catch {
            guard !Task.isCancelled, reading == id else { return }
            privateCode = []
        }
        do {
            let next = try await session.inbox()
            guard !Task.isCancelled, reading == id else { return }
            page = next
            problem = nil
        } catch {
            if !Task.isCancelled, reading == id {
                problem = explanation(error)
            }
        }
    }

    func reminderBlocked(_ row: InboxRow, pending: [InboxRequest]) -> Bool {
        saving || pending.contains { request in
            if case let .save(change) = request {
                return change.rowID == row.id && change.version == row.version
            }
            return false
        }
    }

    func recover(_ session: ReviewSession, id: UUID, retry: Bool) {
        guard recovering.insert(id).inserted else { return }
        Task {
            defer { recovering.remove(id) }
            do {
                if retry {
                    try await session.retryInboxIssue(id)
                } else {
                    try await session.dismissInboxIssue(id)
                }
                requestRefresh(session)
            } catch { problem = explanation(error) }
        }
    }

    func save(_ session: ReviewSession, _ row: InboxRow, due: Date?) {
        guard !reminderBlocked(row, pending: session.pendingInbox) else { return }
        saving = true
        Task {
            defer { saving = false }
            do {
                let next = try await session.inbox(.save(row.reminder(due)))
                reading = UUID()
                page = next
                problem = nil
            } catch { problem = explanation(error) }
        }
    }
}

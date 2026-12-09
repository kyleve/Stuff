import MrReviewAPI
import MrReviewCore
import SFSafeSymbols
import SwiftUI

struct InboxRows: View {
    let rows: [InboxRow]
    let query: String
    let open: (InboxRow) -> Void
    let remind: (InboxRow) -> Void
    let cancel: (InboxRow) -> Void
    var blocked: (InboxRow) -> Bool = { _ in false }
    @State private var collapsed: Set<InboxGroup.ID> = []

    var body: some View {
        ForEach(InboxSection.allCases.filter { $0 != .activity }, id: \.self) { section in
            let groups = InboxGroup.groups(rows, section: section, query: query)
            if !groups.isEmpty {
                Section(section.label) {
                    ForEach(groups) { group in
                        if group.rows.count > 1, let first = group.rows.first {
                            DisclosureGroup(isExpanded: Binding(
                                get: { !collapsed.contains(group.id) },
                                set: { expanded in
                                    if expanded {
                                        collapsed.remove(group.id)
                                    } else {
                                        collapsed.insert(group.id)
                                    }
                                },
                            )) {
                                ForEach(group.rows, content: row)
                            } label: {
                                VStack(alignment: .leading) {
                                    if case let .pull(id, _) = first
                                        .target
                                    {
                                        Text(verbatim: id.repository)
                                    } else {
                                        Text(verbatim: first.source)
                                    }
                                    Text("Stack · \(group.rows.count) pull requests remaining")
                                        .font(.subheadline)
                                }
                            }
                        } else if let item = group.rows.first {
                            row(item)
                        }
                    }
                }
            }
        }
    }

    private func row(_ item: InboxRow) -> some View {
        HStack(alignment: .top) {
            Button { open(item) } label: {
                VStack(alignment: .leading, spacing: 5) {
                    Text(verbatim: item.source).font(.caption).foregroundStyle(.secondary)
                    Text(verbatim: item.title).font(.headline)
                    Text(verbatim: item.reason).font(.subheadline)
                    if let remaining = item
                        .remaining
                    {
                        Text("\(remaining) remaining").font(.caption)
                    }
                    if let due = item.due {
                        Text("Reminder · \(due.formatted())").font(.caption)
                    }
                    if case let .bookmark(bookmark) = item.target {
                        switch bookmark.location {
                            case let .pull(pin):
                                if let line = pin.lines?
                                    .lowerBound
                                {
                                    Text("Line \(line)").font(.caption)
                                }
                            case let .plan(pin):
                                if let section = pin
                                    .section
                                {
                                    Text(verbatim: section).font(.caption)
                                }
                        }
                        Text(bookmark.saved, style: .relative).font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    if item
                        .stale
                    {
                        Label("Last known state", systemSymbol: .exclamationmarkTriangle)
                            .font(.caption)
                    }
                }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                    .accessibilityElement(children: .combine)
            }.buttonStyle(.plain)
            if [.owner, .ready, .agent, .snoozed].contains(item.section) {
                Menu {
                    Button(item.due == nil ? "Snooze…" : "Change reminder…") { remind(item) }
                    if item.due != nil {
                        Button("Bring back now") { cancel(item) }
                    }
                } label: {
                    Label("Reminder for " + item.title, systemSymbol: .ellipsisCircle)
                        .labelStyle(.iconOnly)
                        .frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
                }.buttonStyle(.borderless).disabled(blocked(item))
            }
        }
    }
}

struct InboxStatus {
    let retry: Bool
    let current: Bool

    init(connection: ReviewSession.Connection, showingSaved: Bool, problem: Bool) {
        switch connection {
            case .interrupted:
                retry = true
                current = false
            case .current:
                retry = problem
                current = !showingSaved && !problem
            case .checking, .unpaired:
                retry = problem
                current = false
        }
    }
}

struct HomeInbox: View {
    let session: ReviewSession
    @Bindable var model: InboxModel
    let query: String
    let open: (InboxRow) -> Void
    let outbox: (String, PullAssociation?) -> Void
    let all: () -> Void

    var body: some View {
        let rows = model.rows(session)
        let problem = model.problem ?? session.inboxFailure.map { explanation($0) }
        let status = InboxStatus(
            connection: session.connection,
            showingSaved: session.showingSavedInbox,
            problem: problem != nil,
        )
        Group {
            if !session.recoveredText.isEmpty {
                Text(
                    "Unsent text from a retired checkout is available in Connection under Recovered text.",
                )
            }
            if let issue = session.notificationIssue {
                VStack(alignment: .leading) {
                    Text(verbatim: issue)
                    Button("Dismiss notification issue") { session.notificationIssue = nil }
                }
            }
            if status.retry {
                if let problem {
                    Text("Inbox refresh incomplete. " + problem)
                } else {
                    Text("Inbox refresh interrupted.")
                }
                Button("Retry") {
                    model.problem = nil
                    Task { await session.refresh() }
                }
            }
            if let page = session.inboxPage {
                if !status.current {
                    Text("Saved inbox. Waiting for an update from the mini.").font(.caption)
                }
                if !page.pendingDiscussions.isEmpty {
                    Text("Discussion checks pending · \(page.pendingDiscussions.count)")
                        .font(.caption)
                }
                if page.baselinePending {
                    Text("Checking the initial notification history.")
                }
                Text("Inbox checked \(page.refreshed.formatted())").font(.caption)
                ForEach(page.issues, id: \.self) { issue in Label(
                    issue,
                    systemSymbol: .exclamationmarkTriangle,
                ) }
                if rows.allSatisfy({ $0.section == .activity }) {
                    if page.emptySelection, status.current {
                        Text(
                            "Choose a review on the Mac mini. Register a plan checkout or enable a GitHub repository, then refresh here.",
                        )
                        Button("All reviews", action: all)
                    } else if page.issues.isEmpty, page.pendingDiscussions.isEmpty,
                              status.current
                    {
                        Text("Nothing due. You can still open any review in All reviews.")
                    } else {
                        Text("Some sources are unavailable. More work may appear after refresh.")
                    }
                } else if !query.isEmpty,
                          !InboxSection.allCases.contains(where: { !InboxGroup.groups(
                              rows,
                              section: $0,
                              query: query,
                          ).isEmpty })
                {
                    Text("No matching inbox items.")
                }
            } else if !status.retry {
                ProgressView("Checking the inbox")
            }
            let pending = max(0, session.pendingInbox.count - session.inboxIssues.count)
            if pending > 0 {
                Text("Inbox changes waiting for the mini · \(pending)")
            }
            if !session.inboxIssues.isEmpty {
                Section("Inbox changes needing attention · \(session.inboxIssues.count)") {
                    ForEach(
                        session.inboxIssues.keys.sorted { $0.uuidString < $1.uuidString },
                        id: \.self,
                    ) { id in
                        VStack(alignment: .leading) {
                            Text(session.inboxIssues[id] ?? "An inbox change needs attention.")
                            Text(
                                "Dismiss forgets this local request. It cannot reverse a change already saved on the mini.",
                            )
                            .font(.caption)
                            HStack {
                                Button("Retry") { model.recover(session, id: id, retry: true) }
                                Button("Dismiss") { model.recover(session, id: id, retry: false) }
                            }.buttonStyle(.borderless).disabled(model.recovering.contains(id))
                        }
                    }
                }
            }
            ForEach(session.reviews.filter { !$0.paused }) { review in
                let box = session.outbox(review.id)
                let queued = box.pending.filter { mutation in
                    mutation.association
                        .map { session.pullRegistrations?.contains($0.registration) == true } ??
                        true
                }
                if !queued.isEmpty {
                    Section("On this device · " + review.title) {
                        ForEach(queued) { mutation in
                            Button(box.problems[mutation.id] ?? "Plan send waiting for the mini") {
                                outbox(review.id, mutation.association)
                            }
                        }
                    }
                }
            }
            InboxRows(
                rows: rows,
                query: query,
                open: open,
                remind: { model.reminder = $0 },
                cancel: { model.save(session, $0, due: nil) },
                blocked: { model.reminderBlocked($0, pending: session.pendingInbox) },
            )
        }
    }
}

struct InboxReminder: View {
    let row: InboxRow
    let blocked: Bool
    let save: (Date) -> Void
    @State private var date: Date
    @Environment(\.dismiss) private var dismiss

    init(row: InboxRow, blocked: Bool, save: @escaping (Date) -> Void) {
        self.row = row
        self.blocked = blocked
        self.save = save
        _date = State(initialValue: max(row.due ?? .now.addingTimeInterval(3600), .now))
    }

    var body: some View {
        NavigationStack {
            Form {
                Text(row.title)
                Text(row.reason)
                DatePicker("Remind me", selection: $date, in: Date.now...)
                Text("A new reply or decision can still appear before then.")
            }
            .navigationTitle("Snooze")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save(date); dismiss() }.disabled(blocked || date <= .now)
                }
            }
        }
    }
}

struct InboxAlerts: View {
    let session: ReviewSession
    @State private var working = false
    @State private var problem: String?
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            Form {
                Toggle(
                    "Notifications on this device",
                    isOn: Binding(get: { session.notificationsEnabled }, set: change),
                ).disabled(working)
                Text(
                    "Get alerts for direct replies, decisions, failures and due reminders. Routine pushes stay quiet.",
                )
                Text(
                    "New activity may wait for the next refresh if the app is closed or offline. A scheduled reminder can still arrive before this device learns it was cleared.",
                )
                if let problem {
                    Text(verbatim: problem)
                }
            }
            .navigationTitle("Inbox notifications")
            .toolbar { Button("Done") { dismiss() } }
        }
    }

    private func change(_ enabled: Bool) {
        working = true
        Task {
            defer { working = false }
            do { try await session.enableNotifications(enabled); problem = nil }
            catch { problem = explanation(error) }
        }
    }
}

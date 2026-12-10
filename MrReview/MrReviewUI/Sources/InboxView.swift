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
                                    Text("\(group.rows.count) pull requests remaining")
                                        .font(.caption).foregroundStyle(.secondary)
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
        InboxItem(item: item, open: open, remind: remind, cancel: cancel, blocked: blocked(item))
    }
}

struct HomeInbox: View {
    let session: ReviewSession
    @Bindable var model: InboxModel
    let query: String
    let reviews: [ReviewSummary]
    let status: InboxStatus
    let open: (InboxRow) -> Void
    let outbox: (String, PullAssociation?) -> Void

    var body: some View {
        let rows = model.rows(session)
        Group {
            if let issue = session.notificationIssue {
                VStack(alignment: .leading) {
                    Text(verbatim: issue)
                    Button("Dismiss notification issue") { session.notificationIssue = nil }
                }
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
            if rows.allSatisfy({ $0.section == .activity }) {
                if status.phase == .checked {
                    if session.inboxPage?.emptySelection == true {
                        Text(
                            "Register a plan checkout or enable a GitHub repository on the Mac mini.",
                        )
                    } else {
                        Text("Nothing due.")
                    }
                }
                if !reviews.isEmpty {
                    SidebarPlans(reviews: reviews, query: query, checked: session.checked != nil)
                } else if !query.isEmpty, status.phase == .checked {
                    Text("No matching inbox items.")
                }
            } else if !query.isEmpty,
                      !InboxSection.allCases.contains(where: {
                          $0 != .activity && !InboxGroup.groups(rows, section: $0, query: query)
                              .isEmpty
                      })
            {
                Text("No matching inbox items.")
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

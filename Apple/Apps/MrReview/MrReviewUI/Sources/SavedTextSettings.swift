import MrReviewAPI
import MrReviewCore
import OSLog
import SwiftUI
import UIKit

private let savedTextLog = Logger(subsystem: "com.stuff.mrreview", category: "saved-text")

struct SavedTextSettings: View {
    let session: ReviewSession
    @State private var queuedCode: Result<[CodeDraft], any Error>?

    var body: some View {
        let plans = session.reviews.filter { review in
            let box = session.outbox(review.id)
            return !box.drafts.isEmpty || !box.sends.isEmpty
        }
        Form {
            if !session.recoveredText.isEmpty {
                RecoveredTextSection(session: session)
            }
            ForEach(plans) { review in
                SavedPlanSection(title: review.title, box: session.outbox(review.id))
            }
            switch queuedCode {
                case nil: ProgressView("Checking for unsent GitHub drafts")
                case let .failure(error): Text(verbatim: explanation(error))
                case let .success(drafts):
                    if !drafts.isEmpty {
                        SavedCodeSection(drafts: drafts, registrations: session.pullRegistrations)
                    } else if plans.isEmpty, session.recoveredText.isEmpty {
                        Text("No saved text is available on this device.")
                    }
            }
        }
        .navigationTitle("Saved Text")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: [session.inboxAccess, session.localCodeRefresh, session.pullRefresh]) {
            do {
                let drafts = try await session.unsentCodeText()
                guard !Task.isCancelled else { return }
                queuedCode = .success(drafts)
            } catch {
                guard !Task.isCancelled else { return }
                savedTextLog.error("Could not read unsent GitHub drafts.")
                queuedCode = .failure(error)
            }
        }
    }
}

private struct RecoveredTextSection: View {
    let session: ReviewSession

    var body: some View {
        Section("Recovered text") {
            Text(
                "These private copies survived a reset or a change in access. Check the original discussion before sending again. Nothing here will be resent automatically.",
            )
            ForEach(
                session.recoveredText.keys.sorted { $0.uuidString < $1.uuidString },
                id: \.self,
            ) { id in
                if let value = session.recoveredText[id] {
                    RecoveredCopy(session: session, id: id, value: value)
                }
            }
        }
    }
}

private struct RecoveredCopy: View {
    let session: ReviewSession
    let id: UUID
    let value: String
    @State private var confirming = false
    @State private var problem: (any Error)?

    var body: some View {
        DisclosureGroup("Unsent text") {
            Text(verbatim: value).textSelection(.enabled)
            Button("Copy text") { UIPasteboard.general.string = value }
            Button("Discard…", role: .destructive) { confirming = true }
                .disabled(session.recovering)
                .confirmationDialog(
                    "Discard this local copy?",
                    isPresented: $confirming,
                    titleVisibility: .visible,
                ) {
                    Button("Discard text", role: .destructive) { Task { await discard() } }
                }
            if let problem {
                Text(verbatim: explanation(problem))
            }
        }.buttonStyle(.borderless)
    }

    private func discard() async {
        do { try await session.discardRecoveredText(id) }
        catch {
            savedTextLog.error("Could not discard a recovered copy.")
            problem = error
        }
    }
}

private struct SavedPlanSection: View {
    let title: String
    let box: ReviewOutbox

    var body: some View {
        Section(title) {
            Text("\(box.drafts.count) drafts · \(box.sends.count) pending sends")
            Text(
                "Copy or sync anything you want to keep. A reset retires pending actions. Forgetting this Mac also removes all local copies.",
            )
            SavedReviewText(box: box)
        }
    }
}

/// A plan can be missing from the cache while its queue survives. Read the
/// outbox directly so the user can rescue drafts without opening the plan.
private struct SavedReviewText: View {
    let box: ReviewOutbox

    var body: some View {
        DisclosureGroup("Saved text") {
            ForEach(box.drafts, id: \.versionID) { draft in
                Text(verbatim: text(draft)).textSelection(.enabled)
            }
            ForEach(box.sends) { send in
                Text(verbatim: send.mutation.action.title + "\n" + send.mutation.action.body)
                    .textSelection(.enabled)
            }
        }
    }

    private func text(_ draft: ReviewDraft) -> String {
        do {
            let form = try JSONDecoder().decode(DiscussionDraft.self, from: draft.payload)
            return [form.title, form.destination, form.body, form.source, form.reason]
                .filter { !$0.isEmpty }.joined(separator: "\n")
        } catch {
            savedTextLog.warning("Could not decode a plan draft. Showing the original text.")
            return String(decoding: draft.payload, as: UTF8.self)
        }
    }
}

private struct SavedCodeSection: View {
    let drafts: [CodeDraft]
    let registrations: Set<UUID>?

    var body: some View {
        Section("Unsent GitHub drafts") {
            DisclosureGroup("Saved text") {
                ForEach(drafts, id: \.version) { draft in
                    if registrations?.contains(draft.anchor.target.registration) == true {
                        Text(verbatim: draft.anchor.label)
                    }
                    Text(verbatim: draft.publicationBody).textSelection(.enabled)
                }
            }
        }
    }
}

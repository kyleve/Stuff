import MrReviewAPI
import MrReviewCore
import SwiftUI

struct DraftList: View {
    let reader: DiscussionReader

    var body: some View {
        let box = reader.outbox
        List {
            if let issue = box.syncIssue {
                Text(issue)
            }
            Button("Retry sync") { reader.refresh() }
            ConversationSection(title: "Private drafts") {
                ForEach(reader.unsaved.filter { $0.current == nil }, id: \.versionID) { editor in
                    Button("Recover unsaved " + editor.form.title) { reader.recover(editor) }
                }
                ForEach(box.drafts, id: \.versionID) { draft in
                    Button { reader.resume(draft) } label: {
                        DraftLabel(
                            draft: draft,
                            local: box.localVersionIDs.contains(draft.versionID),
                        )
                    }
                }
                Text(
                    "Separate edits stay private until you send them. Sending an edited version of the same comment adds a follow-up.",
                )
                .font(ReviewFont.footnote)
            }
            ConversationSection(title: "Waiting for the Mac mini") {
                ForEach(box.pending) { mutation in
                    Text(mutation.action.title)
                    Text(verbatim: mutation.action.body).textSelection(.enabled)
                    if let issue = box.problems[mutation.id] {
                        Text(issue)
                        SavedVersion(reader: reader, refused: mutation)
                        Button("Retry this send") { reader.retryPending(mutation.id) }
                        Button(box
                            .hasDraft(for: mutation.id) ? "Return to drafts" :
                            "Discard refused action")
                        { reader.discardPending(mutation.id)
                        }
                    } else {
                        Text("On this device · Awaiting receipt").font(ReviewFont.caption)
                    }
                }
            }
            ConversationSection(title: "Saved on Mac mini · Recent receipts") {
                ForEach(box.receipts.keys.sorted(), id: \.self) { id in
                    if let receipt = box
                        .receipts[id]
                    {
                        ReceiptLink(reader: reader, receipt: receipt)
                    }
                }
                Button("Check publication") { reader.browse(.clearance) }
            }
        }
        .conversationList()
    }
}

private struct DraftLabel: View {
    let draft: ReviewDraft
    let local: Bool

    var body: some View {
        VStack(alignment: .leading) {
            if let form = try? JSONDecoder().decode(DiscussionDraft.self, from: draft.payload) {
                if let association = form.association {
                    Text(verbatim: association.reviewLabel).font(ReviewFont.caption)
                }
                Text(form.title + " · " + (form.anchor?.page ?? form.scope.label))
                Text(verbatim: String(form.body.prefix(100)))
            } else {
                Text("Unreadable draft")
            }
            Text((local ? "On this device" : "Saved on Mac mini") + " · " + draft.versionID
                .prefix(8)).font(ReviewFont.caption)
        }
    }
}

private struct ReceiptLink: View {
    let reader: DiscussionReader
    let receipt: DiscussionReceipt

    var body: some View {
        if let thread = reader.discussion?.threads.first(where: { $0.id == receipt.recordID }) {
            Button(thread.label) { reader.open(.thread(thread.id), reveal: true) }
        } else if let note = reader.discussion?.guidance
            .first(where: { $0.id == receipt.recordID })
        {
            Button(note.label) { reader.open(.note(note.id), reveal: true) }
        } else {
            Text("Saved entry \(receipt.eventID.prefix(8)) · Refresh to open")
        }
    }
}

private struct SavedVersion: View {
    let reader: DiscussionReader
    let refused: DiscussionMutation

    var body: some View {
        if case let .post(_, _, handler, draft, version, _, _) = refused.action {
            ForEach(reader.discussion?.threads ?? []) { thread in
                ForEach(thread.events) { event in
                    if case let .post(_, _, saved, otherDraft, otherVersion, _, _) = event.action,
                       draft == otherDraft, version == otherVersion
                    {
                        EventText(event: event)
                        let pending = thread.pending
                            .contains { $0.id == event.id && $0.handler != handler }
                        Button(pending && handler != saved ?
                            "Open saved request to change who answers" : "Open saved message")
                        {
                            reader.open(.thread(thread.id), reveal: true)
                        }
                    }
                }
            }
        }
    }
}

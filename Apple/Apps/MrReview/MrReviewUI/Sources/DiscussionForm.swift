import MrReviewAPI
import MrReviewCore
import SFSafeSymbols
import SwiftUI

struct DiscussionForm: View {
    let reader: DiscussionReader
    let editor: DiscussionComposer

    var body: some View {
        Group {
            if case let .comment(reply) = editor.form.purpose {
                PlanCommentForm(reader: reader, editor: editor, reply: reply)
            } else {
                PlanActionForm(reader: reader, editor: editor)
            }
        }
        .disabled(reader.sending)
    }
}

struct PlanDraftDestination: View {
    let reader: DiscussionReader

    var body: some View {
        if let association = reader.association {
            Section("Save to the registered plan") {
                Text(verbatim: association.reviewLabel)
                Text(
                    "Registration \(association.binding.uuidString.prefix(8)) · Plan discussion on the Mac mini",
                )
            }
        }
    }
}

private struct PlanActionForm: View {
    let reader: DiscussionReader
    let editor: DiscussionComposer

    var body: some View {
        List {
            PlanDraftDestination(reader: reader)
            AttachmentFields(reader: reader, editor: editor)
            fields
            Section {
                PlanPublicationNotice()
                Button(editor.form.title) {
                    if let action = editor.action(.batch) {
                        reader.submit(action, from: editor)
                    }
                }.disabled(editor.current == nil || editor.action(.batch) == nil)
            }
            Section("Private draft") {
                DraftStatus(reader: reader, editor: editor)
                PlanDraftActions(reader: reader, editor: editor)
            }
        }
        .conversationList()
        .pickerStyle(.menu)
    }

    @ViewBuilder private var fields: some View {
        switch editor.form.purpose {
            case .comment: EmptyView()
            case let .guidance(editing, promoted):
                GuidanceFields(
                    reader: reader,
                    editor: editor,
                    editing: editing != nil,
                    promoted: promoted,
                )
            case let .decide(decision, _):
                DecisionFields(reader: reader, editor: editor, decision: decision)
            case .reattach:
                Text("The original passage and history will stay visible.")
        }
    }
}

struct PlanPublicationNotice: View {
    var body: some View {
        Text(
            "Saved discussion and guidance can travel with the branch when you request publication.",
        )
        .font(ReviewFont.footnote)
    }
}

struct PlanDraftActions: View {
    let reader: DiscussionReader
    let editor: DiscussionComposer
    @State private var discarding = false

    var body: some View {
        Menu {
            Button("Save for later") { reader.browse(.drafts) }.disabled(editor.current == nil)
            Button(
                editor.failure == nil ? "Discard draft…" : "Discard unsaved changes…",
                role: .destructive,
            ) { discarding = true }
                .disabled(editor.current == nil && editor.failure == nil)
        } label: { Label("Draft actions", systemSymbol: .ellipsis) }
            .confirmationDialog("Discard this version?", isPresented: $discarding) {
                Button("Discard", role: .destructive) {
                    if let draft = editor.current {
                        reader.discard(draft)
                    } else {
                        reader.discardFailedEdit(editor)
                    }
                }
            }
            .onChange(of: editor.versionID) { discarding = false }
    }
}

struct DraftStatus: View {
    let reader: DiscussionReader
    let editor: DiscussionComposer

    var body: some View {
        switch editor.saveState {
            case let .failed(error):
                Text("Couldn’t save. " + explanation(error))
                Button("Retry save") { editor.save() }
            case .saving:
                ProgressView("Saving")
            case .idle:
                if reader.outbox.localVersionIDs.contains(editor.versionID) {
                    Text("On this device · Awaiting sync")
                } else if reader.outbox.drafts
                    .contains(where: { $0.versionID == editor.versionID })
                {
                    Text("Private draft saved on Mac mini")
                } else {
                    Text(
                        "Another device may have changed or sent this version. Check Drafts before sending.",
                    )
                }
        }
    }
}

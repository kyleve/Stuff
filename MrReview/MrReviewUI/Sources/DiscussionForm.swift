import MrReviewAPI
import MrReviewCore
import SwiftUI

struct DiscussionForm: View {
    let reader: DiscussionReader
    @Bindable var editor: DiscussionComposer
    @State private var discarding = false

    var body: some View {
        Form {
            if let association = reader.association {
                Section("Save to the registered plan") {
                    Text(verbatim: association.reviewLabel)
                    Text(
                        "Registration \(association.binding.uuidString.prefix(8)) · Plan discussion on the Mac mini",
                    )
                }
            }
            AttachmentFields(reader: reader, editor: editor)
            switch editor.form.purpose {
                case .comment:
                    Section("Your message") {
                        if case let .comment(reply?) = editor.form.purpose {
                            if let viewed = editor.form.viewed {
                                Text("Replying from " + viewed.label).font(.caption)
                            } else if let thread = reader.discussion?.threads
                                .first(where: { $0.id == reply.threadID }),
                                let version = reader.viewedVersion(for: thread)
                            {
                                Text("This draft has no recorded reading version.")
                                Button("Use " + version.label) { editor.form.viewed = version }
                            }
                        }
                        TextField(
                            "Question or requested change",
                            text: $editor.form.body,
                            axis: .vertical,
                        )
                        .lineLimit(3...)
                    }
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
            Section {
                Text(
                    "Saved discussion and guidance can travel with the branch when you request publication.",
                )
                .font(.footnote)
                if case .comment = editor.form.purpose {
                    Text(
                        "Add to batch saves this for your next requested review. It starts no work.",
                    )
                    Button("Add to batch") { send(.batch) }
                        .keyboardShortcut(.return, modifiers: .command)
                        .disabled(!ready)
                    let version = editor.versionID
                    AskButton(
                        title: "Ask now",
                        question: editor.form.body,
                        permission: reader.answerAuthorization,
                    ) { permission in
                        reader.ask(editor, version: version, permission: permission)
                    }
                    .disabled(!ready)
                    if !reader.canAsk {
                        AnswerAvailability(reader: reader)
                    }
                } else {
                    Button(editor.form.title) { send(.batch) }.disabled(!ready)
                }
            }
            Section("Private draft") {
                DraftStatus(reader: reader, editor: editor)
                Button("Save for later") { reader.browse(.drafts) }.disabled(editor.current == nil)
                Button("Discard draft…", role: .destructive) { discarding = true }
                    .disabled(editor.current == nil)
                    .confirmationDialog("Discard this version?", isPresented: $discarding) {
                        Button("Discard", role: .destructive) {
                            if let draft = editor.current {
                                reader.discard(draft)
                            }
                        }
                    }
            }
        }
        .disabled(reader.sending)
        .navigationTitle(editor.form.title)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var ready: Bool {
        editor.current != nil && editor.action(.batch) != nil
    }

    private func send(_ handler: DiscussionHandler) {
        if let action = editor.action(handler) {
            reader.submit(action, from: editor)
        }
    }
}

private struct DraftStatus: View {
    let reader: DiscussionReader
    let editor: DiscussionComposer

    var body: some View {
        if let error = editor.failure {
            Text("Couldn’t save. " + explanation(error))
            Button("Retry save") { editor.save() }
        } else if editor.saving {
            ProgressView("Saving")
        } else if reader.outbox.localVersionIDs.contains(editor.versionID) {
            Text("On this device · Awaiting sync")
        } else if reader.outbox.drafts.contains(where: { $0.versionID == editor.versionID }) {
            Text("Private draft saved on Mac mini")
        } else {
            Text(
                "Another device may have changed or sent this version. Check Drafts before sending.",
            )
        }
    }
}

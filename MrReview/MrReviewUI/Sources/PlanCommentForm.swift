import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct PlanCommentForm: View {
    let reader: DiscussionReader
    let editor: DiscussionComposer
    let reply: DiscussionDraft.Reply?

    var body: some View {
        DiscussionDock {
            List {
                context
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
        } composer: {
            PlanComposer(reader: reader, editor: editor, replying: reply != nil)
        }
    }

    @ViewBuilder private var context: some View {
        PlanDraftDestination(reader: reader)
        AttachmentFields(reader: reader, editor: editor)
        if let reply {
            PlanReplyContext(reader: reader, editor: editor, reply: reply)
        }
        Section("Sending") {
            Text("Add to batch saves this for your next requested review. It starts no work.")
            if !reader.canAsk {
                AnswerAvailability(reader: reader)
            }
            PlanPublicationNotice()
        }
        .font(ReviewFont.footnote)
    }
}

private struct PlanReplyContext: View {
    let reader: DiscussionReader
    let editor: DiscussionComposer
    let reply: DiscussionDraft.Reply

    var body: some View {
        let thread = reader.discussion?.threads.first { $0.id == reply.threadID }
        if let viewed = editor.form.viewed {
            Text("Replying from " + viewed.label).font(ReviewFont.caption)
        } else if let thread, let version = reader.viewedVersion(for: thread) {
            Text("This draft has no recorded reading version.")
            Button("Use " + version.label) { editor.form.viewed = version }
        }
        if let thread {
            ForEach(thread.events) { EventText(event: $0) }
        } else {
            Text("This thread is unavailable. Check the original discussion before sending.")
        }
    }
}

private struct PlanComposer: View {
    let reader: DiscussionReader
    @Bindable var editor: DiscussionComposer
    let replying: Bool

    var body: some View {
        VStack(alignment: .leading) {
            TextField(
                replying ? "Reply" : "Question or requested change",
                text: $editor.form.body,
                axis: .vertical,
            )
            .textFieldStyle(.plain).lineLimit(3 ... 7)
            PlanSendActions(reader: reader, editor: editor)
        }
        .discussionEditor()
        Label("Private draft", systemSymbol: .lock).font(ReviewFont.footnote)
        DraftStatus(reader: reader, editor: editor).font(ReviewFont.footnote)
    }
}

private struct PlanSendActions: View {
    let reader: DiscussionReader
    let editor: DiscussionComposer

    @Environment(\.reviewStyle) private var style

    var body: some View {
        let stack = style.discussion.stackSendActions
        let layout = stack ? AnyLayout(VStackLayout(alignment: .leading)) :
            AnyLayout(HStackLayout())
        layout {
            PlanDraftActions(reader: reader, editor: editor).labelStyle(.iconOnly)
            if !stack {
                Spacer(minLength: 0)
            }
            sendButtons.disabled(editor.current == nil || editor.action(.batch) == nil)
        }
        .fixedSize(horizontal: false, vertical: true)
        .buttonStyle(.bordered).buttonBorderShape(.capsule)
    }

    @ViewBuilder private var sendButtons: some View {
        let version = editor.versionID
        AskButton(
            title: "Ask now",
            question: editor.form.body,
            permission: reader.answerAuthorization,
        ) { permission in
            reader.ask(editor, version: version, permission: permission)
        }
        Button("Add to batch") {
            if let action = editor.action(.batch) {
                reader.submit(action, from: editor)
            }
        }
        .keyboardShortcut(.return, modifiers: .command)
    }
}

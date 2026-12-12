import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct CodeEditorView: View {
    let reader: PullReader
    let code: CodeReader
    let editor: CodeEditor
    @Environment(\.reviewStyle) private var style

    var body: some View {
        DiscussionDock {
            ScrollView {
                VStack(alignment: .leading, spacing: style.discussion.gap) {
                    destination
                    if let id = editor.thread {
                        CodeReplyHistory(reader: reader, code: code, id: id)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(style.discussion.inset)
            }
        } composer: {
            CodeComposer(code: code, editor: editor)
        }
        .navigationTitle("Discussion")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var destination: some View {
        let id = editor.anchor.target.id
        return VStack(alignment: .leading) {
            Text("\(id.repository) #\(id.number) · GitHub").font(ReviewFont.headline)
            CodeAnchorView(anchor: editor.anchor)
        }
    }
}

private struct CodeReplyHistory: View {
    let reader: PullReader
    let code: CodeReader
    let id: String

    var body: some View {
        if let thread = code.feedback?.threads.first(where: { $0.id == id }) {
            Text(thread.status).font(ReviewFont.caption).foregroundStyle(.secondary)
            ForEach(thread.messages) { CodeMessageView(message: $0) }
            CodeThreadActions(reader: reader, code: code, thread: thread)
        } else {
            Text("This reply belongs to a GitHub thread. Refresh to read it.")
        }
    }
}

private struct CodeComposer: View {
    let code: CodeReader
    @Bindable var editor: CodeEditor

    var body: some View {
        VStack(alignment: .trailing) {
            TextField(
                editor.thread == nil ? "Comment" : "Reply",
                text: $editor.text,
                axis: .vertical,
            )
            .textFieldStyle(.plain).lineLimit(3 ... 7)
            CodePreviewActions(code: code, editor: editor)
        }
        .discussionEditor()
        CodeSaveStatus(code: code, editor: editor)
            .font(ReviewFont.footnote)
    }
}

private struct CodePreviewActions: View {
    let code: CodeReader
    let editor: CodeEditor

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack { actions }
            VStack(alignment: .trailing) { actions }
        }
        .buttonStyle(.bordered).buttonBorderShape(.capsule)
    }

    @ViewBuilder private var actions: some View {
        Button("All drafts") { code.path = [] }
        Button("Preview this draft") { code.preview(from: editor) }
            .disabled(!code.canPreview(editor))
    }
}

private struct CodeSaveStatus: View {
    let code: CodeReader
    let editor: CodeEditor

    var body: some View {
        Label("Edits stay private until you submit to GitHub", systemSymbol: .lock)
        if editor.attributed {
            Text("Submission will include “Includes text written by the review agent.”")
        }
        if editor.saving {
            ProgressView("Saving privately")
        } else if let failure = editor.failure {
            Text(verbatim: failure).textSelection(.enabled)
            Button("Retry private save") { editor.save() }
        } else if let draft = editor.saved {
            CodeSavedVersion(code: code, draft: draft)
        }
    }
}

private struct CodeSavedVersion: View {
    let code: CodeReader
    let draft: CodeDraft

    var body: some View {
        if code.held.contains(draft.version) {
            Text("In a submission. Check delivery in All drafts.")
        } else if code.state?.unsynced.contains(draft.version) == true {
            Text("Saved on this device · Waiting for sync")
        } else if code.drafts.contains(where: { $0.version == draft.version }) {
            Text("Private draft saved").foregroundStyle(.secondary)
        } else {
            Text("Check All drafts for the latest version.")
        }
        if !code.selected.isEmpty, code.selected != [draft.version] {
            Text("Review your selection in All drafts.")
        }
    }
}

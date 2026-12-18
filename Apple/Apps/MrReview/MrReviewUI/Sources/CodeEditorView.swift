import MrReviewAPI
import MrReviewCore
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
                VStack(alignment: .leading, spacing: style.conversation.gap) {
                    CodeDraftDestination(reader: reader, code: code, editor: editor)
                    if let id = editor.thread {
                        CodeReplyHistory(code: code, id: id)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, style.conversation.inset)
                .padding(.bottom, style.conversation.inset)
            }
        } composer: {
            CodeComposer(code: code, editor: editor)
        }
    }
}

private struct CodeDraftDestination: View {
    let reader: PullReader
    let code: CodeReader
    let editor: CodeEditor
    @Environment(\.reviewStyle) private var style

    var body: some View {
        let id = editor.anchor.target.id
        let destination = "\(id.repository) #\(id.number) · GitHub"
        VStack(alignment: .leading, spacing: style.conversation.spacing) {
            if let placement {
                SourceDetails(reader: reader, anchor: placement, status: thread?.status) {
                    Text(verbatim: destination).font(ReviewFont.caption).foregroundStyle(.secondary)
                    CodeAnchorView(anchor: placement)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .foregroundStyle(.primary)
                }
            } else {
                CodeDraftFallback(
                    code: code,
                    thread: thread,
                    anchor: editor.anchor,
                    title: destination,
                )
            }
        }
    }

    private var thread: CodeThread? {
        guard let id = editor.thread else { return nil }
        return code.feedback?.threads.first { $0.id == id }
    }

    private var placement: CodeAnchor? {
        let target = editor.anchor.target
        guard target.id == reader.review.metadata.summary.id,
              target.registration == reader.review.repository.registration,
              target.comparison == reader.review.diff.id,
              reader.indices[target.fileID] != nil else { return nil }
        guard editor.thread != nil else { return editor.anchor }
        guard let thread, !thread.outdated else { return nil }
        return editor.anchor.placement(in: code.anchor(for: thread))
    }
}

private struct CodeDraftFallback: View {
    let code: CodeReader
    let thread: CodeThread?
    let anchor: CodeAnchor
    let title: String

    var body: some View {
        if let thread {
            if code.anchor(for: thread) == nil {
                ThreadPlacementNotice(thread: thread)
            } else {
                Text(thread.status).font(ReviewFont.caption)
            }
        }
        Text(verbatim: title).font(ReviewFont.headline)
        CodeAnchorView(anchor: anchor)
    }
}

private struct CodeReplyHistory: View {
    let code: CodeReader
    let id: String

    var body: some View {
        if let thread = code.feedback?.threads.first(where: { $0.id == id }) {
            ForEach(thread.messages) { CodeMessageView(message: $0) }
        } else {
            Text("This reply belongs to a GitHub thread. Refresh to read it.")
        }
    }
}

private struct CodeComposer: View {
    let code: CodeReader
    @Bindable var editor: CodeEditor
    @Environment(\.reviewStyle) private var style

    var body: some View {
        VStack(alignment: .leading, spacing: style.conversation.spacing) {
            DraftHeading(replying: editor.thread != nil)
            DraftField(
                prompt: editor.thread == nil ? "Write a comment…" : "Write a reply…",
                text: $editor.text,
            )
            .disabled(editor.saving)
            CodeSaveStatus(code: code, editor: editor)
                .font(style.conversation.metadata)
            if editor.saved == nil || editor.hasPendingEdits {
                CodeSaveActions(code: code, editor: editor)
            } else {
                CodePreviewActions(code: code, editor: editor)
            }
        }
        .discussionEditor()
    }
}

private struct CodeSaveActions: View {
    let code: CodeReader
    let editor: CodeEditor

    var body: some View {
        CodeActionPair {
            Button("Cancel") { code.cancel(editor) }
                .disabled(editor.saving)
        } trailing: {
            Button(editor.failure == nil ? "Save draft" : "Retry save") { editor.save() }
                .disabled(!editor.canSave)
        }
    }
}

private struct CodePreviewActions: View {
    let code: CodeReader
    let editor: CodeEditor

    var body: some View {
        CodeActionPair {
            Button("All drafts") {
                code.draftsExpanded = true
                code.path = []
            }
        } trailing: {
            Button("Preview this draft") { code.preview(from: editor) }
                .disabled(!code.canPreview(editor))
        }
    }
}

private struct CodeActionPair<Leading: View, Trailing: View>: View {
    @ViewBuilder let leading: Leading
    @ViewBuilder let trailing: Trailing

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack {
                leading
                Spacer(minLength: 0)
                trailing
            }
            VStack(alignment: .trailing) {
                leading
                trailing
            }
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
        .buttonStyle(DiscussionActionStyle())
    }
}

private struct CodeSaveStatus: View {
    let code: CodeReader
    let editor: CodeEditor

    var body: some View {
        if editor.attributed {
            Text("Submission will include “Includes text written by the review agent.”")
        }
        if editor.saving {
            ProgressView("Saving privately")
        } else if let failure = editor.failure {
            Text(verbatim: explanation(failure)).textSelection(.enabled)
            if editor.changedSinceFailure {
                Text("Retry saves the previous attempt. Save your newer edits separately.")
            }
        } else if let problem = editor.validation {
            Text(verbatim: problem.message)
        } else if let draft = editor.saved, !editor.hasPendingEdits {
            CodeSavedVersion(code: code, draft: draft)
        } else {
            CodePrivacy(saved: false)
        }
    }
}

extension CodeDraftProblem {
    var message: String {
        switch self {
            case .bodyTooLong: "Shorten the draft to 60,000 bytes or less."
            case .sourceTooLong: "Copy your text and select a shorter passage of code."
            case .tooManyLines: "Copy your text and select up to 200 lines."
            case .refused: "The Mac declined this draft. Edit it or copy the text before discarding it in All drafts."
        }
    }
}

private struct CodePrivacy: View {
    let saved: Bool
    @Environment(\.reviewStyle) private var style

    var body: some View {
        Label(
            saved ? "Saved privately until submitted to GitHub" :
                "Unsaved · Save a private draft to keep this text",
            systemSymbol: .lock,
        )
        .foregroundStyle(style.conversation.metadataColor)
    }
}

private struct CodeSavedVersion: View {
    let code: CodeReader
    let draft: CodeDraft

    var body: some View {
        if code.held.contains(draft.version) {
            Text("In a submission. Check delivery in All drafts.")
        } else if let problem = code.refusal(for: draft) {
            Text(verbatim: problem.message)
        } else if code.state?.unsynced.contains(draft.version) == true {
            Label("Saved privately on this device · Waiting for sync", systemSymbol: .lock)
        } else if code.drafts.contains(where: { $0.version == draft.version }) {
            CodePrivacy(saved: true)
        } else {
            Text("Check All drafts for the latest version.")
        }
        if !code.selected.isEmpty, code.selected != [draft.version] {
            Text("Review your selection in All drafts.")
        }
    }
}

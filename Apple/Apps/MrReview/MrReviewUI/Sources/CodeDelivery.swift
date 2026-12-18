import MrReviewAPI
import SwiftUI

struct CodeDeliveryList: View {
    let code: CodeReader
    let state: CodeWorkspace
    @State private var discarded: CodeSubmission?
    var body: some View {
        if !state.submissions.isEmpty {
            ConversationSection(title: "GitHub delivery") {
                ForEach(state.submissions) { item in
                    VStack(alignment: .leading) {
                        Text(item.stage.rawValue.capitalized).bold()
                        if let issue = item.issue {
                            Text(verbatim: issue)
                        }
                        ForEach(item.receipts, id: \.commentID) { receipt in
                            let status = receipt.published ? "Published on GitHub" : "Accepted by GitHub · Publication unconfirmed"
                            if let url = receipt.url {
                                Link(status, destination: url)
                            } else {
                                Text(status)
                            }
                        }
                        if item.holdsDrafts || (item.stage == .submitted && item.issue != nil) {
                            Link("Inspect on GitHub", destination: item.preview.scope.id.url)
                            Button("Check GitHub") { code.perform(.reconcile(item.id)) }
                            if item.canConfirmDiscard {
                                Button("I discarded this review on GitHub…") { discarded = item }
                            }
                            if item.stage == .ready || item.stage == .pending {
                                Button("Review before continuing") { code.open(.preview(
                                    item.id,
                                    item.preview,
                                )) }
                            }
                        }
                    }.id(item.id).disabled(code.busy).buttonStyle(.borderless)
                }
            }
            .confirmationDialog("Confirm discard on GitHub?", isPresented: Binding(
                get: { discarded != nil },
                set: {
                    if !$0 {
                        discarded = nil
                    }
                },
            ), presenting: discarded) { item in
                Button("Verify discard and release drafts") {
                    code.perform(.confirmDiscard(item.id))
                }
            } message: { _ in
                Text(
                    "Only continue after checking that you discarded this exact review on GitHub. The mini will check again before releasing drafts. Nothing will be submitted.",
                )
            }
        }
        if !state.actions.isEmpty {
            ConversationSection(title: "GitHub thread actions") {
                ForEach(state.actions) { action in
                    VStack(alignment: .leading) {
                        Text(
                            "\(action.thread.path) · \(action.resolve ? "Resolve" : "Reopen") · \(action.stage.rawValue)",
                        )
                        if let issue = action.issue {
                            Text(verbatim: issue)
                        }
                        if let observed = action.observed {
                            Text(observed.status)
                        }
                        if action.stage == .uncertain {
                            Button("Check GitHub") { code.perform(.reconcile(action.id)) }
                                .disabled(code.busy)
                        }
                        if let url = action.thread
                            .url
                        {
                            Link("Inspect on GitHub", destination: url)
                        }
                    }.id(action.id)
                }
            }
        }
    }
}

struct CodeSubmissionView: View {
    let code: CodeReader
    let id: UUID
    let preview: CodePreview
    @Environment(\.reviewStyle) private var style
    private var existing: CodeSubmission? {
        code.state?.submissions.first { $0.id == id }
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: style.conversation.gap) {
                VStack(alignment: .leading, spacing: style.conversation.spacing) {
                    Text(
                        "Post as \(preview.scope.repository.account) to \(preview.scope.id.repository) #\(preview.scope.id.number)",
                    )
                    Group {
                        Text("Base \(preview.scope.baseRef) · \(preview.scope.base)")
                        Text("Merge base \(preview.mergeBase)")
                        Text("Head \(preview.scope.head)")
                    }
                    .font(ReviewFont.caption.monospaced())
                    .foregroundStyle(style.sidebar.metadata)
                    .textSelection(.enabled)
                    Text(CodePreview.warning)
                        .font(ReviewFont.callout)
                }
                ForEach(preview.drafts, id: \.version) { draft in
                    Divider()
                    ConversationSection(title: draft
                        .threadID == nil ? "New comment" : "Thread reply")
                    {
                        if let anchor = code.displayAnchor(for: draft, in: preview.replies) {
                            CodeAnchorView(anchor: anchor)
                        } else {
                            Text(verbatim: draft.anchor.path + " · Thread location unavailable")
                        }
                        if let id = draft.threadID,
                           let thread = preview.replies.first(where: { $0.id == id })
                        {
                            Text(thread.status).font(ReviewFont.caption)
                            if thread.messages.count > 1 {
                                DisclosureGroup("Earlier messages") {
                                    ForEach(thread.messages.dropLast()) {
                                        CodeMessageView(message: $0)
                                    }
                                }
                            }
                            if let latest = thread.messages.last {
                                CodeMessageView(message: latest)
                            }
                            Text("Your reply").font(ReviewFont.headline)
                        }
                        // A draft preview must not send code to the highlighting service.
                        ReviewProse(source: draft.publicationBody)
                            .environment(\.reviewSyntax, nil)
                            .environment(\.reviewMarkdownLinks, .pull(draft.anchor))
                    }
                }
                Group {
                    if let existing {
                        Text("Continue this submission · \(existing.stage.rawValue)")
                    }
                    Button(existing == nil ? "Submit to GitHub" :
                        "Continue this submission on GitHub")
                    {
                        code.perform(.submit(id, preview)) {
                            code.path = []
                            code.selected.subtract(preview.drafts.map(\.version))
                        }
                    }
                    .buttonStyle(DiscussionActionStyle())
                    .disabled(code.busy || !ready)
                }
            }
            .padding(style.conversation.inset)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(style.deck.surface)
        .environment(\.conversationFont, style.conversation.message)
        .environment(\.reviewMarkdownLinks, .pull(preview.scope.id, revision: preview.scope.head))
    }

    private var ready: Bool {
        guard code.current, code.issue == nil, code.state?.issue == nil else { return false }
        if let existing {
            return existing.stage == .ready || existing.stage == .pending
        }
        return code.canPreview && Set(preview.drafts.map(\.version)) == code.selected
    }
}

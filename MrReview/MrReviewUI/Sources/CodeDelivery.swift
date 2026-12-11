import MrReviewAPI
import SwiftUI

struct CodeDeliveryList: View {
    let code: CodeReader
    let state: CodeWorkspace
    @State private var discarded: CodeSubmission?
    var body: some View {
        if !state.submissions.isEmpty {
            Section("GitHub delivery") {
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
                        if item.holdsDrafts {
                            Link("Inspect on GitHub", destination: item.preview.scope.id.url)
                            Button("Check GitHub") { code.perform(.reconcile(item.id)) }
                            if item.reviewID != nil, item.stage != .submitted {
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
            Section("GitHub thread actions") {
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
    private var existing: CodeSubmission? {
        code.state?.submissions.first { $0.id == id }
    }

    var body: some View {
        List {
            Section("GitHub comment review") {
                Text(
                    "Post as \(preview.scope.repository.account) to \(preview.scope.id.repository) #\(preview.scope.id.number)",
                )
                Text("Base \(preview.scope.baseRef) · \(preview.scope.base)")
                Text("Merge base \(preview.mergeBase)")
                Text("Head \(preview.scope.head)")
                Text(CodePreview.warning)
            }
            ForEach(preview.drafts, id: \.version) { draft in
                Section(draft.threadID == nil ? "New comment" : "Thread reply") {
                    CodeAnchorView(anchor: draft.anchor)
                    if let id = draft.threadID,
                       let thread = preview.replies.first(where: { $0.id == id })
                    {
                        Text(thread.status).font(ReviewFont.caption)
                        if thread.messages.count > 1 {
                            DisclosureGroup("Earlier messages") {
                                ForEach(thread.messages.dropLast()) { CodeMessageView(message: $0) }
                            }
                        }
                        if let latest = thread.messages.last {
                            CodeMessageView(message: latest)
                        }
                        Text("Your reply").font(ReviewFont.headline)
                    }
                    ReviewProse(source: draft.publicationBody, collapsible: false)
                        .environment(\.reviewMarkdownLinks, .pull(draft.anchor))
                }
            }
            Section {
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
                }.disabled(code.busy || !ready)
            }
        }
        .environment(\.reviewMarkdownLinks, .pull(preview.scope.id, revision: preview.scope.head))
        .navigationTitle("Review before sending")
    }

    private var ready: Bool {
        guard code.current, code.issue == nil, code.state?.issue == nil else { return false }
        if let existing {
            return existing.stage == .ready || existing.stage == .pending
        }
        return code.canPreview && Set(preview.drafts.map(\.version)) == code.selected
    }
}

import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct CodeDiscussionView: View {
    let reader: PullReader
    @Bindable var code: CodeReader
    var threadID: String?
    private var page: CodeReader.Page? {
        threadID != nil ? code.path.last : code.listPath.last
    }

    @Environment(\.reviewStyle) private var style
    @Environment(\.libraryNavigation) private var navigation

    private var handlesErrors: Bool {
        let showThread = code.threadCardID != nil && navigation?.focus != .discussion
        return showThread == (threadID != nil)
    }

    var body: some View {
        VStack(spacing: 0) {
            DiscussionHeader(title: title, back: back) {
                if let thread {
                    CodeThreadActions(reader: reader, code: code, thread: thread)
                        .id(thread.id)
                } else if page == nil {
                    DiscussionRefresh(code: code)
                }
            }
            NavigationStack(path: threadID == nil ? $code.listPath : $code.replyPath) {
                Group {
                    if let threadID {
                        CodeThreadView(reader: reader, code: code, id: threadID)
                    } else {
                        CodeDiscussionList(code: code)
                    }
                }
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: CodeReader.Page.self) { page in
                    destination(page).toolbar(.hidden, for: .navigationBar)
                }
            }
        }
        .environment(\.allowsGitHubPreviews, true)
        .environment(\.conversationFont, style.conversation.message)
        .environment(\.reviewMarkdownLinks, .pull(reader.review.metadata.summary))
        .alert(
            "Code discussion",
            isPresented: failure(code, active: handlesErrors),
        ) {
            Button("OK") { code.operationIssue = nil }
        } message: { Text(code.operationIssue ?? "") }
    }

    private var title: String {
        switch page {
            case .preview: "Review before sending"
            case .exchange: "Private answer"
            case .question: "Private question"
            case .delivery: "Delivery history"
            case .thread: "Thread"
            case .editor, nil: "Discussion"
        }
    }

    private var back: (() -> Void)? {
        guard page != nil else { return nil }
        return {
            if !code.path.isEmpty {
                code.path.removeLast()
            }
        }
    }

    private var thread: CodeThread? {
        let id: String?
        switch page {
            case let .thread(value): id = value
            case let .editor(key): id = code.editors[key]?.thread
            default: return nil
        }
        guard let id else { return nil }
        return code.feedback?.threads.first { $0.id == id }
    }

    @ViewBuilder private func destination(_ page: CodeReader.Page) -> some View {
        switch page {
            case .thread: EmptyView()
            case let .delivery(id):
                DeliveryHistory(code: code, focus: id)
            case let .editor(id):
                if let editor = code
                    .editors[id]
                {
                    CodeEditorView(reader: reader, code: code, editor: editor)
                }
            case let .question(anchor, previous):
                CodeQuestionView(code: code, anchor: anchor, previous: previous)
            case let .exchange(id):
                if let exchange = code.state?.questions.first(where: { $0.id == id }) {
                    CodeAnswerView(code: code, exchange: exchange)
                }
            case let .preview(id, preview):
                CodeSubmissionView(code: code, id: id, preview: preview)
        }
    }
}

private struct DeliveryHistory: View {
    let code: CodeReader
    let focus: UUID?
    @Environment(\.reviewStyle) private var style

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                if let state = code.state, code.hasDelivery {
                    VStack(alignment: .leading, spacing: style.conversation.gap) {
                        CodeDeliveryList(code: code, state: state)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(style.conversation.inset)
                    .onAppear {
                        if let focus {
                            proxy.scrollTo(focus, anchor: .top)
                        }
                    }
                } else {
                    Text("No deliveries yet.")
                }
            }
            .refreshable { await code.refresh() }
            .background(style.deck.surface)
        }
    }
}

private struct DiscussionRefresh: View {
    let code: CodeReader

    var body: some View {
        Menu {
            Link("Open PR on GitHub", destination: code.review.metadata.summary.id.url)
            if code.hasDelivery {
                Button("Delivery history", systemSymbol: .clock) { code.open(.delivery(nil)) }
            }
            Button("Refresh", systemSymbol: .arrowClockwise) { Task { await code.refresh() } }
            if let feedback = code.feedback {
                Text("Last complete GitHub read \(feedback.refreshed.formatted())")
            }
        } label: {
            Label("Discussion options", systemSymbol: .ellipsis)
        }
        .menuIndicator(.hidden)
    }
}

@MainActor func failure(_ code: CodeReader, active: Bool = true) -> Binding<Bool> {
    Binding(get: { active && code.operationIssue != nil }, set: {
        if active, !$0 {
            code.operationIssue = nil
        }
    })
}

extension CodeThread {
    var status: String {
        (resolved ? "Resolved" : "Open") + (outdated ? " · Outdated" : "") + " · \(messages.count) \(messages.count == 1 ? "message" : "messages")"
    }
}

struct CodeMessageView: View {
    let message: CodeMessage

    @Environment(\.reviewStyle) private var style

    var body: some View {
        VStack(alignment: .leading, spacing: style.conversation.spacing) {
            DiscussionByline(
                author: message.author ?? "GitHub",
                role: message.mine ? .reviewer : .participant,
                timestamp: message.updated,
                link: message.url,
                state: message.state
                    .map { $0.replacingOccurrences(of: "_", with: " ").capitalized },
            )
            if !message.body.isEmpty {
                GitHubMessageBody(source: message.body)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct CodeAnchorView: View {
    let anchor: CodeAnchor

    var body: some View {
        VStack(alignment: .leading) {
            Text(verbatim: anchor.label).font(ReviewFont.subheadline).textSelection(.enabled)
            Text(verbatim: String(anchor.commit.prefix(12)))
                .font(ReviewFont.caption.monospaced()).foregroundStyle(.secondary)
            CodeQuote(text: anchor.quote)
        }
    }
}

struct CodeQuote: View {
    let text: String
    @Environment(\.reviewStyle) private var style

    var body: some View {
        if !text.isEmpty {
            MarginQuote(rule: style.discussion.codeRule) {
                Text(verbatim: text).font(style.reader.code).textSelection(.enabled)
            }
        }
    }
}

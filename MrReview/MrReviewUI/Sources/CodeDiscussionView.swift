import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct CodeDiscussionView: View {
    let reader: PullReader
    @Bindable var code: CodeReader

    var body: some View {
        NavigationStack(path: $code.path) {
            ScrollViewReader { proxy in
                List {
                    status
                    CodeDraftList(code: code)
                    privateQuestions
                    if let state = code.state {
                        CodeDeliveryList(code: code, state: state)
                    }
                    discussions
                }
                .onAppear {
                    if let id = code
                        .deliveryFocus
                    {
                        proxy.scrollTo(id, anchor: .top); code.deliveryFocus = nil
                    }
                }
            }
            .navigationTitle("Code discussion")
            .refreshable { await code.refresh() }
            .navigationDestination(for: CodeReader.Page.self) { page in
                switch page {
                    case let .thread(id):
                        CodeThreadView(reader: reader, code: code, id: id)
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
            .toolbar {
                Button("Refresh", systemSymbol: .arrowClockwise) { Task { await code.refresh() } }
                Button("Done") { code.presented = false }
            }
        }
        .environment(\.reviewMarkdownLinks, .pull(reader.review.metadata.summary))
        .alert("Code discussion", isPresented: failure(code)) {
            Button("OK") { code.operationIssue = nil }
        } message: { Text(code.operationIssue ?? "") }
    }

    private var status: some View {
        Section {
            let id = code.review.metadata.summary.id
            Link("\(id.repository) #\(id.number) on GitHub", destination: id.url)
            if let issue = code.issue ?? code.state?.issue {
                Text(verbatim: issue)
            }
            if let feedback = code.feedback {
                Text("Last complete GitHub read \(feedback.refreshed.formatted())")
                    .font(ReviewFont.caption)
                if !code
                    .current
                {
                    Text("The PR moved. Open the current comparison to place these discussions.")
                }
                if !feedback.pending.isEmpty {
                    Link(
                        "Finish pending review on GitHub",
                        destination: code.pendingFocus
                            .flatMap { url in
                                feedback.pending.contains { $0.summary.url == url } ? url : nil
                            } ??
                            feedback.pending.first?.summary.url ?? id.url,
                    )
                    Text(
                        "A review started elsewhere stays on GitHub. For a submission started here, inspect its delivery status below.",
                    )
                }
            } else if code.state == nil, code.issue == nil {
                ProgressView("Reading GitHub")
            } else {
                Text("GitHub discussion is unavailable.")
            }
            if !code.review.plans
                .isEmpty
            {
                Text("Open Plans in the PR header for separate Git-backed discussions.")
                    .font(ReviewFont.footnote)
            }
        }
    }

    @ViewBuilder private var privateQuestions: some View {
        if let state = code.state, !state.questions.isEmpty {
            Section("Private questions") {
                ForEach(state.questions) { exchange in
                    NavigationLink(value: CodeReader.Page.exchange(exchange.id)) {
                        VStack(alignment: .leading) {
                            ReviewExcerpt(source: exchange.question.text, navigationLabel: true)
                                .lineLimit(3)
                            Text(verbatim: exchange.question.anchor.label).font(ReviewFont.caption)
                            if let issue = exchange.issue {
                                Text(verbatim: issue)
                            }
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder private var discussions: some View {
        if let feedback = code.feedback {
            Section("GitHub threads (\(feedback.threads.count))") {
                ForEach(feedback.threads) { thread in
                    NavigationLink(value: CodeReader.Page.thread(thread.id)) {
                        VStack(alignment: .leading) {
                            Text(verbatim: thread.path).font(ReviewFont.headline)
                            Text(thread.status).font(ReviewFont.caption)
                            ReviewExcerpt(
                                source: thread.messages.first?.body ?? "No readable message",
                                navigationLabel: true,
                            )
                            .lineLimit(3)
                        }
                    }
                }
            }
            Section("GitHub reviews") {
                ForEach(feedback.reviews) { review in
                    DisclosureGroup(review.summary.author ?? "Review") {
                        CodeMessageView(message: review.summary)
                        ForEach(review.messages) { CodeMessageView(message: $0) }
                    }
                }
            }
            Section("PR conversation") {
                ForEach(feedback.conversation) { CodeMessageView(message: $0) }
            }
        }
    }
}

@MainActor func failure(_ code: CodeReader) -> Binding<Bool> {
    Binding(get: { code.operationIssue != nil }, set: {
        if !$0 {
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

    var body: some View {
        VStack(alignment: .leading) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline) { byline }
                VStack(alignment: .leading) { byline }
            }
            ReviewProse(source: message.body, collapsible: false)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private var byline: some View {
        Link(message.author ?? "GitHub", destination: message.url)
            .font(ReviewFont.headline).tint(.primary)
        Text([message.state, message.updated].compactMap(\.self).joined(separator: " · "))
            .font(ReviewFont.caption).foregroundStyle(.secondary)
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

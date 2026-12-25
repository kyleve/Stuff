import MrReviewAPI
import SwiftUI
import UIKit

@MainActor @Observable
final class CodeQuestionDraft {
    let code: CodeReader
    let anchor: CodeAnchor
    let previous: UUID?
    private var selected: CodeOrigin?
    private var attempt: CodeQuestion?
    private var edit = UUID()
    var text = "" {
        didSet {
            guard !oldValue.utf8.elementsEqual(text.utf8) else { return }
            edit = UUID()
        }
    }

    init(code: CodeReader, anchor: CodeAnchor, previous: UUID?) {
        self.code = code
        self.anchor = anchor
        self.previous = previous
        // Relinking a PR can replace the sole conversation without changing its
        // label. Keep the original consent ID until the reviewer chooses another.
        if let previous {
            selected = code.state?.questions.first { $0.id == previous }?.question.origin
        } else if let origins = code.state?.origins, origins.count == 1 {
            selected = origins.first
        }
    }

    var origins: [CodeOrigin] {
        code.state?.origins ?? []
    }

    var origin: CodeOrigin? {
        get {
            guard let selected, origins.contains(selected) else { return nil }
            return selected
        }
        set {
            guard previous == nil, selected != newValue else { return }
            selected = newValue
            edit = UUID()
        }
    }

    var disconnected: Bool {
        selected != nil && origin == nil
    }

    var canSend: Bool {
        !code.busy && origin != nil && !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func send() {
        let page = CodeReader.Page.question(anchor, previous)
        guard canSend, let origin, let request = code.discussionRequest,
              code.path.last == page else { return }
        let sentEdit = edit
        let question: CodeQuestion
        if let attempt, attempt.origin == origin, attempt.text.utf8.elementsEqual(text.utf8) {
            question = attempt
        } else {
            question = CodeQuestion(
                id: UUID(),
                anchor: anchor,
                origin: origin,
                previous: previous,
                text: text,
            )
            attempt = question
        }
        code.perform(.ask(question)) { [weak self] in
            guard let self, code.discussionRequest == request, code.path.last == page,
                  edit == sentEdit else { return }
            code.path = [.exchange(question.id)]
        }
    }
}

struct CodeQuestionView: View {
    @State private var draft: CodeQuestionDraft

    init(code: CodeReader, anchor: CodeAnchor, previous: UUID?) {
        _draft = State(initialValue: CodeQuestionDraft(
            code: code,
            anchor: anchor,
            previous: previous,
        ))
    }

    var body: some View {
        @Bindable var draft = draft
        List {
            ConversationSection(title: "Ask privately") {
                Text(
                    "Only the selected excerpt and conversation history are available to the agent. Questions and answers stay out of Git and GitHub. Your Codex provider may receive the excerpt and retain history.",
                )
                CodeAnchorView(anchor: draft.anchor)
                QuestionDestination(draft: draft)
                TextField("Private question", text: $draft.text, axis: .vertical).lineLimit(3...)
                    .textFieldStyle(.plain).discussionEditor()
                Button("Ask now", action: draft.send)
                    .disabled(!draft.canSend)
            }
        }
        .conversationList()
    }
}

private struct QuestionDestination: View {
    @Bindable var draft: CodeQuestionDraft

    var body: some View {
        if draft.previous != nil, draft.origin == nil {
            Text(
                "The original conversation is unavailable. Start a new question to choose another.",
            )
        } else if draft.origins.isEmpty {
            Text(
                "Ask your planning agent to connect the PR or its registered plan to a Codex conversation on the mini.",
            )
        } else if draft.previous == nil, draft.origins.count > 1 || draft.origin == nil {
            if draft.disconnected {
                Text("The linked conversation changed. Choose where to send this question.")
            }
            Picker("Conversation", selection: $draft.origin) {
                Text("Choose a conversation").tag(nil as CodeOrigin?)
                ForEach(draft.origins) { Text(verbatim: $0.label).tag(Optional($0)) }
            }
        } else if let origin = draft.origin {
            Text(verbatim: origin.label)
        }
    }
}

struct CodeAnswerView: View {
    let code: CodeReader
    let exchange: CodeExchange
    @State private var excerpt = ""

    var body: some View {
        List {
            ConversationSection(title: "Private · " + exchange.question.origin.label) {
                CodeAnchorView(anchor: exchange.question.anchor)
                ReviewProse(source: exchange.question.text)
                if let issue = exchange.issue {
                    Text(verbatim: issue)
                }
                if let answer = exchange.answer {
                    AnswerSelection(answer: answer, excerpt: $excerpt)
                    Button("Ask a follow-up") { code.open(.question(
                        exchange.question.anchor,
                        exchange.id,
                    )) }
                } else if exchange.issue == nil {
                    ProgressView("Waiting for the agent")
                }
                Button("Refresh answer") { Task { await code.refresh() } }
            }
            if exchange.question.anchor.target.comparison != code.review.diff.id {
                Link(
                    "Open original comparison to make a draft",
                    destination: exchange.question.anchor.destination.url,
                )
            } else if exchange.answer != nil {
                ConversationSection(title: "Copy to a private GitHub draft") {
                    if excerpt.isEmpty {
                        Text(
                            "Select only the words you want to share. The draft will credit the agent. Copying sends nothing.",
                        )
                    } else {
                        Text(verbatim: excerpt)
                        Button("Copy to new draft") { code.edit(
                            exchange.question.anchor,
                            excerpt: excerpt,
                        ) }
                        ForEach(
                            code.drafts
                                .filter { $0.anchor.target.comparison == code.review.diff.id },
                            id: \.version,
                        ) { draft in
                            Button {
                                code.edit(
                                    draft.anchor,
                                    thread: draft.threadID,
                                    saved: draft,
                                    excerpt: excerpt,
                                )
                            } label: {
                                VStack(alignment: .leading) {
                                    Text("Append to \(draft.anchor.label)")
                                    ReviewExcerpt(source: draft.body, navigationLabel: true)
                                        .lineLimit(3)
                                }
                            }
                        }
                    }
                }
            }
        }
        .environment(\.reviewMarkdownLinks, .privateAnswer(exchange.question.anchor))
        .conversationList()
    }
}

/// A single text view lets a selection span several Markdown blocks.
/// The author can edit the copied words in the separate GitHub draft.
private struct AnswerSelection: UIViewRepresentable {
    let answer: String
    @Binding var excerpt: String
    @Environment(\.reviewMarkdownLinks) private var links
    @Environment(\.reviewStyle) private var style
    @Environment(\.reviewSyntax) private var syntax
    @Environment(\.fontResolutionContext) private var fontContext
    @Environment(\.openURL) private var openURL

    func makeCoordinator() -> Coordinator {
        Coordinator($excerpt)
    }

    func makeUIView(context: Context) -> UITextView {
        let view = UITextView()
        view.delegate = context.coordinator
        view.isEditable = false
        view.isScrollEnabled = false
        view.backgroundColor = .clear
        return view
    }

    func updateUIView(_ view: UITextView, context: Context) {
        context.coordinator.selection = $excerpt
        let coordinator = context.coordinator
        coordinator.open = openURL
        let font = style.reader.body
        let base = font.resolve(in: fontContext).ctFont as UIFont
        let sameAnswer = coordinator.answer?.utf8.elementsEqual(answer.utf8) == true
        guard !sameAnswer || coordinator.links != links || coordinator.font != base ||
            coordinator.generation != syntax?.generation || coordinator.palette != style.syntax
        else { return }
        let selected = sameAnswer ? view.selectedRange : nil
        coordinator.highlighting?.cancel()
        coordinator.generation = syntax?.generation
        coordinator.palette = style.syntax
        coordinator.answer = answer
        coordinator.links = links
        coordinator.font = base
        var fences = [ReviewMarkdown.Fence]()
        let text = ReviewMarkdown(answer, links: links).linearText { fences.append($0) }
        var styled = text
        styled.uiKit.foregroundColor = .label
        for (intent, range) in text.runs[\.inlinePresentationIntent] {
            styled[range].uiKit.font = readingFont(font, intent: intent)
                .resolve(in: fontContext).ctFont as UIFont
            if intent?.contains(.strikethrough) == true {
                styled[range].uiKit.strikethroughStyle = .single
            }
        }
        view.attributedText = NSAttributedString(styled)
        if let selected {
            view.selectedRange = selected
        }
        guard let syntax, !fences.isEmpty else { return }
        let palette = style.syntax
        coordinator.highlighting = Task { @MainActor [weak view] in
            for fence in fences {
                guard !Task.isCancelled else { return }
                guard let runs = await syntax.snippet(fence.source, language: fence.language),
                      !runs.isEmpty else { continue }
                guard let view, !Task.isCancelled else { return }
                // Replacing attributedText after the user starts selecting would
                // discard a cross-block selection. Only change foreground colors.
                let storage = view.textStorage
                storage.beginEditing()
                for span in SyntaxText.ranges(fence.source, runs: runs) {
                    var range = NSRange(span.range, in: fence.source)
                    range.location += fence.utf16Offset
                    storage.addAttribute(
                        .foregroundColor,
                        value: palette.color(span.kind),
                        range: range,
                    )
                }
                storage.endEditing()
            }
        }
    }

    static func dismantleUIView(_ uiView: UITextView, coordinator: Coordinator) {
        coordinator.highlighting?.cancel()
        uiView.delegate = nil
    }

    func sizeThatFits(
        _ proposal: ProposedViewSize,
        uiView: UITextView,
        context _: Context,
    ) -> CGSize? {
        guard let width = proposal.width else { return nil }
        return uiView.sizeThatFits(.init(width: width, height: .greatestFiniteMagnitude))
    }

    final class Coordinator: NSObject, UITextViewDelegate {
        var selection: Binding<String>
        var open: OpenURLAction?
        var generation: UUID?
        var palette: MrReviewStylesheet.Syntax?
        var highlighting: Task<Void, Never>?
        var font: UIFont?
        var answer: String?
        var links: ReviewMarkdown.Links?
        init(_ selection: Binding<String>) {
            self.selection = selection
        }

        func textView(
            _: UITextView,
            primaryActionFor textItem: UITextItem,
            defaultAction _: UIAction,
        ) -> UIAction? {
            guard case let .link(url) = textItem.content else { return nil }
            return UIAction { [weak self] _ in self?.open?(url) }
        }

        func textView(
            _: UITextView,
            menuConfigurationFor _: UITextItem,
            defaultMenu _: UIMenu,
        ) -> UITextItem.MenuConfiguration? {
            nil
        }

        func textViewDidChangeSelection(_ textView: UITextView) {
            selection.wrappedValue = textView.selectedTextRange.flatMap(textView.text(in:)) ?? ""
        }
    }
}

import MrReviewAPI
import SwiftUI
import UIKit

struct CodeQuestionView: View {
    let code: CodeReader
    let anchor: CodeAnchor
    let previous: UUID?
    @State private var text = ""
    @State private var choice: CodeOrigin?
    @State private var attempt: CodeQuestion?

    private var origins: [CodeOrigin] {
        code.state?.origins ?? []
    }

    private var origin: CodeOrigin? {
        if let previous {
            return code.state?.questions.first { $0.id == previous }?.question.origin
        }
        return choice ?? (origins.count == 1 ? origins.first : nil)
    }

    var body: some View {
        Form {
            Section("Ask privately") {
                Text(
                    "Only the selected excerpt and conversation history are available to the agent. Questions and answers stay out of Git and GitHub. Your Codex provider may receive the excerpt and retain history.",
                )
                CodeAnchorView(anchor: anchor)
                if origins.isEmpty {
                    Text(
                        "Ask your planning agent to connect the PR or its registered plan to a Codex conversation on the mini.",
                    )
                } else if previous == nil, origins.count > 1 {
                    Picker("Conversation", selection: $choice) {
                        Text("Choose a conversation").tag(nil as CodeOrigin?)
                        ForEach(origins) { Text(verbatim: $0.label).tag(Optional($0)) }
                    }
                } else if let origin {
                    Text(verbatim: origin.label)
                }
                TextField("Private question", text: $text, axis: .vertical).lineLimit(3...)
                Button("Ask now") { send() }
                    .disabled(code.busy || origin.map { !origins.contains($0) } ?? true ||
                        text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .navigationTitle("Private question")
    }

    private func send() {
        guard let origin, origins.contains(origin) else { return }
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
        code.perform(.ask(question)) {
            code.path = [.exchange(question.id)]
        }
    }
}

struct CodeAnswerView: View {
    let code: CodeReader
    let exchange: CodeExchange
    @State private var excerpt = ""

    var body: some View {
        Form {
            Section("Private · " + exchange.question.origin.label) {
                CodeAnchorView(anchor: exchange.question.anchor)
                Text(verbatim: exchange.question.text)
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
                Section("Copy to a private GitHub draft") {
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
                                    Text(verbatim: draft.body).lineLimit(3)
                                }
                            }
                        }
                    }
                }
            }
        }.navigationTitle("Private answer")
    }
}

/// A noneditable text view keeps the selection tied to the original answer.
/// The author can edit the copied words in the separate GitHub draft.
private struct AnswerSelection: UIViewRepresentable {
    let answer: String
    @Binding var excerpt: String
    @Environment(\.fontResolutionContext) private var fontContext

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
        // Use the same Dynamic Type and Bold Text settings as the surrounding answer.
        let font = ReviewFont.body.resolve(in: fontContext).ctFont as UIFont
        if view.font != font {
            view.font = font
        }
        if view.text != answer {
            view.text = answer
        }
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
        init(_ selection: Binding<String>) {
            self.selection = selection
        }

        func textViewDidChangeSelection(_ textView: UITextView) {
            selection.wrappedValue = textView.selectedTextRange.flatMap(textView.text(in:)) ?? ""
        }
    }
}

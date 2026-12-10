import MrReviewAPI
import SwiftUI

struct CodeThreadView: View {
    let reader: PullReader
    let code: CodeReader
    let id: String
    @Environment(\.reviewStyle) private var style

    var body: some View {
        Group {
            if let thread = code.feedback?.threads.first(where: { $0.id == id }) {
                DiscussionDock {
                    conversation(thread)
                } composer: {
                    if let anchor = reader.replyAnchor(for: thread) {
                        ReplyPrompt(title: "Draft GitHub reply…") { code.edit(anchor, thread: id) }
                    }
                }
            } else {
                Text("This thread is unavailable. Refresh to check GitHub.")
            }
        }
        .navigationTitle("GitHub thread")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func conversation(_ thread: CodeThread) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: style.discussion.gap) {
                    CodeThreadOrigin(thread: thread)
                    ForEach(thread.messages) { CodeMessageView(message: $0).id($0.id) }
                    CodeThreadActions(reader: reader, code: code, thread: thread)
                }
                .padding(style.discussion.inset)
            }
            .onAppear {
                if let message = code.messageFocus {
                    proxy.scrollTo(message, anchor: .top)
                    code.messageFocus = nil
                }
            }
        }
    }
}

private struct CodeThreadOrigin: View {
    let thread: CodeThread

    var body: some View {
        VStack(alignment: .leading) {
            Text(thread.status).font(ReviewFont.headline)
            Text(verbatim: thread.path).font(ReviewFont.subheadline).textSelection(.enabled)
            if let lines = thread.originalLines {
                Text("Original lines \(lines.lowerBound)–\(lines.upperBound)")
                    .font(ReviewFont.caption)
            }
            if let commit = thread.originalCommit {
                Text("Original commit \(commit)").font(ReviewFont.caption)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
            CodeQuote(text: thread.quote)
        }
    }
}

extension PullReader {
    func replyAnchor(for thread: CodeThread) -> CodeAnchor? {
        guard let code, thread.canReply, let file = code.file(for: thread),
              let anchor = code.anchor(for: thread) ?? codeAnchor(file),
              anchor.path.utf8.elementsEqual(thread.path.utf8) else { return nil }
        return anchor
    }
}

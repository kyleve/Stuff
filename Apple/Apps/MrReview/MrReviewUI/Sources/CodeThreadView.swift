import MrReviewAPI
import SwiftUI

struct CodeThreadView: View {
    let reader: PullReader
    let code: CodeReader
    let id: String
    @Environment(\.reviewStyle) private var style

    var body: some View {
        if let thread = code.feedback?.threads.first(where: { $0.id == id }) {
            DiscussionDock {
                conversation(thread)
            } composer: {
                if let anchor = reader.replyAnchor(for: thread) {
                    ReplyPrompt(title: "Write a GitHub reply…") {
                        code.edit(anchor, thread: id)
                    }
                }
            }
        } else {
            Text("This thread is unavailable. Refresh to check GitHub.")
        }
    }

    func conversation(_ thread: CodeThread) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: style.conversation.gap) {
                    CodeThreadOrigin(reader: reader, code: code, thread: thread)
                    ForEach(thread.messages) { CodeMessageView(message: $0).id($0.id) }
                    ForEach(code.replies(to: id), id: \.version) { draft in
                        Divider()
                        InlineDraft(code: code, draft: draft)
                    }
                }
                .padding(.horizontal, style.conversation.inset)
                .padding(.bottom, style.conversation.inset)
            }
            .onChange(of: code.messageFocus, initial: true) {
                if let message = code.messageFocus,
                   thread.messages.contains(where: { $0.id == message })
                {
                    proxy.scrollTo(message, anchor: .top)
                    code.messageFocus = nil
                }
            }
        }
    }
}

extension PullReader {
    func replyAnchor(for thread: CodeThread) -> CodeAnchor? {
        code?.replyAnchor(for: thread)
    }
}

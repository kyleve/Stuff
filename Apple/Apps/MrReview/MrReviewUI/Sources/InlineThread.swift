import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct InlineThread: View {
    let reader: PullReader
    let code: CodeReader
    let thread: CodeThread
    let replies: [CodeDraft]
    @Environment(\.reviewStyle) private var style

    var body: some View {
        let expanded = code.marks.expanded(thread)
        VStack(alignment: .leading, spacing: 0) {
            disclosure(expanded)
            if expanded {
                VStack(alignment: .leading, spacing: style.conversation.gap) {
                    ForEach(thread.messages) { message in
                        CodeMessageView(message: message)
                    }
                }
                ForEach(replies, id: \.version) { draft in
                    Divider().padding(.top, style.conversation.spacing)
                    InlineDraft(code: code, draft: draft)
                }
                actions
            }
        }
    }

    private func disclosure(_ expanded: Bool) -> some View {
        Button {
            code.marks.toggle(thread)
        } label: {
            HStack(spacing: style.conversation.spacing) {
                Image(systemSymbol: expanded ? .chevronDown : .chevronForward)
                    .accessibilityHidden(true)
                Text(verbatim: label).multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, minHeight: style.conversation.target, alignment: .leading)
            .contentShape(.rect)
        }
        .font(style.conversation.label)
        .foregroundStyle(style.conversation.metadataColor)
        .buttonStyle(.plain)
        .accessibilityValue(expanded ? "Expanded" : "Collapsed")
    }

    private var label: String {
        let location: String = if let side = thread.side, let lines = thread.lines {
            side.lineLabel(lines)
        } else {
            "File"
        }
        let drafts = replies.isEmpty ? "" : " · \(replies.count) private"
        return "\(location) · \(thread.status)\(drafts)"
    }

    private var actions: some View {
        HStack {
            Button("Open thread") { code.open(.thread(thread.id)) }
            Spacer()
            if let anchor = reader.replyAnchor(for: thread) {
                Button("Reply") { code.edit(anchor, thread: thread.id) }
            }
        }
        .buttonStyle(DiscussionActionStyle())
    }
}

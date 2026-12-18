import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct CodeThreadSummary: View {
    let code: CodeReader
    let row: CodeDiscussionIndex.Row
    @Environment(\.reviewStyle) private var style

    var body: some View {
        let tokens = style.conversation
        let selected = row.id == code.threadCardID
        Button { code.open(.thread(row.id)) } label: {
            VStack(alignment: .leading, spacing: tokens.spacing) {
                HStack(alignment: .firstTextBaseline, spacing: tokens.spacing) {
                    if selected, style.sidebar.selectionBorder > 0 {
                        Image(systemSymbol: .checkmark).accessibilityHidden(true)
                    }
                    Text(verbatim: row.title).font(tokens.threadTitle)
                        .lineLimit(style.sidebar.titleLines)
                    Spacer(minLength: 0)
                    if row.imageCount > 0 {
                        Label("\(row.imageCount)", systemSymbol: .photo)
                            .font(tokens.metadata)
                            .foregroundStyle(tokens.metadataColor)
                            .accessibilityLabel("\(row.imageCount) images")
                    }
                }
                if !row.excerpt.isEmpty {
                    ReviewExcerpt(source: row.excerpt, navigationLabel: true)
                        .environment(\.conversationFont, tokens.excerpt)
                        .lineLimit(2)
                }
                Text(verbatim: context).font(tokens.metadata)
                    .foregroundStyle(selected ? Color.accentColor : tokens.metadataColor)
                    .lineLimit(style.sidebar.detailLines)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, tokens.surfaceInset)
            .padding(.horizontal, tokens.spacing)
            .background(
                selected ? Color.accentColor.opacity(tokens.selectionOpacity) : .clear,
                in: .rect(cornerRadius: tokens.sourceRadius),
            )
            .contentShape(.rect)
            .padding(.horizontal, -tokens.spacing)
        }
        .multilineTextAlignment(.leading)
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .help(row.thread.path)
    }

    private var context: String {
        let thread = row.thread
        let file = SidebarFileNames.name(thread.path)
        var parts: [String] = []
        if row.title != file {
            parts.append(file)
        }
        if thread.outdated {
            parts.append("Outdated")
        } else if let lines = thread.lines, let side = thread.side {
            parts.append(side.lineLabel(lines))
        }
        if let author = row.latest?.author {
            parts.append(author)
        }
        let replies = thread.messages.count - 1
        if replies > 0 {
            parts.append(replies == 1 ? "1 reply" : "\(replies) replies")
        }
        if !code.replies(to: row.id).isEmpty {
            parts.append("Private draft")
        }
        return parts.joined(separator: " · ")
    }
}

import SwiftUI

struct ReviewProseBlocks: View {
    let document: ReviewMarkdown
    let compact: Bool
    var isPullDescription = false
    @Environment(\.conversationFont) private var conversationFont
    @Environment(\.reviewStyle) private var style

    var body: some View {
        let spacing = conversationFont == nil ? style.reader.type.blockSpacing : style.conversation
            .blockSpacing
        // Reserve the largest heading for the PR itself. Descriptions that
        // already start at level two keep the normal section hierarchy.
        let nested = isPullDescription && document.blocks.contains {
            if case .heading(1, _) = $0 {
                return true
            }
            return false
        }
        VStack(alignment: .leading, spacing: spacing) {
            ForEach(
                document.blocks.indices.prefix(compact ? 2 : document.blocks.count),
                id: \.self,
            ) { index in
                block(document.blocks[index], nested: nested, first: index == 0)
            }
        }
        .lineLimit(compact ? 3 : nil)
        .lineSpacing(conversationFont == nil ? style.reader.lineSpacing : style.conversation
            .lineSpacing)
        .textSelection(.enabled)
    }

    @ViewBuilder private func block(
        _ value: ReviewMarkdown.Block,
        nested: Bool,
        first: Bool,
    ) -> some View {
        switch value {
            case let .heading(level, title):
                readingText(
                    title,
                    font: style.reader.type.heading(level: nested ? level + 1 : level),
                )
                .padding(
                    .top,
                    isPullDescription && !first && !compact ? style.reader.type.headingInset : 0,
                )
                .accessibilityAddTraits(.isHeader)
            case let .paragraph(text, quoted):
                let font = conversationFont ?? style.reader.body
                if quoted {
                    MarginQuote(rule: .secondary) { readingText(text, font: font) }
                } else {
                    readingText(text, font: font)
                }
            case let .code(text, language): CodeBlock(text: text, language: language)
            case .rule: Divider()
            case let .table(rows): MarkdownTable(rows: compact ? Array(rows.prefix(2)) : rows)
        }
    }
}

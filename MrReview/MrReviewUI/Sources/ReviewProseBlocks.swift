import SwiftUI

struct ReviewProseBlocks: View {
    let document: ReviewMarkdown
    let compact: Bool
    @Environment(\.reviewStyle) private var style

    var body: some View {
        VStack(alignment: .leading, spacing: style.reader.type.blockSpacing) {
            ForEach(
                document.blocks.indices.prefix(compact ? 2 : document.blocks.count),
                id: \.self,
            ) { index in
                block(document.blocks[index])
            }
        }
        .lineLimit(compact ? 3 : nil)
        .lineSpacing(style.reader.lineSpacing)
        .textSelection(.enabled)
    }

    @ViewBuilder private func block(_ value: ReviewMarkdown.Block) -> some View {
        switch value {
            case let .heading(level, title):
                readingText(title, font: style.reader.type.heading(level: level))
                    .accessibilityAddTraits(.isHeader)
            case let .paragraph(text, quoted):
                if quoted {
                    MarginQuote(rule: .secondary) { readingText(text, font: style.reader.body) }
                } else {
                    readingText(text, font: style.reader.body)
                }
            case let .code(text): CodeBlock(text: text)
            case .rule: Divider()
            case let .table(rows): MarkdownTable(rows: compact ? Array(rows.prefix(2)) : rows)
        }
    }
}

import MrReviewAPI
import SwiftUI

func inlineMarkdown(_ source: String) -> AttributedString {
    (try? AttributedString(
        markdown: source,
        options: .init(
            interpretedSyntax: .inlineOnlyPreservingWhitespace,
            appliesSourcePositionAttributes: true,
        ),
    )) ?? AttributedString(source)
}

private func planInlineMarkdown(_ source: String) -> AttributedString {
    inlineMarkdown(source).labelingEmptyImages.resolvingReviewLinks(.plan)
}

extension ReviewBlock {
    /// The server's plain title identifies this section in the navigator. Its source
    /// retains the emphasis and destinations that belong in the heading on the page.
    var formattedHeading: AttributedString {
        if case let .heading(_, title)? = ReviewMarkdown(source, links: .plan).blocks.first {
            return title
        }
        return planInlineMarkdown(text ?? source)
    }
}

struct DocumentBlock: View {
    let block: ReviewBlock
    let loadFigure: FigureLoader
    @Environment(\.reviewStyle) private var style

    var body: some View {
        switch block.kind {
            case .heading:
                readingText(
                    block.formattedHeading,
                    font: style.reader.type.heading(level: block.level),
                )
                .padding(.top, block.level == 1 ? 0 : style.reader.type.headingInset)
                .accessibilityAddTraits(.isHeader)
                .textSelection(.enabled)
            case .paragraph:
                SelectableProse(source: block.source)
            case .quote:
                VStack(alignment: .leading) {
                    ForEach(lines.indices, id: \.self) { index in
                        let text = lines[index].drop(while: { $0 == ">" || $0 == " " })
                        readingText(planInlineMarkdown(String(text)), font: style.reader.body)
                    }
                }
                .lineSpacing(style.reader.lineSpacing)
                .padding(.leading, style.mark.inset)
                .overlay(alignment: .leading) {
                    Rectangle().fill(.secondary).frame(width: style.mark.ruleWidth)
                }
                .textSelection(.enabled)
            case .list:
                VStack(alignment: .leading, spacing: style.reader.paragraphSpacing) {
                    ForEach(lines.indices, id: \.self) { index in
                        readingText(
                            planInlineMarkdown(markdownListItem(lines[index])),
                            font: style.reader.body,
                        )
                    }
                }
                .lineSpacing(style.reader.lineSpacing)
                .textSelection(.enabled)
            case .code: CodeBlock(text: block.text ?? block.source)
            case .diagram, .figure: ReviewFigure(block: block, load: loadFigure)
            case .table: MarkdownTable(source: block.source)
            case .rule: Divider()
            case .raw:
                Text("Unsupported formatting. Showing Markdown.").font(ReviewFont.caption)
                CodeBlock(text: block.source)
        }
    }

    private var lines: [String] {
        block.source.components(separatedBy: "\n")
    }
}

func markdownListItem(_ line: String) -> String {
    let indent = line.prefix(while: \.isWhitespace)
    let text = line.dropFirst(indent.count)
    guard let start = text.first, "-*+".contains(start),
          text.dropFirst().first == " " else { return line }
    let body = text.dropFirst(2)
    if body.hasPrefix("[ ] ") {
        return indent + "☐ " + body.dropFirst(4)
    }
    if body.lowercased().hasPrefix("[x] ") {
        return indent + "☑︎ " + body.dropFirst(4)
    }
    return indent + "• " + body
}

struct CodeBlock: View {
    let text: String
    @Environment(\.reviewStyle) private var style

    var body: some View {
        ScrollView(.horizontal) {
            Text(text).font(style.reader.code).textSelection(.enabled).padding(style.mark.inset)
        }
        .background(style.reader.codeFill, in: RoundedRectangle(cornerRadius: style.reader.radius))
    }
}

/// GFM uses an escaped pipe as cell text, including inside an inline code span.
func markdownTableCells(_ source: String) -> [String] {
    // Git splits on LF. The CR of a Windows line ending is not another cell.
    var line = source.trimmingCharacters(in: .whitespacesAndNewlines)[...]
    if line.first == "|" {
        line.removeFirst()
    }
    var cells = [String]()
    var cell = ""
    var endedWithPipe = false
    var escaped = false
    for character in line {
        if character == "|" {
            if escaped {
                cell.removeLast()
                cell.append(character)
            } else {
                cells.append(cell.trimmingCharacters(in: .whitespaces))
                cell = ""
            }
            endedWithPipe = !escaped
        } else {
            endedWithPipe = false
            cell.append(character)
        }
        escaped = character == "\\" && !escaped
    }
    if !endedWithPipe || cells.isEmpty {
        cells.append(cell.trimmingCharacters(in: .whitespaces))
    }
    return cells
}

struct MarkdownTable: View {
    let rows: [[AttributedString]]
    @Environment(\.reviewStyle) private var style
    init(rows: [[AttributedString]]) {
        self.rows = rows
    }

    init(source: String) {
        if case let .table(parsed)? = ReviewMarkdown(source, links: .plan).blocks.first {
            rows = parsed
            return
        }
        rows = source.split(separator: "\n").enumerated().compactMap { index, line in
            guard index != 1 else { return nil }
            return markdownTableCells(String(line)).map(planInlineMarkdown)
        }
    }

    var body: some View {
        ScrollView(.horizontal) {
            Grid(
                alignment: .topLeading,
                horizontalSpacing: style.reader.spacing,
                verticalSpacing: style.mark.inset,
            ) {
                ForEach(rows.indices, id: \.self) { index in
                    GridRow {
                        ForEach(rows[index].indices, id: \.self) { column in
                            readingText(
                                rows[index][column],
                                font: index == 0 ? style.reader.body.bold() : style.reader.body,
                            )
                            .lineSpacing(style.reader.lineSpacing)
                            .frame(maxWidth: style.reader.width / 2, alignment: .leading)
                            .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    if index == 0 {
                        Divider().gridCellUnsizedAxes(.horizontal)
                    }
                }
            }
            .textSelection(.enabled)
        }
    }
}

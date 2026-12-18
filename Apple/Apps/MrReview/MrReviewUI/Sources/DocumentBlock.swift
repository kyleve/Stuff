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
    var figureReady: (() -> Void)?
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
            case .quote, .list:
                ReviewProseBlocks(
                    document: ReviewMarkdown(block.source, links: .plan),
                    compact: false,
                )
            case .code: CodeBlock(text: block.text ?? block.source, language: block.language)
            case .diagram, .figure:
                ReviewFigure(block: block, load: loadFigure, reportSize: { _ in figureReady?() })
            case .table: MarkdownTable(source: block.source)
            case .rule: Divider()
            case .raw:
                Text("Unsupported formatting. Showing Markdown.").font(ReviewFont.caption)
                CodeBlock(text: block.source)
        }
    }
}

/// A backslash escapes the newline only if it isn't itself escaped.
func markdownHardBreak(after line: some StringProtocol) -> Bool {
    let body = line.last == "\r" ? line.dropLast() : line[...]
    if body.hasSuffix("  ") {
        return true
    }
    return !body.reversed().prefix(while: { $0 == "\\" }).count.isMultiple(of: 2)
}

func markdownTaskMarker(_ text: some Collection<Character>) -> String? {
    if text.starts(with: "[ ] ") {
        return "☐ "
    }
    if text.starts(with: "[x] ") || text.starts(with: "[X] ") {
        return "☑︎ "
    }
    return nil
}

func markdownListItem(_ line: String) -> String {
    let indent = line.prefix(while: \.isWhitespace)
    let text = line.dropFirst(indent.count)
    guard let start = text.first, "-*+".contains(start),
          text.dropFirst().first == " " else { return line }
    let body = text.dropFirst(2)
    if let marker = markdownTaskMarker(body) {
        return indent + marker + body.dropFirst(4)
    }
    return indent + "• " + body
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

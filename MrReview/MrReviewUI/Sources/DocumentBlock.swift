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

struct DocumentBlock: View {
    let block: ReviewBlock
    let loadFigure: FigureLoader
    @Environment(\.reviewStyle) private var style

    var body: some View {
        switch block.kind {
            case .heading:
                Text(block.text ?? block.source)
                    .font(style.reader.type.heading(level: block.level))
                    .padding(.top, block.level == 1 ? 0 : style.reader.type.headingInset)
                    .accessibilityAddTraits(.isHeader)
                    .textSelection(.enabled)
            case .paragraph:
                SelectableProse(source: block.source)
            case .quote:
                VStack(alignment: .leading) {
                    ForEach(lines.indices, id: \.self) { index in
                        Text(inlineMarkdown(String(lines[index]
                                .drop(while: { $0 == ">" || $0 == " " }))))
                    }
                }
                .font(style.reader.body)
                .lineSpacing(style.reader.lineSpacing)
                .padding(.leading, style.mark.inset)
                .overlay(alignment: .leading) {
                    Rectangle().fill(.secondary).frame(width: style.mark.ruleWidth)
                }
                .textSelection(.enabled)
            case .list:
                VStack(alignment: .leading, spacing: style.reader.paragraphSpacing) {
                    ForEach(lines.indices, id: \.self) { index in
                        Text(inlineMarkdown(markdownListItem(lines[index])))
                    }
                }
                .font(style.reader.body)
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

struct MarkdownTable: View {
    let rows: [[AttributedString]]
    @Environment(\.reviewStyle) private var style
    init(rows: [[AttributedString]]) {
        self.rows = rows
    }

    init(source: String) {
        rows = source.split(separator: "\n").enumerated().compactMap { index, line in
            guard index != 1 else { return nil }
            var value = line.trimmingCharacters(in: .whitespaces)
            if value.hasPrefix("|") {
                value.removeFirst()
            }
            if value.hasSuffix("|") {
                value.removeLast()
            }
            var fields = [""]
            for character in value {
                if character == "|", !fields[fields.count - 1].hasSuffix("\\") {
                    fields.append("")
                } else {
                    fields[fields.count - 1].append(character)
                }
            }
            return fields.map { inlineMarkdown($0.trimmingCharacters(in: .whitespaces)) }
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

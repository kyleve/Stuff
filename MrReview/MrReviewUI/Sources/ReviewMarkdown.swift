import Foundation

extension AttributedString {
    /// An image without alt text is an invisible attachment character.
    /// Keep its enclosing paragraph, list or table when replacing it.
    var labelingEmptyImages: AttributedString {
        guard characters.contains("\u{fffc}") else { return self }
        var result = AttributedString()
        for run in runs {
            let content = self[run.range]
            if run.imageURL != nil, content.characters.contains("\u{fffc}") {
                let label = String(content.characters).replacingOccurrences(
                    of: "\u{fffc}",
                    with: "Image",
                )
                result += AttributedString(label, attributes: run.attributes)
            } else {
                result += AttributedString(content)
            }
        }
        return result
    }

    /// GitHub text can contain arbitrary destinations. Keep image descriptions as text.
    /// Only an explicit tap on an ordinary web link may leave the reader.
    var reviewInline: AttributedString {
        var result = self
        result.imageURL = nil
        for (link, range) in runs[\.link] {
            guard let link else { continue }
            if link.scheme?.lowercased() != "https" || (link.host ?? "").isEmpty ||
                link.user != nil || link.password != nil
            {
                result[range].link = nil
            }
        }
        return result
    }
}

/// Foundation parses the whole message so reference links, nested lists and fenced
/// code keep their context. SwiftUI Text draws inline styles but needs separate
/// views for these block layouts.
struct ReviewMarkdown {
    enum Block {
        case heading(Int, AttributedString)
        case paragraph(AttributedString, quoted: Bool)
        case code(String)
        case rule
        case table([[AttributedString]])
    }

    let blocks: [Block]
    let transformed: Bool

    init(_ source: String) {
        guard let parsed = try? AttributedString(markdown: source),
              !parsed.characters.isEmpty
        else {
            blocks = [.paragraph(AttributedString(source), quoted: false)]
            transformed = false
            return
        }
        transformed = !parsed.characters.elementsEqual(source)
        let markdown = parsed.labelingEmptyImages.reviewInline
        var result = [Block]()
        var items = Set<Int>()
        var table = Table()
        for (intent, range) in markdown.runs[\.presentationIntent] {
            let parts = intent?.components ?? []
            var text = AttributedString(markdown[range])
            text.presentationIntent = nil
            if case let .tableCell(column) = parts.first?.kind, parts.count >= 3 {
                if table.id != parts[2].identity, !table.rows.isEmpty {
                    result.append(.table(table.rows))
                    table = Table()
                }
                table.add(text, column: column, row: parts[1], id: parts[2].identity)
                continue
            }
            if !table.rows.isEmpty {
                result.append(.table(table.rows))
                table = Table()
            }
            switch parts.first?.kind {
                case let .header(level): result.append(.heading(level, text))
                case .codeBlock: result.append(.code(String(text.characters)))
                case .thematicBreak: result.append(.rule)
                default:
                    text = Self.listText(text, in: parts, seen: &items)
                    result.append(.paragraph(
                        text,
                        quoted: parts.contains { $0.kind == .blockQuote },
                    ))
            }
        }
        if !table.rows.isEmpty {
            result.append(.table(table.rows))
        }
        blocks = result
    }

    private static func listText(
        _ text: AttributedString,
        in parts: [PresentationIntent.IntentType],
        seen: inout Set<Int>,
    ) -> AttributedString {
        let lists = parts.filter { $0.kind == .orderedList || $0.kind == .unorderedList }
        guard let list = lists.first else { return text }
        for part in parts {
            guard case let .listItem(number) = part.kind else { continue }
            let indent = String(repeating: "    ", count: lists.count - 1)
            let marker = list.kind == .orderedList ? "\(number). " : "• "
            // Several paragraphs can belong to the same item.
            return AttributedString(
                indent + (seen.insert(part.identity).inserted ? marker : "  "),
            ) +
                text
        }
        return text
    }

    /// A single Text can enforce one line budget across block boundaries in the
    /// loading preview and discussion list.
    var excerpt: AttributedString {
        var result = AttributedString()
        for block in blocks.prefix(4) {
            if !result.characters.isEmpty {
                result += AttributedString("\n")
            }
            switch block {
                case var .heading(_, title):
                    title.inlinePresentationIntent = .stronglyEmphasized
                    result += title
                case let .paragraph(text, _): result += text
                case let .code(source):
                    var code = AttributedString(source)
                    code.inlinePresentationIntent = .code
                    result += code
                case .rule: continue
                case let .table(rows):
                    for (index, row) in rows.prefix(4).enumerated() {
                        if index > 0 {
                            result += AttributedString("\n")
                        }
                        for (column, cell) in row.enumerated() {
                            if column > 0 {
                                result += AttributedString("  ·  ")
                            }
                            result += cell
                        }
                    }
            }
        }
        return result
    }

    /// Empty cells have no runs. Use the column index to keep later values
    /// under the right header, even when the entire header is empty.
    private struct Table {
        var id: Int?
        var lastRow: Int?
        var rows = [[AttributedString]]()

        mutating func add(
            _ text: AttributedString,
            column: Int,
            row: PresentationIntent.IntentType,
            id: Int,
        ) {
            self.id = id
            if lastRow != row.identity {
                if rows.isEmpty, row.kind != .tableHeaderRow {
                    rows.append([])
                }
                rows.append([])
                lastRow = row.identity
            }
            let index = rows.count - 1
            while rows[index].count < column {
                rows[index].append(AttributedString())
            }
            rows[index].append(text)
        }
    }
}

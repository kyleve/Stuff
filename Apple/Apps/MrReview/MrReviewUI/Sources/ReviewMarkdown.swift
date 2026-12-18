import Foundation
import MrReviewAPI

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

    func resolvingReviewLinks(_ links: ReviewMarkdown.Links) -> AttributedString {
        var result = self
        result.imageURL = nil
        for (link, range) in runs[\.link] {
            if let link {
                result[range].link = links.destination(link)
            }
        }
        return result
    }
}

/// Foundation parses the whole message so reference links, nested lists and fenced
/// code keep their context. SwiftUI Text draws inline styles but needs separate
/// views for these block layouts.
struct ReviewMarkdown {
    enum Links: Equatable {
        case web
        case plan
        case pull(PullID, revision: String)
        case privateAnswer(CodeAnchor)

        static func pull(_ summary: PullSummary) -> Self {
            .pull(summary.id, revision: summary.head)
        }

        static func pull(_ anchor: CodeAnchor) -> Self {
            .pull(anchor.target.id, revision: anchor.commit)
        }

        func destination(_ link: URL) -> URL? {
            switch self {
                case .web:
                    return MarkdownTarget.isWeb(link) ? link : nil
                case .plan:
                    if MarkdownTarget.isWeb(link) {
                        return link
                    }
                    guard let parts = URLComponents(url: link, resolvingAgainstBaseURL: false),
                          parts.scheme == nil, parts.host == nil, parts.query == nil,
                          !parts.path.hasPrefix("/"), !parts.path.contains("\\") else { return nil }
                    return link
                case let .pull(id, revision):
                    // A fragment by itself belongs to the PR conversation on GitHub.
                    if link.relativeString.hasPrefix("#"),
                       let fragment = URLComponents(url: link, resolvingAgainstBaseURL: false)?
                           .fragment
                    {
                        var page = URLComponents(url: id.url, resolvingAgainstBaseURL: false)
                        page?.fragment = fragment
                        return page?.url
                    }
                    return MarkdownTarget.repositoryURL(
                        link,
                        repository: id.repository,
                        revision: revision,
                        from: "",
                    )
                case let .privateAnswer(anchor):
                    // An older exchange can outlive the comparison that's open now.
                    guard !link.relativeString.hasPrefix("#") else { return nil }
                    return MarkdownTarget.repositoryURL(
                        link,
                        repository: anchor.target.id.repository,
                        revision: anchor.commit,
                        from: "",
                    )
            }
        }
    }

    enum Block {
        case heading(Int, AttributedString)
        case paragraph(AttributedString, quoted: Bool)
        case code(String, language: String?)
        case rule
        case table([[AttributedString]])
    }

    let blocks: [Block]
    let transformed: Bool

    init(_ source: String, links: Links = .web, standaloneItem: Bool = false) {
        guard let parsed = try? AttributedString(markdown: source),
              !parsed.characters.isEmpty
        else {
            blocks = [.paragraph(AttributedString(source), quoted: false)]
            transformed = false
            return
        }
        transformed = !parsed.characters.elementsEqual(source)
        let markdown = parsed.labelingEmptyImages.resolvingReviewLinks(links)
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
                case let .codeBlock(language):
                    result.append(.code(String(text.characters), language: language))
                case .thematicBreak: result.append(.rule)
                default:
                    text = Self.listText(
                        text,
                        in: parts,
                        seen: &items,
                        standaloneItem: standaloneItem,
                    )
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
        standaloneItem: Bool,
    ) -> AttributedString {
        let lists = parts.filter { $0.kind == .orderedList || $0.kind == .unorderedList }
        guard let list = lists.first else { return text }
        // A focus callout already stands for one item from the author's list.
        // Keep any lists nested inside its explanation.
        if standaloneItem, lists.count == 1 {
            return text
        }
        for part in parts {
            guard case let .listItem(number) = part.kind else { continue }
            let indent = String(repeating: "    ", count: lists.count - 1)
            // Several paragraphs can belong to the same item.
            guard seen.insert(part.identity).inserted else {
                return AttributedString(indent + "  ") + text
            }
            if list.kind == .unorderedList, text.runs.first?.inlinePresentationIntent == nil,
               text.runs.first?.link == nil, let marker = markdownTaskMarker(text.characters)
            {
                let start = text.characters.dropFirst(4).startIndex
                return AttributedString(indent + marker) + AttributedString(text[start...])
            }
            let marker = list.kind == .orderedList ? "\(number). " : "• "
            return AttributedString(indent + marker) + text
        }
        return text
    }

    /// A single Text can enforce one line budget across block boundaries in the
    /// discussion and draft lists.
    var excerpt: AttributedString {
        linearText(limit: 4)
    }

    struct Fence {
        let source: String
        let language: String
        let utf16Offset: Int
    }

    /// A single selectable passage lets the owner copy across block boundaries in a private answer.
    /// Keep UIKit offsets as we append. Identical snippets can occur in prose or another fence.
    func linearText(limit: Int = .max, recordFence: ((Fence) -> Void)? = nil) -> AttributedString {
        var result = AttributedString()
        for block in blocks.prefix(limit) {
            if !result.characters.isEmpty {
                result += AttributedString("\n")
            }
            switch block {
                case let .heading(_, title):
                    var heading = title
                    for (intent, range) in title.runs[\.inlinePresentationIntent] {
                        heading[range].inlinePresentationIntent = (intent ?? [])
                            .union(.stronglyEmphasized)
                    }
                    result += heading
                case let .paragraph(text, _): result += text
                case let .code(source, language):
                    if let language, !language.isEmpty {
                        recordFence?(Fence(
                            source: source,
                            language: language,
                            utf16Offset: result.utf16.count,
                        ))
                    }
                    var code = AttributedString(source)
                    code.inlinePresentationIntent = .code
                    result += code
                case .rule: continue
                case let .table(rows):
                    for (index, row) in rows.prefix(limit).enumerated() {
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

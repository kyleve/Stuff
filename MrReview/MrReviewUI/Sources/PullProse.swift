import Foundation
import MrReviewAPI

extension PullBlob {
    enum ReadingFormat {
        case markdown
        case text
    }

    var readingFormat: ReadingFormat? {
        guard mode == "100644" || mode == "100755" else { return nil }
        let suffix = (path as NSString).pathExtension.lowercased()
        if path.hasSuffix(".md.source") {
            let parts = path.split(separator: "/")
            if parts.count >= 7, parts[0] == "Plans", parts[2] == "review", parts[3] == "versions",
               parts[5] == "files"
            {
                return .markdown
            }
        }
        switch suffix {
            case "md", "markdown", "mdown", "mkd": return .markdown
            case "txt", "text": return .text
            default: return nil
        }
    }
}

/// Keep the patch's original row identities. A comment, a fold and a shared
/// link must still address the same source line in either presentation.
struct PullProse: Sendable {
    private var passages: [PullSide: [Int: Passage]] = [:]
    private let file: PullFile
    private var literal: [PullSide: IndexSet] = [:]
    private var tableRows: [PullSide: IndexSet] = [:]

    private let repository: String
    private let mergeBase: String
    private let head: String

    init?(_ patch: PullPatch, repository: String, mergeBase: String, head: String) {
        guard patch.file.old?.readingFormat != nil || patch.file.new?.readingFormat != nil
        else { return nil }
        self.repository = repository
        self.mergeBase = mergeBase
        self.head = head
        file = patch.file
        // Scan both versions before folding or pairing rows. A deleted fence
        // can put the very same context line inside code on just one side.
        for side in [PullSide.old, .new] where file[side]?.readingFormat == .markdown {
            var fence: Substring?
            var lines = IndexSet()
            var previous: Int?
            var table = TableScan()
            for line in patch.lines {
                guard let number = side == .old ? line.old : line.new else { continue }
                // A gap can contain either end of a fence. Only use delimiters
                // we actually have in the current stretch of source.
                if previous != number - 1 {
                    fence = nil
                    table.end()
                }
                previous = number
                let text = line.text.drop(while: \.isWhitespace)
                if fence == nil, !line.text.hasPrefix("    "), !line.text.hasPrefix("\t"),
                   text.first == "|"
                {
                    table.read(line.text, number: number)
                    lines.insert(number)
                    continue
                }
                table.end()
                if let opening = fence {
                    lines.insert(number)
                    let run = text.prefix(while: { $0 == opening.first })
                    if run.count >= opening.count,
                       text.dropFirst(run.count).allSatisfy(\.isWhitespace)
                    {
                        fence = nil
                    }
                } else if line.text.hasPrefix("    ") || line.text.hasPrefix("\t") {
                    lines.insert(number)
                } else if let first = text.first, first == "`" || first == "~" {
                    let run = text.prefix(while: { $0 == first })
                    if run.count >= 3 {
                        fence = run
                        lines.insert(number)
                    }
                }
            }
            literal[side] = lines.subtracting(table.rows)
            tableRows[side] = table.rows
        }
        // Bound preformatting for large generated documents. Later lines still
        // use the same renderer on demand. A context row only displays its new side.
        var remainingBytes = 96 * 1024
        let maximumLines = 512
        for line in patch.lines.prefix(maximumLines) {
            remainingBytes -= line.text.utf8.count
            guard remainingBytes >= 0 else { break }
            let side: PullSide = line.new == nil ? .old : .new
            if let number = line.new ?? line.old, let formatted = format(line, side: side) {
                passages[side, default: [:]][number] = formatted
            }
        }
    }

    /// A hunk can start halfway through a table. Only a visible column header and
    /// matching delimiter on this side establish that its following rows are table cells.
    private struct TableScan {
        var rows = IndexSet()
        private var previous: String?
        private var readingBody = false

        mutating func read(_ source: String, number: Int) {
            if readingBody {
                rows.insert(number)
            } else if let previous, source.contains("-"),
                      source.allSatisfy({ $0.isWhitespace || "|:-".contains($0) }),
                      case .table? = ReviewMarkdown(previous + "\n" + source).blocks.first
            {
                rows.insert(number - 1)
                readingBody = true
                // Keep the delimiter itself literal, including changes to column alignment.
            }
            previous = source
        }

        mutating func end() {
            previous = nil
            readingBody = false
        }
    }

    func passage(_ line: PullLine, side: PullSide) -> Passage? {
        if let number = side == .old ? line.old : line.new,
           let passage = passages[side]?[number]
        {
            return passage
        }
        return format(line, side: side)
    }

    private func format(_ line: PullLine, side: PullSide) -> Passage? {
        guard let number = side == .old ? line.old : line.new,
              let blob = file[side], let format = blob.readingFormat,
              literal[side]?.contains(number) != true else { return nil }
        guard format == .markdown else { return Passage(text: line.text) }
        func resolve(_ url: URL) -> URL? {
            if MarkdownTarget.isWeb(url) {
                return url
            }
            guard !blob.path.hasSuffix(".source"),
                  Data(blob.path.utf8) == blob.rawPath else { return nil }
            return MarkdownTarget.repositoryURL(
                url,
                repository: repository,
                revision: side == .old ? mergeBase : head,
                from: blob.path,
            )
        }
        if tableRows[side]?.contains(number) == true {
            return Passage(tableRow: line.text, resolve: resolve)
        }
        return Passage(markdown: line.text, resolve: resolve)
    }

    struct Passage {
        enum Role: Equatable {
            case body
            case heading(Int)
            case quote
        }

        let role: Role
        let text: AttributedString

        init(text: String) {
            role = .body
            self.text = AttributedString(text)
        }

        init(tableRow source: String, resolve: (URL) -> URL?) {
            role = .body
            var result = AttributedString()
            for (column, cell) in markdownTableCells(source).enumerated() {
                if column > 0 {
                    result += AttributedString("  ·  ")
                }
                result += Self.inline(cell, resolve: resolve)
            }
            text = result
        }

        init(markdown source: String, resolve: (URL) -> URL?) {
            let trimmed = source.drop(while: \.isWhitespace)
            let hashes = trimmed.prefix(while: { $0 == "#" }).count
            let content: String
            if (1 ... 6).contains(hashes), trimmed.dropFirst(hashes).first?.isWhitespace == true {
                role = .heading(hashes)
                content = String(trimmed.dropFirst(hashes + 1))
            } else if trimmed.first == ">" {
                role = .quote
                content = String(trimmed.dropFirst().drop(while: \.isWhitespace))
            } else {
                role = .body
                content = markdownListItem(source)
            }
            let formatted = Self.inline(content, resolve: resolve)
            text = formatted.characters.isEmpty ? AttributedString(source) : formatted
        }

        private static func inline(_ source: String, resolve: (URL) -> URL?) -> AttributedString {
            // Keep a URL-only edit visible even when the link label is identical on both sides.
            let parsed = inlineMarkdown(source).labelingEmptyImages
            var result = AttributedString()
            for (link, image, range) in parsed.runs[\.link, \.imageURL] {
                var label = AttributedString(parsed[range])
                label.link = link.flatMap(resolve)
                label.imageURL = nil
                result += label
                for url in [image, link].compactMap(\.self)
                    where !label.characters.elementsEqual(url.absoluteString)
                {
                    var address = AttributedString(" (\(url.absoluteString))")
                    address.inlinePresentationIntent = .code
                    result += address
                }
            }
            return result.characters.isEmpty ? AttributedString(source) : result
        }
    }
}

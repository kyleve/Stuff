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
    private var tableRows: [PullSide: PullTableContext] = [:]

    private let repository: String
    private let mergeBase: String
    private let head: String

    init?(
        _ patch: PullPatch,
        repository: String,
        mergeBase: String,
        head: String,
        tables: [PullSide: [ReviewBlock]] = [:],
    ) {
        guard patch.file.old?.readingFormat != nil || patch.file.new?.readingFormat != nil
        else { return nil }
        self.repository = repository
        self.mergeBase = mergeBase
        self.head = head
        file = patch.file
        // Scan both versions before folding or pairing rows. A deleted fence
        // can put the very same context line inside code on just one side.
        for side in [PullSide.old, .new] where file[side]?.readingFormat == .markdown {
            let knownCode = side == .old ? patch.oldCodeLines : patch.newCodeLines
            var fence: Substring?
            var lines = IndexSet()
            var previous: Int?
            var candidates = IndexSet()
            for line in patch.lines {
                guard let number = side == .old ? line.old : line.new else { continue }
                // A gap can contain either end of a fence. Only use delimiters
                // we actually have in the current stretch of source.
                if previous != number - 1 {
                    fence = nil
                }
                previous = number
                // A closing fence can be the first delimiter in a hunk.
                // Consume it as part of the known block, never as a new opener.
                if knownCode?.contains(number) == true {
                    lines.insert(number)
                    continue
                }
                let text = line.text.drop(while: \.isWhitespace)
                if fence == nil, !line.text.hasPrefix("    "), !line.text.hasPrefix("\t"),
                   !text.hasPrefix("```"), !text.hasPrefix("~~~"), text.contains("|")
                {
                    candidates.insert(number)
                    if text.first == "|" {
                        lines.insert(number)
                    }
                }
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
            literal[side] = lines
            tableRows[side] = PullTableContext(
                blocks: tables[side],
                lines: patch.lines,
                candidates: candidates,
                side: side,
            ) { cell in
                Passage.inline(cell) { resolve($0, side: side) }
            }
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

    /// Reflow after folding, with both original sides still available for comments.
    /// A focus, line link or disclosure gets its own row even inside a paragraph.
    func paragraphs(in rows: [PullRow]) -> [PullRow] {
        guard file.new?.readingFormat == .markdown || file.old?.readingFormat == .markdown else {
            return rows
        }
        var result: [PullRow] = []
        var previous: PullLine?
        var bytes = 0
        for row in rows {
            guard !row.selected, !row.focused, row.omission == nil, row.omitted == 0,
                  let line = row.after ?? row.before,
                  let part = paragraphPart(line)
            else {
                previous = nil
                result.append(row)
                continue
            }
            // Bound a single text layout and the number of choices in its gutter.
            let length = line.text.utf8.count
            if let prior = previous, let last = result.last,
               last.level == row.level, last.hunk == row.hunk,
               prior.kind == line.kind, part != .item,
               (prior.text.drop(while: \.isWhitespace).first == ">") == (part == .quote),
               line.old.map({ $0 - 1 }) == prior.old, line.new.map({ $0 - 1 }) == prior.new,
               last.continuation.count < 31, bytes + length <= 8192
            {
                result[result.count - 1].continuation.append(line)
                bytes += length
            } else {
                result.append(row)
                bytes = length
            }
            previous = markdownHardBreak(after: line.text) ? nil : line
        }
        return result
    }

    private enum Part {
        case body
        case quote
        case item
    }

    private func paragraphPart(_ line: PullLine) -> Part? {
        guard line.old != nil || line.new != nil, (line.old ?? 1) > 0,
              (line.new ?? 1) > 0 else { return nil }
        for side in [PullSide.old, .new] {
            guard let number = side == .old ? line.old : line.new else { continue }
            guard file[side]?.readingFormat == .markdown,
                  literal[side]?.contains(number) != true, tableRows[side]?[number] == nil
            else { return nil }
        }
        var content = line.text.drop(while: \.isWhitespace)
        let quote = content.first == ">"
        if quote {
            content = content.dropFirst().drop(while: \.isWhitespace)
        }
        // A clipped table may have neither a leading pipe nor a visible header.
        guard let first = content.first, !"#><".contains(first), !content.contains("|"),
              !content.hasPrefix("![")
        else { return nil }
        if "-*_=".contains(first), content.allSatisfy({ $0 == first || $0.isWhitespace }) {
            return nil
        }
        let digits = content.prefix(while: \.isNumber)
        let marker = content.dropFirst(digits.count)
        if let bullet = marker.first, (digits.isEmpty ? "-*+" : ".)").contains(bullet),
           marker.dropFirst().first?.isWhitespace == true
        {
            return quote ? nil : .item
        }
        return quote ? .quote : .body
    }

    func passage(_ line: PullLine, side: PullSide, continuation: [PullLine] = []) -> Passage? {
        if !continuation.isEmpty {
            var source = line.text.trimmingCharacters(in: .newlines)
            for next in continuation {
                var text = next.text.drop(while: \.isWhitespace)
                if text.first == ">" {
                    text = text.dropFirst().drop(while: \.isWhitespace)
                }
                source += " " + text.trimmingCharacters(in: .newlines)
            }
            return Passage(markdown: source) { resolve($0, side: side) }
        }
        if let number = side == .old ? line.old : line.new,
           let passage = passages[side]?[number]
        {
            return passage
        }
        return format(line, side: side)
    }

    private func resolve(_ url: URL, side: PullSide) -> URL? {
        if MarkdownTarget.isWeb(url) {
            return url
        }
        guard let blob = file[side], !blob.path.hasSuffix(".source"),
              Data(blob.path.utf8) == blob.rawPath else { return nil }
        return MarkdownTarget.repositoryURL(
            url,
            repository: repository,
            revision: side == .old ? mergeBase : head,
            from: blob.path,
        )
    }

    private func format(_ line: PullLine, side: PullSide) -> Passage? {
        guard let number = side == .old ? line.old : line.new,
              let format = file[side]?.readingFormat else { return nil }
        guard format == .markdown else { return Passage(text: line.text) }
        if let row = tableRows[side]?[number] {
            let offset = number - row.header.number
            // An edit to alignment is meaningful even when the cell text is identical.
            if offset == 1, line.kind != .context {
                return nil
            }
            return Passage(row: row, offset: offset, source: line.text) { resolve($0, side: side) }
        }
        guard literal[side]?.contains(number) != true else { return nil }
        return Passage(markdown: line.text) { resolve($0, side: side) }
    }

    struct Passage {
        enum Role: Equatable {
            case body
            case heading(Int)
            case quote
        }

        let role: Role
        let text: AttributedString
        private(set) var table: Table?

        struct Table {
            let headers: [AttributedString]
            let cells: [AttributedString]
            let showsHeader: Bool
            let isDivider: Bool
        }

        init(text: String) {
            role = .body
            self.text = AttributedString(text)
        }

        init?(
            row: PullTableContext.Row,
            offset: Int,
            source: String,
            resolve: (URL) -> URL?,
        ) {
            let values = offset > 1 ? markdownTableCells(source) : []
            guard offset < 2 || values.count == row.header.cells.count else { return nil }
            let cells = values.map { Self.inline($0, resolve: resolve) }
            role = .body
            text = AttributedString(source)
            table = Table(
                headers: row.header.cells,
                cells: cells,
                showsHeader: offset == 0 || row.startsExcerpt,
                isDivider: offset == 1,
            )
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

        fileprivate static func inline(
            _ source: String,
            resolve: (URL) -> URL?,
        ) -> AttributedString {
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

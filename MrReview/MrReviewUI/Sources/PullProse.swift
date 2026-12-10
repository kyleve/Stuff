import Foundation
import MrReviewAPI

extension PullBlob {
    enum ReadingFormat {
        case markdown
        case text
    }

    var readingFormat: ReadingFormat? {
        guard mode == "100644" || mode == "100755" else { return nil }
        switch (path as NSString).pathExtension.lowercased() {
            case "md", "markdown", "mdown", "mkd": return .markdown
            case "txt", "text": return .text
            default: return nil
        }
    }
}

/// Keep the patch's original row identities. A comment, a fold and a shared
/// link must still address the same source line in either presentation.
struct PullProse {
    private let file: PullFile
    private var literal: [PullSide: IndexSet] = [:]

    init?(_ patch: PullPatch) {
        guard patch.file.old?.readingFormat != nil || patch.file.new?.readingFormat != nil
        else { return nil }
        file = patch.file
        // Scan both versions before folding or pairing rows. A deleted fence
        // can put the very same context line inside code on just one side.
        for side in [PullSide.old, .new] where file[side]?.readingFormat == .markdown {
            var fence: Substring?
            var lines = IndexSet()
            var previous: Int?
            for line in patch.lines {
                guard let number = side == .old ? line.old : line.new else { continue }
                // A gap can contain either end of a fence. Only use delimiters
                // we actually have in the current stretch of source.
                if previous != number - 1 {
                    fence = nil
                }
                previous = number
                let text = line.text.drop(while: \.isWhitespace)
                if let opening = fence {
                    lines.insert(number)
                    let run = text.prefix(while: { $0 == opening.first })
                    if run.count >= opening.count,
                       text.dropFirst(run.count).allSatisfy(\.isWhitespace)
                    {
                        fence = nil
                    }
                } else if line.text.hasPrefix("    ") || line.text.hasPrefix("\t") || text
                    .first == "|"
                {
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
        }
    }

    func passage(_ line: PullLine, side: PullSide) -> Passage? {
        guard let number = side == .old ? line.old : line.new,
              let format = file[side]?.readingFormat,
              literal[side]?.contains(number) != true else { return nil }
        return format == .markdown ? Passage(markdown: line.text) : Passage(text: line.text)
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

        init(markdown source: String) {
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
            // A changed destination is itself reviewable. Print it beside
            // the label and never fetch an image or open a URL from a patch.
            let parsed = inlineMarkdown(content).labelingEmptyImages
            var result = AttributedString()
            for (link, image, range) in parsed.runs[\.link, \.imageURL] {
                var label = AttributedString(parsed[range])
                label.link = nil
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
            text = result.characters.isEmpty ? AttributedString(source) : result
        }
    }
}

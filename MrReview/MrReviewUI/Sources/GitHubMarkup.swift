import Foundation

/// Extract a gallery from GitHub comments while keeping the surrounding Markdown
/// together for Foundation's paragraph, list, and reference link handling.
struct GitHubMarkup {
    struct Image: Hashable, Sendable {
        let label: String
        let source: URL?
        let link: URL?
    }

    let text: String
    let images: [Image]

    init(_ source: String, links: ReviewMarkdown.Links) {
        guard source.contains("<") || source.contains("![") else {
            text = source
            images = []
            return
        }

        var input = source[...]
        var prose = ""
        var gallery = [Image]()
        var anchor: URL?
        var fence: Substring?
        while let first = input.first {
            if !first.isNewline, source[..<input.startIndex].last?.isNewline != false {
                let line = input.prefix { !$0.isNewline }
                if Self.isCode(line, fence: &fence) {
                    prose += line
                    input = input[line.endIndex...]
                    continue
                }
            }
            if first == "\\" {
                prose += input.prefix(2)
                input = input.dropFirst(2)
            } else if first == "`" {
                let marker = input.prefix { $0 == "`" }
                let end = input[marker.endIndex...].range(of: marker)?.upperBound ?? marker.endIndex
                prose += input[..<end]
                input = input[end...]
            } else if input.hasPrefix("<!--") {
                let end = input.range(of: "-->")?.upperBound ?? input.endIndex
                input = input[end...]
            } else if first == "<" || first == "!" || first == "[",
                      let image = Self.image(in: &input, links: links, anchor: anchor)
            {
                gallery.append(image)
                if prose.last == " " || prose.last?.isNewline != false {
                    input = input.drop { $0 == " " }
                    let next = input.first ?? "\n"
                    if prose.last == " ", next.isNewline || ".,!?;)".contains(next) {
                        prose.removeLast()
                    }
                }
            } else if first == "<", let tag = Tag(input) {
                input = input[tag.end...]
                switch tag.name {
                    case "a":
                        anchor = Self.destination(tag["href"], links: links)
                        if anchor != nil {
                            prose += "["
                        }
                    case "/a":
                        if let anchor {
                            // An image-only anchor belongs to the gallery. For a text link,
                            // delimit the URL so parentheses cannot end the link early.
                            while prose.last?.isWhitespace == true {
                                prose.removeLast()
                            }
                            if prose.last == "[" {
                                prose.removeLast()
                            } else {
                                prose += "](<\(anchor.absoluteString)>)"
                            }
                        }
                        anchor = nil
                    case "br": prose += "  \n"
                    case "hr": prose += "\n\n---\n\n"
                    case "b", "/b", "strong", "/strong", "summary", "/summary": prose += "**"
                    case "i", "/i", "em", "/em": prose += "*"
                    case "s", "/s", "del", "/del": prose += "~~"
                    case "li": prose += "\n- "
                    case "details", "/details", "p", "/p", "div", "/div", "ul", "/ul",
                         "ol", "/ol", "table", "/table", "tr", "/tr": prose += "\n\n"
                    case "/td", "/th": prose += " "
                    case "td", "th", "tbody", "/tbody", "thead", "/thead", "/li",
                         "span", "/span", "small", "/small", "sub", "/sub", "sup", "/sup": break
                    case "code", "kbd", "pre", "script", "style":
                        let end = input.range(of: "</\(tag.name)>", options: .caseInsensitive)
                        var body = input[..<(end?.lowerBound ?? input.endIndex)]
                        input = input[(end?.upperBound ?? input.endIndex)...]
                        if tag.name == "pre" {
                            if let code = Tag(body), code.name == "code",
                               body.hasSuffix("</code>")
                            {
                                body = body[code.end...].dropLast("</code>".count)
                            }
                            prose += "\n\n```\n\(Self.decoded(body))\n```\n\n"
                        } else if tag.name == "code" || tag.name == "kbd" {
                            prose += "`\(Self.decoded(body))`"
                        }
                    default: prose += tag.raw
                }
            } else {
                prose.append(input.removeFirst())
            }
        }
        text = prose.allSatisfy(\.isWhitespace) ? "" : prose.trimmingCharacters(in: .newlines)
        images = gallery
    }

    private static func isCode(_ line: Substring, fence: inout Substring?) -> Bool {
        var unquoted = line
        while unquoted.first == ">" {
            unquoted = unquoted.dropFirst()
            if unquoted.first == " " {
                unquoted = unquoted.dropFirst()
            }
        }
        let content = unquoted.drop { $0.isWhitespace }
        let run = content.prefix { $0 == content.first }
        if let opening = fence {
            if run.first == opening.first, run.count >= opening.count,
               content[run.endIndex...].allSatisfy(\.isWhitespace)
            {
                fence = nil
            }
            return true
        }
        if run.first == "`" || run.first == "~", run.count >= 3 {
            fence = run
            return true
        }
        return unquoted.hasPrefix("    ") || unquoted.hasPrefix("\t")
    }

    /// GitHub often wraps an HTML image in a Markdown link to the file viewer.
    /// Preserve both destinations so only the media URL is used for the preview.
    private static func image(
        in input: inout Substring,
        links: ReviewMarkdown.Links,
        anchor: URL?,
    ) -> Image? {
        let wrapped = input.first == "["
        var rest = wrapped ? input.dropFirst() : input
        let label: String
        let address: String?
        if rest.first == "<", let tag = Tag(rest), tag.name == "img" {
            rest = rest[tag.end...]
            label = tag["alt"] ?? tag["title"] ?? ""
            address = tag["src"]
        } else if rest.first == "!",
                  let match = rest.prefixMatch(of: #/!\[((?:\\.|[^\[\]\\\r\n])*)/#)
        {
            rest = rest[match.range.upperBound...]
            guard let url = markdownURL(&rest) else { return nil }
            label = String(match.1)
            address = url
        } else {
            return nil
        }

        var link = anchor
        if wrapped {
            guard let url = markdownURL(&rest) else { return nil }
            link = destination(url, links: links)
        }
        input = rest
        let title = label.trimmingCharacters(in: .whitespacesAndNewlines)
        return Image(
            label: title.isEmpty ? "Image" : title,
            source: destination(address, links: links),
            link: link,
        )
    }

    private static func markdownURL(_ input: inout Substring) -> String? {
        guard let match = input.prefixMatch(
            of: #/\]\(\s*(<[^<>\r\n]*>|(?:\\.|[^()\\\s]|\([^()\s]*\))+)(?:\s+(?:"[^"]*"|'[^']*'))?\s*\)/#,
        ) else { return nil }
        input = input[match.range.upperBound...]
        let url = match.1
        return String(url.first == "<" ? url.dropFirst().dropLast() : url)
    }

    private static func destination(_ address: String?, links: ReviewMarkdown.Links) -> URL? {
        guard let value = address?.trimmingCharacters(in: .whitespacesAndNewlines),
              !value.isEmpty, let url = URL(string: value) else { return nil }
        return links.destination(url)
    }

    private static func decoded(_ value: Substring) -> String {
        value.replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#39;", with: "'")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&amp;", with: "&")
    }

    private struct Tag {
        let raw: Substring
        let name: String
        let attributes: Substring
        var end: String.Index {
            raw.endIndex
        }

        init?(_ input: Substring) {
            guard let match = input.prefixMatch(
                of: #/<(/?[a-zA-Z][a-zA-Z0-9-]*)(?=\s|/?>)((?:"[^"]*"|'[^']*'|[^"'<>])*)>/#,
            ) else { return nil }
            raw = match.0
            name = match.1.lowercased()
            attributes = match.2
        }

        subscript(key: String) -> String? {
            // Consume whole quoted values. A title containing 'src=' is not an image source.
            for match in attributes.matches(of: #/\s([\w:-]+)\s*=\s*("[^"]*"|'[^']*'|[^\s"'<>]+)/#)
                where match.1.lowercased() == key
            {
                var value = match.2
                if value.first == "\"" || value.first == "'" {
                    value = value.dropFirst().dropLast()
                }
                return GitHubMarkup.decoded(value)
            }
            return nil
        }
    }
}

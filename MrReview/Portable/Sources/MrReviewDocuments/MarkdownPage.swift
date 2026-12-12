import Foundation
import Markdown
import MrReviewAPI

struct FocusRequest {
    let origin: String
    let line: Int
    let target: Reference?
    let reason: String
    let excerpts: [String]
}

struct MarkdownPage {
    let document: ReviewDocument
    var links: [String] = []
    var localTargets = Set<String>()
    var files: [String] = []
    var diagrams: [String: Data] = [:]
    var requests: [FocusRequest] = []
    var issues: [String] = []

    init(path: String, bytes: Data, collectTargets: Bool = false) throws {
        guard let markdown = String(data: bytes, encoding: .utf8), !markdown.utf8.contains(0) else {
            throw DocumentError.invalid("Invalid UTF-8 Markdown: \(path)")
        }
        let source = markdown.replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        let lines = source.components(separatedBy: "\n")
        let tree = Document(parsing: source)
        let pageID = Reference.pageID(path)
        var blocks: [ReviewBlock] = []
        var title: String?
        var section: String?
        var anchors: Set<String> = []
        var nextSuffix: [String: Int] = [:]
        var outputBytes = 0
        for node in tree.children {
            guard let range = node.range
            else { throw DocumentError.invalid("Missing block location in \(path)") }
            let start = range.lowerBound.line
            let end = range.upperBound.line
            guard start > 0, end >= start, end <= lines.count else {
                throw DocumentError.invalid("Invalid source range in \(path)")
            }
            let original = lines[(start - 1) ..< end].joined(separator: "\n")
            let blockID = Identity.key([pageID, String(start), String(range.lowerBound.column)])
            var level = 0
            var anchor: String?
            var language: String?
            var assetID: String?
            var text: String?
            let kind: BlockKind
            let descendants = try Self.walk(node)
            switch node {
                case let heading as Heading:
                    kind = .heading
                    text = heading.plainText
                    level = heading.level
                    if level == 1, title == nil {
                        title = heading.plainText
                    }
                    if level <= 2 {
                        section = level == 2 ? heading.plainText : nil
                    }
                    let base = Reference.slug(heading.plainText)
                    var slug = base
                    var number = (nextSuffix[base] ?? 1) - 1
                    while !anchors.insert(slug).inserted {
                        number += 1
                        slug = "\(base)-\(number)"
                    }
                    nextSuffix[base] = number + 1
                    anchor = slug
                case let code as CodeBlock:
                    language = code.language
                    text = code.code
                    if code.language?.lowercased() == "mermaid" {
                        kind = .diagram
                        let key = "\(path)#mermaid-\(start)"
                        diagrams[key] = Data(code.code.utf8)
                        assetID = Reference.assetID(key)
                    } else {
                        kind = .code
                    }
                case let paragraph as Paragraph:
                    kind = .paragraph
                    text = paragraph.plainText
                    if section == "Review focus" {
                        requests.append(.init(
                            origin: path,
                            line: start,
                            target: nil,
                            reason: paragraph.plainText,
                            excerpts: [],
                        ))
                    }
                case is OrderedList, is UnorderedList:
                    kind = .list
                    if section == "Review focus" {
                        for case let item as ListItem in node.children {
                            let children = Array(item.children)
                            let lead = children.first as? Paragraph
                            let link = lead?.child(at: 0) as? Markdown.Link
                            let quotes = children.compactMap { $0 as? BlockQuote }
                            let excerpts = quotes.flatMap { quote in
                                quote.children.map { ($0 as? Paragraph)?.plainText ?? "" }
                            }
                            requests.append(.init(
                                origin: path,
                                line: item.range?.lowerBound.line ?? start,
                                target: link?.destination.flatMap { Reference($0, from: path) },
                                // Keep a malformed item readable without copying the
                                // entire list into every unresolved question.
                                reason: lead?.plainText ?? item.format(),
                                excerpts: excerpts,
                            ))
                        }
                    }
                case is Table: kind = .table
                case is BlockQuote: kind = .quote
                case is ThematicBreak: kind = .rule
                default: kind = .raw
            }
            let images = descendants.compactMap { $0 as? Image }
            let imageOnly = kind == .paragraph && images.count == 1 &&
                (node
                    .childCount == 1 &&
                    (node.child(at: 0) is Image || node.child(at: 0) is Markdown.Link)) &&
                text == images.first?.plainText
            // A single paragraph can contain many images. Bound repeated source
            // strings before encoding the wire response, where copies are no longer shared.
            outputBytes += original.utf8.count * (images.count + (imageOnly ? 0 : 1))
            guard outputBytes <= 4 * SeriesMap.maxPage, blocks.count + images.count < 20000 else {
                throw DocumentError.invalid("Expanded Markdown exceeds the page limit.")
            }
            if !imageOnly {
                blocks.append(.init(
                    id: blockID,
                    kind: kind,
                    source: original,
                    line: start,
                    endLine: end,
                    level: level,
                    language: language,
                    assetID: assetID,
                    anchor: anchor,
                    text: text,
                ))
            }
            for (number, image) in images.enumerated() {
                let ref = image.source.flatMap { Reference($0, from: path) }
                let local = ref
                    .flatMap {
                        Reference.mediaType($0.path)?.hasPrefix("image/") == true ? $0.path : nil
                    }
                if let local {
                    files.append(local)
                } else if image.source?.hasPrefix("https://") != true {
                    issues.append("\(path):\(start) — unavailable figure reference.")
                }
                blocks.append(.init(
                    id: Identity.key([blockID, "image", String(number)]),
                    kind: .figure,
                    source: original,
                    line: image.range?.lowerBound.line ?? start,
                    endLine: image.range?.upperBound.line ?? end,
                    assetID: local.map(Reference.assetID),
                    text: image.plainText,
                ))
            }
            for case let link as Markdown.Link in descendants {
                let declared = section == "Review inputs" && kind == .list
                guard let ref = link.destination.flatMap({ Reference($0, from: path) }) else {
                    if declared {
                        issues.append("\(path):\(start) — invalid declared input.")
                    }
                    continue
                }
                if collectTargets, ref.path.utf8.count <= 4096, localTargets.count < 4096 {
                    localTargets.insert(ref.path)
                }
                if ref.path.lowercased().hasSuffix(".md") {
                    links.append(ref.path)
                } else if declared {
                    if Reference.mediaType(ref.path) != nil {
                        files.append(ref.path)
                    } else {
                        issues.append("\(path):\(start) — unsupported declared input.")
                    }
                }
            }
        }
        document = .init(id: pageID, path: path, title: title ?? path, blocks: blocks)
    }

    private static func walk(_ node: Markup) throws -> [Markup] {
        var result: [Markup] = []
        var stack = [(node, 0)]
        while let (current, depth) = stack.popLast() {
            guard depth <= 64, result.count < 50000 else {
                throw DocumentError.invalid("Markdown exceeds nesting or block limit.")
            }
            result.append(current)
            for child in current.children.reversed() {
                stack.append((child, depth + 1))
            }
        }
        return result
    }
}

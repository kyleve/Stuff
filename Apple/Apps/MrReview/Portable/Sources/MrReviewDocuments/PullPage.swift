import Foundation
import MrReviewAPI

/// Parse a single Git blob with the same source ranges and figure references
/// as the plan reader, without following links into a working checkout.
public struct PullPage {
    private enum Content {
        case markdown(MarkdownPage)
        case svg(ReviewDocument, Data)
    }

    private let content: Content
    private let source: String
    private let assets: [String: String]

    public init(path: String, bytes: Data) throws {
        guard bytes.count <= SeriesMap.maxPage else {
            throw DocumentError.invalid("Document exceeds the page limit.")
        }
        if Reference.mediaType(path) == "image/svg+xml" {
            // SVG is opaque here. Only the isolated preview renderer interprets
            // its markup, and no link inside it authorizes a sibling read.
            guard let text = String(data: bytes, encoding: .utf8), !bytes.contains(0) else {
                throw DocumentError.invalid("Invalid UTF-8 SVG.")
            }
            let pageID = Reference.pageID(path)
            let assetID = Reference.assetID(path)
            let name = (path as NSString).lastPathComponent
            let figure = ReviewBlock(
                id: Identity.key([pageID, "figure"]),
                kind: .figure,
                source: text,
                line: 1,
                endLine: bytes.count { $0 == 10 } + (bytes.last == 10 ? 0 : 1),
                assetID: assetID,
                text: name,
            )
            let document = ReviewDocument(id: pageID, path: path, title: name, blocks: [figure])
            content = .svg(document, bytes)
            source = text
            assets = [assetID: path]
            return
        }
        guard ["md", "markdown", "mdown", "mkd"]
            .contains((path as NSString).pathExtension.lowercased())
        else { throw DocumentError.invalid("Unsupported Markdown file.") }
        let page = try MarkdownPage(path: path, bytes: bytes, collectTargets: true)
        content = .markdown(page)
        source = String(decoding: bytes, as: UTF8.self)
        var references = [String: String]()
        let displayed = Set(page.document.blocks.compactMap(\.assetID))
        for path in page.files + page.diagrams.keys {
            let id = Reference.assetID(path)
            guard displayed.contains(id) else { continue }
            if let previous = references.updateValue(path, forKey: id),
               !previous.utf8.elementsEqual(path.utf8)
            {
                throw DocumentError.invalid("Ambiguous figure path.")
            }
        }
        assets = references
    }

    public func document(fileID: (String) throws -> String?) rethrows -> PullMarkdown {
        let page: ReviewDocument
        var links = [String: String]()
        switch content {
            case let .svg(document, _): page = document
            case let .markdown(parsed):
                page = parsed.document
                for path in parsed.localTargets {
                    links[path] = try fileID(path)
                }
        }
        return PullMarkdown(page: page, source: source, links: links, assets: assets)
    }

    public func asset(
        id: String,
        load: (String) throws -> Data,
    ) throws -> (Data, ReviewAsset) {
        guard let path = assets[id] else { throw DocumentError.invalid("Unknown figure.") }
        let data: Data
        let type: String
        if case let .svg(_, bytes) = content {
            data = bytes
            type = "image/svg+xml"
        } else if case let .markdown(parsed) = content, let bytes = parsed.diagrams[path] {
            data = bytes
            type = "text/vnd.mermaid"
        } else {
            guard let mediaType = Reference.mediaType(path), mediaType.hasPrefix("image/") else {
                throw DocumentError.invalid("Unsupported figure type.")
            }
            data = try load(path)
            type = mediaType
        }
        return (data, ReviewAsset(
            id: id,
            path: path,
            digest: Identity.digest(data),
            mediaType: type,
            byteCount: data.count,
        ))
    }
}

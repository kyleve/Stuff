import Foundation
import MrReviewAPI

/// Parse a single Git blob with the same source ranges and figure references
/// as the plan reader, without following links into a working checkout.
public struct PullPage {
    private let parsed: MarkdownPage
    private let source: String
    private let assets: [String: String]

    public init(path: String, bytes: Data) throws {
        guard bytes.count <= SeriesMap.maxPage,
              ["md", "markdown", "mdown", "mkd"]
                  .contains((path as NSString).pathExtension.lowercased())
        else { throw DocumentError.invalid("Unsupported Markdown file.") }
        let page = try MarkdownPage(path: path, bytes: bytes, collectTargets: true)
        parsed = page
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
        var links = [String: String]()
        for path in parsed.localTargets {
            links[path] = try fileID(path)
        }
        return PullMarkdown(page: parsed.document, source: source, links: links, assets: assets)
    }

    public func asset(
        id: String,
        load: (String) throws -> Data,
    ) throws -> (Data, ReviewAsset) {
        guard let path = assets[id] else { throw DocumentError.invalid("Unknown figure.") }
        let data: Data
        let type: String
        if let bytes = parsed.diagrams[path] {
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

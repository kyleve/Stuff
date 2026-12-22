import Foundation
import Markdown
import MrReviewAPI

private func lineEndings(_ value: String) -> String {
    value.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
}

extension DiscussionAnchor {
    /// Ranges address source bytes, including markup between adjacent visible runs.
    /// An empty range list is deliberately approximate even if the quote is unique.
    func verify(in source: String, kind: BlockKind) throws {
        if let quote {
            try requireMessage(quote)
        }
        guard !spans.isEmpty else { return }
        guard let quote, kind == .paragraph, spans.count <= 4096 else {
            throw DiscussionError.invalid("Select text inside a paragraph or attach to the block.")
        }
        let bytes = Data(source.utf8)
        var selected = ""
        var previous = 0
        for span in spans {
            guard previous <= span.start, span.start < span.end, span.end <= bytes.count,
                  let part = String(data: bytes[span.start ..< span.end], encoding: .utf8)
            else { throw DiscussionError.invalid("Invalid source selection.") }
            previous = span.end
            selected += part
        }
        guard lineEndings(quote).utf8.elementsEqual(lineEndings(selected).utf8) else {
            throw DiscussionError
                .conflict("The quote does not match. Confirm a paragraph attachment instead.")
        }
    }
}

extension ReviewContent {
    func capture(_ anchor: DiscussionAnchor) throws -> DiscussionContext {
        guard digest == anchor.digest,
              let page = pages.first(where: { $0.path.utf8.elementsEqual(anchor.page.utf8) }),
              let index = page.blocks.firstIndex(where: { $0.id == anchor.blockID })
        else {
            throw DiscussionError
                .conflict("The selected page or block changed. Choose the target again.")
        }
        let block = page.blocks[index]
        try anchor.verify(in: block.source, kind: block.kind)
        guard visible(anchor.spans, in: block.source) else {
            throw DiscussionError
                .conflict(
                    "The selection includes hidden Markdown. Confirm a paragraph attachment instead.",
                )
        }
        let figure = block.kind == .figure || block.kind == .diagram
        let asset = assets.first { $0.id == block.assetID }
        guard figure == (asset != nil), anchor.assetDigest == asset?.digest else {
            throw DiscussionError.conflict("The original figure is unavailable or changed.")
        }
        func neighbor(_ index: Int) -> String? {
            guard page.blocks.indices.contains(index) else { return nil }
            return Identity.digest(Data(page.blocks[index].source.utf8))
        }
        return DiscussionContext(
            anchor: anchor,
            excerpt: block.source,
            blockDigest: Identity.digest(Data(block.source.utf8)),
            kind: block.kind,
            caption: figure ? block.text : nil,
            heading: page.blocks[..<index].last(where: { $0.kind == .heading })?.source,
            before: neighbor(index - 1),
            after: neighbor(index + 1),
            asset: asset.map { ReviewAsset(
                id: $0.id,
                path: $0.path,
                digest: $0.digest,
                mediaType: $0.mediaType,
                byteCount: $0.byteCount,
            ) },
        )
    }
}

extension DiscussionContext {
    func verify() throws {
        guard blockDigest == Identity.digest(Data(excerpt.utf8)),
              anchor.assetDigest == asset?.digest,
              (kind == .figure || kind == .diagram) == (asset != nil),
              anchor.revision.map(RevisionEntry.validID) != false
        else { throw DiscussionError.damaged("Invalid preserved target.") }
        _ = try FileTree.components(anchor.page)
        try anchor.verify(in: excerpt, kind: kind)
    }

    func placed(in content: ReviewContent, revision: String?) -> DiscussionAnchor? {
        guard let page = content.pages
            .first(where: { $0.path.utf8.elementsEqual(anchor.page.utf8) }) else { return nil }
        var matches: [DiscussionAnchor] = []
        var heading: String?
        for (index, block) in page.blocks.enumerated() {
            defer {
                if block.kind == .heading {
                    heading = block.source
                }
            }
            guard block.kind == kind else { continue }
            if content.digest == anchor.digest, block.id != anchor.blockID {
                continue
            }
            if let asset {
                guard let current = content.assets.first(where: { $0.id == block.assetID }),
                      current.digest == asset.digest,
                      kind == .diagram || current.path == asset.path,
                      caption == block.text else { continue }
            }
            let spans: [SourceSpan]
            if block.source.utf8.elementsEqual(excerpt.utf8) {
                spans = anchor.spans
            } else {
                // Only relocate a changed paragraph when the exact contiguous bytes
                // still occur once and a heading or adjacent block corroborates it.
                guard anchor.spans.count == 1, let quote = anchor.quote else { continue }
                func neighbor(_ position: Int, matches expected: String?) -> Bool {
                    guard let expected, page.blocks.indices.contains(position) else { return false }
                    return Identity.digest(Data(page.blocks[position].source.utf8)) == expected
                }
                guard heading != nil && heading == self.heading || neighbor(
                    index - 1,
                    matches: before,
                )
                    || neighbor(index + 1, matches: after) else { continue }
                let bytes = Data(block.source.utf8)
                let text = Data(quote.utf8)
                guard let range = bytes.range(of: text) else { continue }
                guard bytes.range(of: text, options: .backwards) == range else { return nil }
                spans = [.init(start: range.lowerBound, end: range.upperBound)]
            }
            guard visible(spans, in: block.source) else { continue }
            matches.append(.init(
                page: page.path,
                blockID: block.id,
                digest: content.digest,
                revision: revision,
                quote: anchor.quote,
                spans: spans,
                assetDigest: anchor.assetDigest,
            ))
            if matches.count > 1 {
                return nil
            }
        }
        return matches.first
    }
}

/// Matching raw bytes can find a URL, delimiter or HTML attribute that the
/// reviewer never saw. Only admit offsets backed by visible literal text.
/// Ambiguous transformations such as entities fall back to block placement.
private func visible(_ spans: [SourceSpan], in source: String) -> Bool {
    guard !spans.isEmpty else { return true }
    let bytes = Data(source.utf8)
    var starts = [0]
    var visible = IndexSet()
    for offset in bytes.indices where bytes[offset] == 10 {
        starts.append(offset + 1)
        visible.insert(offset)
    }
    var stack: [Markup] = [Document(parsing: source)]
    while let node = stack.popLast() {
        if node is Markdown.Image {
            continue
        }
        stack.append(contentsOf: node.children)
        guard let text = node as? Markdown.Text, let range = text.range,
              starts.indices.contains(range.lowerBound.line - 1),
              starts.indices.contains(range.upperBound.line - 1) else { continue }
        let lower = starts[range.lowerBound.line - 1] + range.lowerBound.column - 1
        let upper = starts[range.upperBound.line - 1] + range.upperBound.column - 1
        guard lower >= 0, lower < upper, upper <= bytes.count,
              bytes[lower ..< upper].elementsEqual(text.string.utf8) else { continue }
        visible.insert(integersIn: lower ..< upper)
    }
    var previous: Int?
    for span in spans {
        guard visible.contains(integersIn: span.start ..< span.end) else { return false }
        if let previous, visible.intersects(integersIn: previous ..< span.start) {
            return false
        }
        previous = span.end
    }
    return true
}

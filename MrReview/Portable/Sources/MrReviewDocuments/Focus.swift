import Foundation
import MrReviewAPI

extension FocusRequest {
    func place(in pages: [ReviewDocument], available: Set<String>) -> ReviewFocus {
        let source = Reference.pageID(origin)
        let id = Identity.key([source, "focus", String(line)])
        func result(_ page: String?, _ blocks: [ReviewBlock], _ issue: String?) -> ReviewFocus {
            .init(
                id: id,
                reason: reason,
                pageID: page,
                blockIDs: blocks.map(\.id),
                excerpt: excerpts.isEmpty ? nil : excerpts.joined(separator: "\n"),
                issue: issue,
                sourcePageID: source,
                sourceLine: line,
            )
        }
        guard let target else { return result(
            nil,
            [],
            "Use a leading link to a local heading or figure.",
        ) }
        if let fragment = target.fragment,
           let page = pages.first(where: { $0.path == target.path })
        {
            let indices = page.blocks.indices.filter { page.blocks[$0].anchor == fragment }
            guard indices.count == 1, let first = indices.first else {
                return result(nil, [], "The heading is missing or ambiguous.")
            }
            let level = page.blocks[first].level
            let tail = page.blocks.dropFirst(first + 1)
                .prefix { $0.kind != .heading || $0.level > level }
            let section = [page.blocks[first]] + tail
            guard !excerpts.isEmpty else { return result(page.id, section, nil) }
            guard excerpts.count == 1, let excerpt = excerpts.first,
                  !normalize(excerpt).isEmpty
            else {
                return result(nil, [], "Quote a single paragraph excerpt.")
            }
            let needle = normalize(excerpt)
            var found: [ReviewBlock] = []
            for block in section where block.kind == .paragraph {
                let text = normalize(block.text ?? "")
                guard let range = text.range(of: needle) else { continue }
                if text[text.index(after: range.lowerBound)...].contains(needle) {
                    return result(nil, [], "The quoted passage occurs more than once.")
                }
                found.append(block)
            }
            guard found.count == 1 else { return result(
                nil,
                [],
                "The quoted passage is missing or ambiguous.",
            ) }
            return result(page.id, found, nil)
        }
        let asset = Reference.assetID(target.path)
        guard target.fragment == nil, excerpts.isEmpty, available.contains(asset) else {
            return result(
                nil,
                [],
                "The target is unavailable. Link a heading or an embedded figure.",
            )
        }
        let uses = pages.flatMap { page in
            page.blocks.filter { $0.kind == .figure && $0.assetID == asset }.map { (page.id, $0) }
        }
        guard uses.count == 1, let match = uses.first else {
            return result(nil, [], "The figure is missing or reused. Link its containing heading.")
        }
        return result(match.0, [match.1], nil)
    }

    private func normalize(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }
}

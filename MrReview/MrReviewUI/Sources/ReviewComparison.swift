import Foundation
import MrReviewAPI

/// A run of edits between identical blocks. Keeping a run together avoids
/// guessing which deleted sentence corresponds to which added sentence.
struct ComparisonRun: Identifiable {
    struct Passage {
        let block: ReviewBlock
        let asset: ReviewAsset?
        let focus: [ReviewFocus]
    }

    let id: Int
    let earlier: [Passage]
    let later: [Passage]
    let changed: Bool

    var marked: Bool {
        earlier.contains { !$0.focus.isEmpty } || later.contains { !$0.focus.isEmpty }
    }

    var earlierFocus: [ReviewFocus] {
        Self.distinctFocus(in: earlier)
    }

    var laterFocus: [ReviewFocus] {
        Self.distinctFocus(in: later)
    }

    private static func distinctFocus(in passages: [Passage]) -> [ReviewFocus] {
        // A single question can cover several adjacent edited blocks.
        // Two independent questions may use the same words.
        var seen = Set<String>()
        return passages.flatMap(\.focus).filter { seen.insert($0.id).inserted }
    }

    func contains(_ section: String) -> Bool {
        (earlier + later).contains { $0.block.anchor == section || $0.block.id == section }
    }
}

struct ReviewComparison {
    let earlierNotes: PlanFocusIndex
    let earlier: ReviewDocument?
    let later: ReviewDocument?
    let runs: [ComparisonRun]

    private struct Key: Hashable {
        let kind: BlockKind
        let source: Data
        let assetDigest: String?
    }

    init(before: ReviewContent, after: ReviewContent, pageID: String) {
        earlierNotes = PlanFocusIndex(before)
        earlier = before.pages.first { $0.id == pageID }
        later = after.pages.first { $0.id == pageID }
        let old = Self.passages(earlier, in: before)
        let new = Self.passages(later, in: after)
        let keys = { (p: ComparisonRun.Passage) in
            Key(kind: p.block.kind, source: Data(p.block.source.utf8), assetDigest: p.asset?.digest)
        }
        let a = old.map(keys)
        let b = new.map(keys)
        var rows: [ComparisonRun] = []
        var left = 0, right = 0
        for (i, j) in Self.matches(a, b) + [(a.count, b.count)] {
            if i > left || j > right {
                rows.append(.init(
                    id: rows.count,
                    earlier: Array(old[left ..< i]),
                    later: Array(new[right ..< j]),
                    changed: true,
                ))
            }
            if i < a.count {
                rows.append(.init(
                    id: rows.count,
                    earlier: [old[i]],
                    later: [new[j]],
                    changed: false,
                ))
            }
            left = i + 1
            right = j + 1
        }
        runs = rows
    }

    private static func passages(
        _ page: ReviewDocument?,
        in content: ReviewContent,
    ) -> [ComparisonRun.Passage] {
        guard let page else { return [] }
        let assets = Dictionary(
            content.assets.map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first },
        )
        var focus: [String: [ReviewFocus]] = [:]
        for mark in content.focus where mark.pageID == page.id && mark.issue == nil {
            for block in mark.blockIDs {
                focus[block, default: []].append(mark)
            }
        }
        return page.blocks.map { block in
            .init(
                block: block,
                asset: block.assetID.flatMap { assets[$0] },
                focus: focus[block.id] ?? [],
            )
        }
    }

    static func sourceChanges(earlier: String, later: String) -> String {
        guard earlier.utf8.count + later.utf8.count <= 256 * 1024 else {
            return "Large change. Inspect the individual sources or the captured files in Git."
        }
        let a = earlier.components(separatedBy: "\n")
        let b = later.components(separatedBy: "\n")
        let same = matches(a.map { Data($0.utf8) }, b.map { Data($0.utf8) })
        var old = 0
        var new = 0
        var output: [String] = []
        for (i, j) in same + [(a.count, b.count)] {
            if i > old || j > new {
                output.append("@@ −\(old + 1),\(i - old) +\(new + 1),\(j - new) @@")
                output += a[old ..< i].map { "− " + $0 }
                output += b[new ..< j].map { "+ " + $0 }
            }
            old = i + 1
            new = j + 1
        }
        return output.joined(separator: "\n")
    }

    private static func matches<Element: Equatable>(_ a: [Element], _ b: [Element]) -> [(
        Int,
        Int
    )] {
        // Bound quadratic diff work on long rewrites. Keep the common ends
        // and show the full middle as one edit if it exceeds the budget.
        var start = 0
        while start < min(a.count, b.count), a[start] == b[start] {
            start += 1
        }
        var i = a.count, j = b.count
        while i > start, j > start, a[i - 1] == b[j - 1] {
            i -= 1
            j -= 1
        }
        var result = (0 ..< start).map { ($0, $0) }
        if i > start, j > start, i - start + (j - start) <= 1600 {
            let edits = b[start ..< j].difference(from: a[start ..< i])
            var removed = Set<Int>(), inserted = Set<Int>()
            for edit in edits {
                switch edit {
                    case let .remove(index, _, _): removed.insert(start + index)
                    case let .insert(index, _, _): inserted.insert(start + index)
                }
            }
            result += zip(
                (start ..< i).filter { !removed.contains($0) },
                (start ..< j).filter { !inserted.contains($0) },
            )
        }
        result += zip(i ..< a.count, j ..< b.count)
        return result
    }
}

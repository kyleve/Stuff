import Foundation
import MrReviewAPI

struct PullPosition: Hashable {
    let file: String
    var side: PullSide?
    var line: Int?
    var ordinal = -1
}

struct PullRow: Identifiable {
    let file: String
    let ordinal: Int
    let hunk: Int
    let before: PullLine?
    let after: PullLine?
    var reasons: [String] = []
    var focused = false
    var selected = false
    var omitted = 0

    var id: PullPosition {
        if let n = before?.old {
            return PullPosition(file: file, side: .old, line: n)
        }
        if let n = after?.new {
            return PullPosition(file: file, side: .new, line: n)
        }
        return PullPosition(file: file, ordinal: ordinal)
    }

    func intersects(_ side: PullSide?, _ range: ClosedRange<Int>?) -> Bool {
        guard let range else { return true }
        return (side != .new && before?.old.map(range.contains) == true) ||
            (side != .old && after?.new.map(range.contains) == true)
    }

    /// Align only adjacent replacement runs. The two source coordinates
    /// remain independent even when the rows happen to share a baseline.
    static func aligned(_ patch: PullPatch, split: Bool) -> [Self] {
        let lines = patch.lines
        var rows = [Self]()
        var hunk = 0, i = 0
        func append(_ a: PullLine?, _ b: PullLine?) {
            rows.append(Self(
                file: patch.file.id,
                ordinal: rows.count,
                hunk: hunk,
                before: a,
                after: b,
            ))
        }
        while i < lines.count {
            let line = lines[i]
            switch line.kind {
                case .header:
                    hunk += 1
                    append(line, nil)
                case .note: append(line, nil)
                case .context: append(line, line)
                case .addition: append(nil, line)
                case .deletion:
                    if split {
                        let start = i
                        while i < lines.count, lines[i].kind == .deletion {
                            i += 1
                        }
                        let middle = i
                        while i < lines.count, lines[i].kind == .addition {
                            i += 1
                        }
                        for offset in 0 ..< max(middle - start, i - middle) {
                            append(
                                start + offset < middle ? lines[start + offset] : nil,
                                middle + offset < i ? lines[middle + offset] : nil,
                            )
                        }
                        continue
                    }
                    append(line, nil)
            }
            i += 1
        }
        return rows
    }
}

struct PullProjection {
    let rows: [PullRow]
    let total: Int
    let hunks: Int
    let missing: [String]
    let jump: PullPosition?
    let byID: [PullPosition: Int]

    init(patch: PullPatch, split: Bool, focus: [PullFocus], only: Bool, target: PullDestination?) {
        var all = PullRow.aligned(patch, split: split)
        total = all.count
        hunks = all.last?.hunk ?? 0
        var missing: [String] = []
        let whole = focus.contains { $0.lines == nil && $0.issue == nil }
        for mark in focus where mark.issue == nil && mark.lines != nil {
            let indices = all.indices.filter { all[$0].intersects(mark.side, mark.lines) }
            if let first = indices.first {
                all[first].reasons.append(mark.reason)
            }
            for i in indices {
                all[i].focused = true
            }
            if let range = mark.lines {
                let found = indices.reduce(into: Set<Int>()) { numbers, i in
                    if mark.side != .new, let line = all[i].before?.old,
                       range.contains(line)
                    {
                        numbers.insert(line)
                    }
                    if mark.side != .old, let line = all[i].after?.new,
                       range.contains(line)
                    {
                        numbers.insert(line)
                    }
                }
                if found.count != range.count {
                    missing.append(mark.reason)
                }
            }
        }
        self.missing = missing
        var jump: PullPosition?
        if let target, let lines = target.lines {
            for i in all.indices where all[i].intersects(target.side, lines) {
                all[i].selected = true
                if all[i]
                    .intersects(target.side, lines.lowerBound ... lines.lowerBound)
                {
                    jump = all[i].id
                }
            }
        }
        if let target, let range = target.lines {
            let matched = all.count(where: { $0.selected })
            self.jump = matched == range.count ? jump : nil
        } else {
            self.jump = jump
        }
        var visible: [PullRow] = []
        if only, !whole {
            var keep = Set(all.indices.filter { all[$0].focused || all[$0].selected })
            // In unified mode a replacement spans consecutive deletions
            // and additions. Keep both sides without widening the mark.
            var i = 0
            while i < all.count {
                let start = i
                while i < all.count,
                      all[i].before?.kind == .deletion || all[i].after?.kind == .addition
                {
                    i += 1
                }
                if i == start {
                    i += 1; continue
                }
                if (start ..< i).contains(where: keep.contains) {
                    keep.formUnion(start ..< i)
                }
            }
            for row in all {
                if !keep.contains(row.ordinal) {
                    if visible.last?.omitted == 0 || visible.isEmpty {
                        visible.append(row)
                    }
                    visible[visible.count - 1].omitted += 1
                } else {
                    visible.append(row)
                }
            }
        } else {
            visible = all
        }
        rows = visible
        byID = Dictionary(
            rows.enumerated().map { ($0.element.id, $0.offset) },
            uniquingKeysWith: { a, _ in a },
        )
    }
}

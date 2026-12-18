import Foundation
import MrReviewAPI

struct PullPosition: Hashable {
    let file: String
    var side: PullSide?
    var line: Int?
    var ordinal = -1
    var blockID: String?

    // The history disclosure occupies a collection row in the first archived
    // section. It cannot stand in for a file visit or a review decision.
    static let history = -5
    var reviewFile: String? {
        ordinal == Self.history ? nil : file
    }
}

struct PullRow: Identifiable {
    let file: String
    let ordinal: Int
    let patchIndex: Int
    let pairedIndex: Int?
    let hunk: Int
    let before: PullLine?
    let after: PullLine?
    // The first line keeps its original ID. The gutter and discussions can
    // still address each source line represented by this paragraph.
    var continuation: [PullLine] = []
    var reasons: [String] = []
    var focused = false
    var selected = false
    var omitted = 0
    var omission: String?
    var reveals = Set<PullPosition>()
    var disclosureLines = 0
    var foldedSourceLines: Int {
        omitted > 0 ? disclosureLines : 0
    }

    var hiddenEdits = 0
    var hiddenCritical = 0
    var level: PullCriticality?

    var id: PullPosition {
        if let n = before?.old {
            return PullPosition(file: file, side: .old, line: n)
        }
        if let n = after?.new {
            return PullPosition(file: file, side: .new, line: n)
        }
        return PullPosition(file: file, ordinal: patchIndex)
    }

    func intersects(_ side: PullSide?, _ range: ClosedRange<Int>?) -> Bool {
        guard let range else { return true }
        if side != .new, let first = before?.old,
           range.overlaps(first ... (continuation.last?.old ?? first))
        {
            return true
        }
        if side != .old, let first = after?.new,
           range.overlaps(first ... (continuation.last?.new ?? first))
        {
            return true
        }
        return false
    }

    /// Align only adjacent replacement runs. The two source coordinates
    /// remain independent even when the rows happen to share a baseline.
    static func aligned(_ patch: PullPatch, split: Bool) -> [Self] {
        let lines = patch.lines
        var rows = [Self]()
        var hunk = 0, i = 0
        func append(_ before: Int?, _ after: Int?) {
            guard let index = before ?? after else { return }
            rows.append(Self(
                file: patch.file.id,
                ordinal: rows.count,
                patchIndex: index,
                pairedIndex: after != index ? after : nil,
                hunk: hunk,
                before: before.map { lines[$0] },
                after: after.map { lines[$0] },
            ))
        }
        while i < lines.count {
            let line = lines[i]
            switch line.kind {
                case .header:
                    hunk += 1
                    append(i, nil)
                case .note: append(i, nil)
                case .context: append(i, i)
                case .addition: append(nil, i)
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
                                start + offset < middle ? start + offset : nil,
                                middle + offset < i ? middle + offset : nil,
                            )
                        }
                        continue
                    }
                    append(i, nil)
            }
            i += 1
        }
        return rows
    }
}

struct PullProjection {
    let rows: [PullRow]
    let total: Int
    let hasFolds: Bool
    let changes: [ChangeStop]
    let changeTicks: [Double]
    let hunks: Int
    let missing: [String]
    let jump: PullPosition?
    let byID: [PullPosition: Int]

    init(
        patch: PullPatch,
        split: Bool,
        focus: [PullFocus],
        only: Bool,
        target: PullDestination?,
        rules: PullClassification? = nil,
        expanded: Bool = false,
        revealed: Set<PullPosition> = [],
        prose: PullProse? = nil,
    ) {
        var all = PullRow.aligned(patch, split: split)
        total = patch.lines.count
        changes = ChangeStop.stops(in: all, patchCount: total)
        changeTicks = changes.dropFirst().map(\.start)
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
        let visible = PullRow.presented(
            all,
            rules: rules,
            only: only,
            whole: whole,
            expanded: expanded,
            revealed: revealed,
        )
        // Pairing in a split diff relies on the original line baselines.
        rows = split ? visible : prose?.paragraphs(in: visible) ?? visible
        hasFolds = rows.contains { $0.omitted > 0 }
        byID = Dictionary(
            rows.enumerated().map { ($0.element.id, $0.offset) },
            uniquingKeysWith: { a, _ in a },
        )
    }
}

/// Immutable inputs travel with the patch while the main actor handles
/// scrolling and new navigation requests.
struct PullProjectionInputs: Equatable {
    let split: Bool
    let focus: [PullFocus]
    let only: Bool
    let target: PullDestination?
    let rules: PullClassification?
    let expanded: Bool
    let revealed: Set<PullPosition>

    var flowsMarkdown = true

    func project(_ patch: PullPatch, prose: PullProse?) -> PullProjection {
        PullProjection(
            patch: patch,
            split: split,
            focus: focus,
            only: only,
            target: target,
            rules: rules,
            expanded: expanded,
            revealed: revealed,
            prose: flowsMarkdown ? prose : nil,
        )
    }

    @concurrent func prepare(
        _ patch: PullPatch,
        documents: PullDocumentService?,
        repository: String,
        mergeBase: String,
        head: String,
    ) async -> PullPreparation {
        async let old = PullTableContext.blocks(in: patch, side: .old, using: documents)
        async let new = PullTableContext.blocks(in: patch, side: .new, using: documents)
        let tables: [PullSide: [ReviewBlock]?] = await [.old: old, .new: new]
        return PullPreparation(
            patch,
            inputs: self,
            tables: tables.compactMapValues { $0 },
            repository: repository,
            mergeBase: mergeBase,
            head: head,
        )
    }
}

struct PullPreparation {
    let inputs: PullProjectionInputs
    let prose: PullProse?
    let projection: PullProjection

    init(
        _ patch: PullPatch,
        inputs: PullProjectionInputs,
        tables: [PullSide: [ReviewBlock]] = [:],
        repository: String,
        mergeBase: String,
        head: String,
    ) {
        self.inputs = inputs
        prose = PullProse(
            patch,
            repository: repository,
            mergeBase: mergeBase,
            head: head,
            tables: tables,
        )
        projection = inputs.project(patch, prose: prose)
    }
}

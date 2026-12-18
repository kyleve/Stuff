import MrReviewAPI

extension PullRow {
    var coordinate: PullRuleTarget {
        if let line = before?.old {
            return PullRuleTarget(file: file, side: .old, line: line)
        }
        return PullRuleTarget(file: file, side: .new, line: after?.new)
    }

    var sourceIDs: [PullPosition] {
        var coordinates = [
            before?.old.map { PullPosition(file: file, side: .old, line: $0) },
            after?.new.map { PullPosition(file: file, side: .new, line: $0) },
        ].compactMap(\.self)
        for line in continuation {
            if let old = line.old {
                coordinates.append(.init(file: file, side: .old, line: old))
            }
            if let new = line.new {
                coordinates.append(.init(file: file, side: .new, line: new))
            }
        }
        return coordinates.isEmpty ? [id] : coordinates
    }

    var isEdit: Bool {
        before?.kind == .deletion || after?.kind == .addition
    }

    var editCount: Int {
        (before?.kind == .deletion ? 1 : 0) + (after?.kind == .addition ? 1 : 0)
    }

    private func level(_ rules: PullClassification) -> PullCriticality? {
        guard isEdit else { return nil }
        let old = before?.old.map { rules.decision(side: .old, line: $0).presentation }
        let new = after?.new.map { rules.decision(side: .new, line: $0).presentation }
        return max(old ?? .unimportant, new ?? .unimportant)
    }

    /// Work from the original rows on every pass. The rule engine has already
    /// paired reliable replacements and promoted ambiguous edits to visible.
    static func presented(
        _ original: [Self],
        rules: PullClassification?,
        only: Bool,
        whole: Bool,
        expanded: Bool,
        revealed: Set<PullPosition>,
    ) -> [Self] {
        var rows = original
        if let rules {
            for i in rows.indices {
                rows[i].level = rows[i].level(rules)
            }
        }
        if expanded || rules?.settings == true || rules?.warnings.isEmpty == false {
            return rows
        }
        var protected = Set(rows.indices.filter { rows[$0].focused || rows[$0].selected })
        if whole {
            protected.formUnion(rows.indices)
        }
        // A unified hunk places all deletions before additions. Reveal the
        // corresponding replacement at the same source offset on the other side.
        var i = 0
        while i < rows.count {
            guard rows[i].isEdit else { i += 1; continue }
            let start = i
            while i < rows.count, rows[i].isEdit {
                i += 1
            }
            let run = start ..< i
            guard run.contains(where: protected.contains) else { continue }
            let deleted = run.filter { rows[$0].before?.kind == .deletion }
            let added = run.filter { rows[$0].after?.kind == .addition }
            if deleted.count == added.count {
                for (a, b) in zip(deleted, added)
                    where protected.contains(a) || protected.contains(b)
                {
                    protected.insert(a)
                    protected.insert(b)
                }
            } else {
                protected.formUnion(run)
            }
        }
        var compact = Set<Int>()
        if rules != nil {
            // Omit context only in a run bordered entirely by skim edits.
            // A neighboring regular or critical change keeps ordinary context.
            i = 0
            while i < rows.count {
                guard rows[i].before?.kind == .context else { i += 1; continue }
                let start = i
                while i < rows.count && rows[i].before?.kind == .context {
                    i += 1
                }
                let neighbors = [start - 1, i]
                    .filter { rows.indices.contains($0) && rows[$0].isEdit }
                guard !neighbors.isEmpty,
                      neighbors.allSatisfy({ rows[$0].level == .skim && !protected.contains($0) })
                else { continue }
                compact.formUnion(start ..< i)
                if neighbors.contains(start - 1) {
                    compact.remove(start)
                }
                if neighbors.contains(i) {
                    compact.remove(i - 1)
                }
            }
        }
        func reason(_ row: Self) -> String? {
            if protected.contains(row.ordinal) {
                return nil
            }
            if only {
                return "outside focus"
            }
            if row.level == .unimportant {
                return "unimportant"
            }
            if compact.contains(row.ordinal) {
                return "skim context"
            }
            return nil
        }

        // The first row owns the disclosure in either state. Use original
        // coordinates so a resize can split a pair without losing either half.
        var result = [Self]()
        var start: Int?
        for row in rows {
            guard let reason = reason(row) else {
                start = nil
                result.append(row)
                continue
            }
            let ids = row.sourceIDs
            let open = !revealed.isDisjoint(with: ids)
            let continues = start.map { index in
                let first = result[index]
                guard first.omission == reason, (first.omitted == 0) == open else { return false }
                guard reason == "unimportant", let rules else { return true }
                return first.coordinate.decision(rules) == row.coordinate.decision(rules)
            } ?? false
            if !continues {
                start = result.count
                var first = row
                first.omission = reason
                result.append(first)
            } else if open {
                result.append(row)
            }
            guard let start else { continue }
            result[start].reveals.formUnion(ids)
            // A split replacement has two source lines. Context appears twice
            // but counts once. Hunk metadata is never itself a source line.
            result[start].disclosureLines += row.isEdit ? row.editCount :
                (row.before?.kind == .context ? 1 : 0)
            if !open {
                result[start].omitted += 1
                result[start].hiddenEdits += row.editCount
                if row.level == .critical {
                    result[start].hiddenCritical += row.editCount
                }
            }
        }
        return result
    }
}

struct PullRuleTarget: Hashable, Identifiable {
    let file: String
    var side: PullSide?
    var line: Int?
    var id: Self {
        self
    }

    func decision(_ rules: PullClassification) -> PullDecision {
        if let side, let line {
            return rules.decision(side: side, line: line)
        }
        return rules.file
    }
}

extension PullClassification {
    /// A regular path can still fold when every edit matches content rules.
    /// Keep one exact source example for each distinct rule history.
    var examples: [PullRuleRange] {
        var seen = Set<PullDecision>()
        return ranges.filter { $0.decision != file && seen.insert($0.decision).inserted }
    }

    var foldReason: String? {
        let decision = examples.first?.decision ?? file
        let winner = decision.new.last ?? decision.old.last
        return winner?.reason ?? winner?.name
    }
}

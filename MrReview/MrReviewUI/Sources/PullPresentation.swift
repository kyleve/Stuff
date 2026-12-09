import MrReviewAPI

extension PullRow {
    var coordinate: PullRuleTarget {
        if let line = before?.old {
            return PullRuleTarget(file: file, side: .old, line: line)
        }
        return PullRuleTarget(file: file, side: .new, line: after?.new)
    }

    var sourceIDs: [PullPosition] {
        let coordinates = [
            before?.old.map { PullPosition(file: file, side: .old, line: $0) },
            after?.new.map { PullPosition(file: file, side: .new, line: $0) },
        ].compactMap(\.self)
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
        var result = [Self]()
        for row in rows {
            let reason: String? = if protected
                .contains(row.ordinal) ||
                (!revealed.isEmpty && !revealed.isDisjoint(with: row.sourceIDs))
            {
                nil
            } else if only {
                "outside focus"
            } else if row.level == .unimportant {
                "unimportant"
            } else if compact.contains(row.ordinal) {
                "skim context"
            } else {
                nil
            }
            if let reason {
                let sameDecision = rules.map { rules in
                    result.last?.coordinate.decision(rules) == row.coordinate.decision(rules)
                } ?? true
                if result.last?.omission != reason || (reason == "unimportant" && !sameDecision) {
                    var gap = row
                    gap.omission = reason
                    result.append(gap)
                }
                result[result.count - 1].omitted += 1
                result[result.count - 1].reveals.formUnion(row.sourceIDs)
                // Split replacements occupy one visual row but hide two changed
                // lines. Context counts once even when shown on both sides.
                result[result.count - 1].foldedSourceLines += max(1, row.editCount)
                result[result.count - 1].hiddenEdits += row.editCount
                if row
                    .level == .critical
                {
                    result[result.count - 1].hiddenCritical += row.editCount
                }
            } else {
                result.append(row)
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

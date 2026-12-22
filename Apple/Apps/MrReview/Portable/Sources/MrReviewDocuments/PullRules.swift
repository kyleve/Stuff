import Foundation
import MrReviewAPI

public enum PullRules {
    private static let suffix = ".mrreview/review.toml"

    public static func isConfigurationPath(_ path: String) -> Bool {
        valid(path) && (path == suffix || path.hasSuffix("/" + suffix))
    }

    /// Validate explicit candidate replacements even when the example patch
    /// has no changed path below that directory.
    public static func validateConfiguration(path: String, data: Data) throws {
        guard isConfigurationPath(path)
        else { throw RuleFailure("Expected a repository-relative .mrreview/review.toml path.") }
        let budget = RuleBudget()
        _ = try RuleConfiguration(path: path, data: data, budget: budget)
        try budget.checkTime()
    }

    /// Every file in a settings directory stays visible, including helpers,
    /// unsupported formats and renames out of that directory.
    public static func isSettings(_ file: PullFile) -> Bool {
        [file.old, file.new].compactMap(\.self).contains {
            $0.rawPath.split(separator: 47).contains { $0.elementsEqual(".mrreview".utf8) }
        }
    }

    private static func valid(_ path: String) -> Bool {
        path.utf8.count <= 4096 && !path.utf8.contains(0) &&
            path.utf8.split(separator: 47, omittingEmptySubsequences: false).allSatisfy {
                !$0.isEmpty && !$0.elementsEqual(".".utf8) && !$0.elementsEqual("..".utf8)
            }
    }

    /// The caller provides only regular blobs from its pinned tree. Return nil
    /// for absence, and throw for a missing object, unsafe entry or failed read.
    public static func evaluate(
        patch: PullPatch,
        focus: [PullFocus],
        override: PullCriticality?,
        read: (String) throws -> Data?,
    ) -> PullClassification {
        let settings = isSettings(patch.file)
        let added = patch.lines.count { $0.kind == .addition }
        let removed = patch.lines.count { $0.kind == .deletion }
        let changed = added + removed
        do {
            if let issue = patch.issue {
                throw RuleFailure(issue)
            }
            let image = patch.file.isImage && patch.lines.isEmpty
            let complete = (patch.file.additions ?? added) == added &&
                (patch.file.deletions ?? removed) == removed
            guard image || complete else { throw RuleFailure("The patch is incomplete.") }

            // Fetch each ancestor once, using raw bytes as keys. Canonically
            // equivalent Unicode spellings can name different Git blobs.
            var data = [Data: Data]()
            var readPaths = Set<Data>()
            func scopes(_ blob: PullBlob) throws -> [Scope] {
                guard let path = String(data: blob.rawPath, encoding: .utf8), valid(path),
                      blob.rawPath.elementsEqual(blob.path.utf8)
                else { throw RuleFailure("Cannot match the exact Git path.") }
                var result = [Scope]()
                let bytes = Array(blob.rawPath)
                var starts = [0]
                for index in bytes.indices where bytes[index] == 47 {
                    starts.append(index + 1)
                }
                guard starts.count <= 64
                else { throw RuleFailure("Too many ancestor directories.") }
                for start in starts {
                    let config = String(decoding: bytes[..<start], as: UTF8.self) + suffix
                    let key = Data(config.utf8)
                    if readPaths.insert(key).inserted {
                        do {
                            if let bytes = try read(config) {
                                guard bytes.count <= 65536
                                else { throw RuleFailure("Exceeds 64 KiB.") }
                                data[key] = bytes
                            }
                        } catch { throw RuleFailure("\(config) could not be read. \(error)") }
                    }
                    if data[key] != nil {
                        result.append(Scope(
                            config: config,
                            relative: String(decoding: bytes[start...], as: UTF8.self),
                        ))
                    }
                }
                return result
            }
            let old = try patch.file.old.map(scopes)
            let new = try patch.file.new.map(scopes)
            guard old != nil || new != nil else { throw RuleFailure("Both paths are missing.") }

            // Blob I/O belongs to the Git reader. Start the computation clock
            // before parsing, including all pattern compilation and matching.
            let budget = RuleBudget()
            var configs = [Data: RuleConfiguration]()
            func rules(_ scopes: [Scope]) throws -> [RuleConfiguration.Rule] {
                var result = [RuleConfiguration.Rule]()
                for scope in scopes {
                    let key = Data(scope.config.utf8)
                    if configs[key] == nil, let bytes = data[key] {
                        configs[key] = try RuleConfiguration(
                            path: scope.config,
                            data: bytes,
                            budget: budget,
                        )
                    }
                    for rule in configs[key]?.rules ?? [] {
                        do {
                            if let path = rule.path, try !path.matches(
                                scope.relative,
                                budget: budget,
                            ) {
                                continue
                            }
                            result.append(rule)
                        } catch { throw rule.failure(error) }
                    }
                }
                return result
            }
            let projection = try Projection(
                old: old.map(rules),
                new: new.map(rules),
                focus: focus.filter { $0.fileID == patch.file.id && $0.issue == nil },
                override: override,
                settings: settings,
                budget: budget,
            )
            let value = try projection.classify(patch)
            try budget.checkTime()
            return value
        } catch {
            let reason = String(describing: error)
            let file = PullDecision(
                old: [],
                new: [],
                oldLevel: patch.file.old == nil ? nil : .regular,
                newLevel: patch.file.new == nil ? nil : .regular,
                override: nil,
                reveal: reason,
            )
            return PullClassification(
                level: .regular,
                file: file,
                ranges: [],
                settings: settings,
                warnings: [reason],
                criticalCount: 0,
                foldedCount: 0,
                changedCount: changed,
            )
        }
    }
}

private struct Scope {
    let config: String
    let relative: String
}

extension RuleConfiguration.Rule {
    fileprivate func failure(_ error: any Error) -> RuleFailure {
        RuleFailure("\(source.path):\(source.line) \(source.name). \(error)")
    }
}

private struct Edit {
    let line: Int
    let text: String
}

private struct Projection {
    let old: [RuleConfiguration.Rule]?
    let new: [RuleConfiguration.Rule]?
    let focus: [PullFocus]
    let override: PullCriticality?
    let settings: Bool
    let budget: RuleBudget

    func decision(old left: Edit?, new right: Edit?, ambiguous: Bool) throws -> PullDecision {
        let whole = left == nil && right == nil
        func matches(_ rules: [RuleConfiguration.Rule]?, _ edit: Edit?) throws -> [PullRuleMatch]? {
            guard let rules, whole || edit != nil else { return nil }
            var found = [PullRuleMatch]()
            for rule in rules {
                do {
                    try budget.spend()
                    if let pattern = rule.content {
                        guard let edit,
                              try pattern.matches(edit.text, budget: budget) else { continue }
                    }
                    found.append(rule.source)
                } catch { throw rule.failure(error) }
            }
            return found
        }
        let before = try matches(old, left)
        let after = try matches(new, right)
        try budget.spend(focus.count)
        let reveal: String? = if settings {
            "Always show settings changes."
        } else if ambiguous {
            "These replacements do not align reliably."
        } else if focus.contains(where: { item in
            guard !whole, let lines = item.lines else { return true }
            return (item.side != .new && left.map { lines.contains($0.line) } == true) ||
                (item.side != .old && right.map { lines.contains($0.line) } == true)
        }) {
            "The author requested review here."
        } else {
            nil
        }
        return PullDecision(
            old: before ?? [],
            new: after ?? [],
            oldLevel: before.map { $0.last?.level ?? .regular },
            newLevel: after.map { $0.last?.level ?? .regular },
            override: override,
            reveal: reveal,
        )
    }

    func classify(_ patch: PullPatch) throws -> PullClassification {
        let file = try decision(old: nil, new: nil, ambiguous: false)
        var output = Intervals()
        var left = [Edit]()
        var right = [Edit]()

        func flush() throws {
            guard !left.isEmpty || !right.isEmpty else { return }
            if !left.isEmpty, !right.isEmpty, aligned(left, right) {
                for (before, after) in zip(left, right) {
                    let match = try decision(old: before, new: after, ambiguous: false)
                    try output.append(.old, before.line, match)
                    try output.append(.new, after.line, match)
                }
            } else {
                let ambiguous = !left.isEmpty && !right.isEmpty
                for edit in left {
                    try output.append(
                        .old,
                        edit.line,
                        decision(old: edit, new: nil, ambiguous: ambiguous),
                    )
                }
                for edit in right {
                    try output.append(
                        .new,
                        edit.line,
                        decision(old: nil, new: edit, ambiguous: ambiguous),
                    )
                }
            }
            left.removeAll(keepingCapacity: true)
            right.removeAll(keepingCapacity: true)
        }
        for row in patch.lines {
            switch row.kind {
                case .header, .context: try flush()
                case .note: break // A missing-final-newline notice can sit between the two sides.
                case .deletion:
                    guard let line = row.old, old != nil,
                          right.isEmpty else { throw RuleFailure("Missing or misplaced deletion.") }
                    left.append(Edit(line: line, text: row.text))
                case .addition:
                    guard let line = row.new,
                          new != nil else { throw RuleFailure("Missing addition.") }
                    right.append(Edit(line: line, text: row.text))
            }
        }
        try flush()

        // A rename or mode change carries information outside its text edits.
        // A focus link can also target unchanged context outside every hunk.
        let metadata: Bool = if let before = patch.file.old, let after = patch.file.new {
            before.rawPath != after.rawPath || before.mode != after.mode
        } else {
            false
        }
        var level = output.level ?? file.presentation
        if metadata || settings {
            level = max(level, file.presentation)
        }
        if !focus.isEmpty {
            level = max(level, .regular)
        }
        let metadataCritical = (metadata || output.changed == 0) && file.inherited == .critical
        return PullClassification(
            level: level,
            file: file,
            ranges: output.old + output.new,
            settings: settings,
            warnings: [],
            criticalCount: output.critical + (metadataCritical ? 1 : 0),
            foldedCount: output.folded,
            changedCount: output.changed,
        )
    }

    /// In a longer run, pair by position only if each old/new pair shares
    /// a distinct prefix. This recognizes both JSON keys and package URLs.
    /// If one prefix could describe a second pair, a reorder is plausible.
    private func aligned(_ left: [Edit], _ right: [Edit]) -> Bool {
        guard left.count == right.count else { return false }
        if left.count == 1 {
            return true
        }
        var prefixes = [[UInt32]]()
        for (before, after) in zip(left, right) {
            let prefix = zip(before.text.unicodeScalars, after.text.unicodeScalars)
                .prefix(256).prefix { $0 == $1 }.map(\.0)
            guard prefix
                .contains(where: { $0.properties.isAlphabetic || $0.properties.numericType != nil
                }) else { return false }
            prefixes.append(prefix.map(\.value))
        }
        prefixes.sort { $0.lexicographicallyPrecedes($1) }
        return !zip(prefixes, prefixes.dropFirst()).contains { $1.starts(with: $0) }
    }
}

private struct Intervals {
    var old = [PullRuleRange]()
    var new = [PullRuleRange]()
    var level: PullCriticality?
    var changed = 0
    var critical = 0
    var folded = 0
    private var evidenceBytes = 0

    mutating func append(_ side: PullSide, _ line: Int, _ decision: PullDecision) throws {
        changed += 1
        if decision.inherited == .critical {
            critical += 1
        }
        if decision.presentation == .unimportant {
            folded += 1
        }
        level = max(level ?? .unimportant, decision.presentation)
        let previous = side == .old ? old.last : new.last
        guard line > (previous?.lines.upperBound ?? 0)
        else { throw RuleFailure("Invalid source coordinates.") }
        var start = line
        if let previous, previous.lines.upperBound == line - 1, previous.decision == decision {
            start = previous.lines.lowerBound
            if side == .old {
                old.removeLast()
            } else {
                new.removeLast()
            }
        } else {
            // Alternating matches can repeat long names and reasons in every
            // interval. Bound expanded evidence before retaining another copy.
            evidenceBytes += 256
            for match in decision.old + decision.new {
                evidenceBytes += 128 + match.path.utf8.count + match.name.utf8
                    .count + (match.reason?.utf8.count ?? 0)
            }
            guard evidenceBytes <= 2_000_000
            else { throw RuleFailure("Too much rule evidence for one file.") }
        }
        let range = PullRuleRange(side: side, lines: start ... line, decision: decision)
        if side == .old {
            old.append(range)
        } else {
            new.append(range)
        }
    }
}

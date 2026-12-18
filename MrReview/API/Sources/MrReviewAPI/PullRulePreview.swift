import Foundation

/// Compare the same complete patch twice with temporary overrides set aside.
/// A miss illustrates a file whose presentation would stay the same.
public struct PullRulePreview: Codable, Hashable, Sendable {
    public struct Example: Codable, Hashable, Sendable {
        public let fileID: String
        public let path: String
        public let base: PullCriticality
        public let proposed: PullCriticality
        public let changedLines: Int
        public let warnings: [String]
    }

    public private(set) var fileCount = 0
    public private(set) var changedFiles = 0
    public private(set) var changedLines = 0
    public private(set) var incompleteFiles = 0
    public private(set) var matches = [Example]()
    public private(set) var misses = [Example]()
    public private(set) var unavailable = [Example]()

    public init() {}

    public mutating func record(
        file: PullFile,
        base: PullClassification,
        proposed: PullClassification,
    ) {
        fileCount += 1
        var warnings = base.warnings + proposed.warnings
        if base.changedCount != proposed.changedCount {
            warnings
                .append("Different patch totals. Compare the same complete patch on both sides.")
        }
        var affected = 0
        if warnings.isEmpty {
            // Both runs cover precisely the same changed lines. Their interval
            // boundaries can differ, so count by source coordinate just once.
            for range in base.ranges {
                for line in range.lines {
                    let other = proposed.decision(side: range.side, line: line)
                    if other.level != range.decision.level || other.presentation != range.decision
                        .presentation
                    {
                        affected += 1
                    }
                }
            }
        }
        let example = Example(
            fileID: file.id,
            path: file.path,
            base: base.level,
            proposed: proposed.level,
            changedLines: affected,
            warnings: warnings,
        )
        let exampleLimit = 5
        if !warnings.isEmpty {
            incompleteFiles += 1
            if unavailable.count < exampleLimit {
                unavailable.append(example)
            }
        } else if affected > 0 || base.level != proposed.level || base.file.level != proposed.file
            .level
        {
            changedFiles += 1
            changedLines += affected
            if matches.count < exampleLimit {
                matches.append(example)
            }
        } else if misses.count < exampleLimit {
            misses.append(example)
        }
    }
}

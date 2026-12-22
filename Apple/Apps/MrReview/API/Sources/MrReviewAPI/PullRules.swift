import Foundation

/// The order has meaning only when two sides of an edit need different amounts of context.
public enum PullCriticality: String, Codable, Hashable, Sendable, CaseIterable, Comparable {
    case unimportant
    case skim
    case regular
    case critical

    public static func < (lhs: Self, rhs: Self) -> Bool {
        allCases.firstIndex(of: lhs)! < allCases.firstIndex(of: rhs)!
    }
}

public struct PullRuleMatch: Codable, Hashable, Sendable {
    public let path: String
    public let line: Int
    public let name: String
    public let reason: String?
    public let level: PullCriticality

    public init(path: String, line: Int, name: String, reason: String?, level: PullCriticality) {
        self.path = path
        self.line = line
        self.name = name
        self.reason = reason
        self.level = level
    }
}

/// Each present side has an ordered history, possibly empty. The last match wins
/// on that side. Keep the inherited result even when an owner override wins.
public struct PullDecision: Codable, Hashable, Sendable {
    public let old: [PullRuleMatch]
    public let new: [PullRuleMatch]
    public let oldLevel: PullCriticality?
    public let newLevel: PullCriticality?
    public var inherited: PullCriticality {
        max(oldLevel ?? .unimportant, newLevel ?? .unimportant)
    }

    public let override: PullCriticality?
    public let reveal: String?

    public var level: PullCriticality {
        override ?? inherited
    }

    public var presentation: PullCriticality {
        reveal == nil ? level : max(level, .regular)
    }

    public init(
        old: [PullRuleMatch],
        new: [PullRuleMatch],
        oldLevel: PullCriticality?,
        newLevel: PullCriticality?,
        override: PullCriticality?,
        reveal: String?,
    ) {
        self.old = old
        self.new = new
        self.oldLevel = oldLevel
        self.newLevel = newLevel
        self.override = override
        self.reveal = reveal
    }
}

public struct PullRuleRange: Codable, Hashable, Sendable {
    public let side: PullSide
    public let lines: ClosedRange<Int>
    public let decision: PullDecision

    public init(side: PullSide, lines: ClosedRange<Int>, decision: PullDecision) {
        self.side = side
        self.lines = lines
        self.decision = decision
    }
}

public struct PullClassification: Codable, Hashable, Sendable {
    /// Only collapse a whole file when this is unimportant. A later exception,
    /// focus target, settings edit or incomplete input can keep the file open.
    public let level: PullCriticality
    public let file: PullDecision
    /// Disjoint, in ascending source order within each side. Only edits occur here.
    public let ranges: [PullRuleRange]
    public let settings: Bool
    public let warnings: [String]
    /// Counts edited source lines on both sides. An image or metadata-only
    /// change counts as one critical item and zero text lines.
    public let criticalCount: Int
    public let foldedCount: Int
    public let changedCount: Int

    public init(
        level: PullCriticality,
        file: PullDecision,
        ranges: [PullRuleRange],
        settings: Bool,
        warnings: [String],
        criticalCount: Int,
        foldedCount: Int,
        changedCount: Int,
    ) {
        self.level = level
        self.file = file
        self.ranges = ranges
        self.settings = settings
        self.warnings = warnings
        self.criticalCount = criticalCount
        self.foldedCount = foldedCount
        self.changedCount = changedCount
    }

    public func decision(side: PullSide, line: Int) -> PullDecision {
        // Binary search matters when adjacent additions alternate between rules.
        // Old ranges precede new ranges in the response.
        var lower = 0
        var upper = ranges.count
        while lower < upper {
            let middle = lower + (upper - lower) / 2
            let range = ranges[middle]
            if range.side == side, range.lines.contains(line) {
                return range.decision
            }
            let earlier = range.side == side ? range.lines.upperBound < line : range.side == .old
            if earlier {
                lower = middle + 1
            } else {
                upper = middle
            }
        }
        return file
    }

    /// Call only after confirming the exact file is unchanged. Comparing
    /// counts alone misses one critical assignment replacing another.
    public func introducesCritical(comparedTo previous: Self) -> Bool {
        if !warnings.isEmpty || !previous.warnings.isEmpty {
            return true
        }
        if file.inherited == .critical, previous.file.inherited != .critical {
            return true
        }
        return ranges.contains { range in
            range.decision.inherited == .critical && range.lines.contains {
                previous.decision(side: range.side, line: $0).inherited != .critical
            }
        }
    }
}

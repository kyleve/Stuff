import Foundation

/// The wire contract is independent of app release numbers and local store formats.
/// Keep the existing header spelling so older peers can report the version mismatch.
public enum ReviewBuild {
    public static let id = "mr-review-0013"

    /// Use ordering for upgrade direction and to prevent downgrades. Connections
    /// still require the exact identifier, including its canonical spelling.
    public static func number(_ value: String) -> Int? {
        let prefix = "mr-review-"
        let digits = value.dropFirst(prefix.count)
        guard value.hasPrefix(prefix), digits.count >= 4,
              digits.utf8.allSatisfy({ (48 ... 57).contains($0) }),
              digits.count == 4 || digits.first != "0"
        else { return nil }
        return Int(digits)
    }
}

public enum BlockKind: String, Codable, Sendable {
    case heading
    case paragraph
    case code
    case diagram
    case figure
    case table
    case list
    case quote
    case rule
    case raw
}

public struct ReviewDocument: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public let path: String
    public let title: String
    public let blocks: [ReviewBlock]

    public init(
        id: String,
        path: String,
        title: String,
        blocks: [ReviewBlock],
    ) {
        self.id = id
        self.path = path
        self.title = title
        self.blocks = blocks
    }
}

public struct ReviewBlock: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public let kind: BlockKind
    public let source: String
    public let line: Int
    public let endLine: Int
    public let level: Int
    public let language: String?
    public let assetID: String?
    public let anchor: String?
    public let text: String?

    public init(
        id: String,
        kind: BlockKind,
        source: String,
        line: Int,
        endLine: Int,
        level: Int = 0,
        language: String? = nil,
        assetID: String? = nil,
        anchor: String? = nil,
        text: String? = nil,
    ) {
        self.id = id
        self.kind = kind
        self.source = source
        self.line = line
        self.endLine = endLine
        self.level = level
        self.language = language
        self.assetID = assetID
        self.anchor = anchor
        self.text = text
    }
}

public struct ReviewFocus: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public let reason: String
    public let pageID: String?
    public let blockIDs: [String]
    public let excerpt: String?
    public let sourcePageID: String?
    public let sourceLine: Int?
    public let issue: String?

    public init(
        id: String,
        reason: String,
        pageID: String?,
        blockIDs: [String],
        excerpt: String? = nil,
        issue: String? = nil,
        sourcePageID: String? = nil,
        sourceLine: Int? = nil,
    ) {
        self.id = id
        self.reason = reason
        self.pageID = pageID
        self.blockIDs = blockIDs
        self.excerpt = excerpt
        self.issue = issue
        self.sourcePageID = sourcePageID
        self.sourceLine = sourceLine
    }
}

public struct ReviewContent: Codable, Hashable, Sendable {
    public let digest: String
    public let pages: [ReviewDocument]
    public let focus: [ReviewFocus]
    public let assets: [ReviewAsset]
    public let issues: [String]

    public init(
        digest: String,
        pages: [ReviewDocument],
        focus: [ReviewFocus],
        assets: [ReviewAsset],
        issues: [String] = [],
    ) {
        self.digest = digest
        self.pages = pages
        self.focus = focus
        self.assets = assets
        self.issues = issues
    }
}

public struct ReviewAsset: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public let path: String
    public let digest: String
    public let mediaType: String
    public let byteCount: Int
    public let source: String?

    public init(
        id: String,
        path: String,
        digest: String,
        mediaType: String,
        byteCount: Int,
        source: String? = nil,
    ) {
        self.id = id
        self.path = path
        self.digest = digest
        self.mediaType = mediaType
        self.byteCount = byteCount
        self.source = source
    }
}

public struct ReviewChanges: Codable, Hashable, Sendable {
    public let reviews: [ReviewSummary]
    public let removed: [String]
    public let cursor: String
    public let reset: Bool
    public let more: Bool

    public init(
        reviews: [ReviewSummary],
        removed: [String],
        cursor: String,
        reset: Bool,
        more: Bool = false,
    ) {
        self.reviews = reviews
        self.removed = removed
        self.cursor = cursor
        self.reset = reset
        self.more = more
    }
}

/// Small enough for inventory sync. Missing counts mean that the corresponding
/// history or discussion could not be verified.
public struct PlanListDetails: Codable, Hashable, Sendable {
    public let pages: Int
    public let revisions: Int?
    public let openThreads: Int?
    public let focusCount: Int
    public let focus: [String]

    public init(pages: Int, revisions: Int?, openThreads: Int?, focusCount: Int, focus: [String]) {
        self.pages = pages
        self.revisions = revisions
        self.openThreads = openThreads
        self.focusCount = focusCount
        self.focus = focus
    }
}

public struct ReviewSummary: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public let title: String
    /// Nil identifies the original service checkout. Never send its disk path.
    public let worktree: UUID?
    public let series: String
    public let digest: String
    public let issue: String?
    public let historyDigest: String?
    public let historyIssue: String?
    public let discussionDigest: String?
    public let guidanceDigest: String?
    public let draftsDigest: String?
    public let discussionIssue: String?
    public let seriesIdentity: String?
    public let answersDigest: String?
    private let maintenance: Bool?
    public var paused: Bool {
        maintenance == true
    }

    public let clearanceDigest: String?
    public let details: PlanListDetails?

    public init(
        id: String,
        title: String,
        worktree: UUID? = nil,
        series: String,
        digest: String,
        issue: String? = nil,
        historyDigest: String? = nil,
        historyIssue: String? = nil,
        discussionDigest: String? = nil,
        guidanceDigest: String? = nil,
        draftsDigest: String? = nil,
        discussionIssue: String? = nil,
        seriesIdentity: String? = nil,
        answersDigest: String? = nil,
        clearanceDigest: String? = nil,
        paused: Bool = false,
        details: PlanListDetails? = nil,
    ) {
        self.id = id
        self.title = title
        self.worktree = worktree
        self.series = series
        self.digest = digest
        self.issue = issue
        self.historyDigest = historyDigest
        self.historyIssue = historyIssue
        self.discussionDigest = discussionDigest
        self.guidanceDigest = guidanceDigest
        self.draftsDigest = draftsDigest
        self.discussionIssue = discussionIssue
        self.seriesIdentity = seriesIdentity
        self.answersDigest = answersDigest
        maintenance = paused ? true : nil
        self.clearanceDigest = clearanceDigest
        self.details = details
    }
}

public struct ReviewFailure: Codable, Hashable, Sendable {
    public let message: String
    public let build: String

    public init(
        message: String,
        build: String = ReviewBuild.id,
    ) {
        self.message = message
        self.build = build
    }
}

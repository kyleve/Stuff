import Foundation

/// A public route selects an enabled repository. The paired mini supplies its
/// immutable GitHub identity and local registration before resolving content.
public struct PullID: Hashable, Codable, Sendable {
    public let repository: String
    public let number: Int

    public init(repository: String, number: Int) {
        self.repository = repository
        self.number = number
    }

    public static func validRepository(_ name: String) -> Bool {
        let parts = name.split(separator: "/", omittingEmptySubsequences: false)
        return parts.count == 2 && !parts[0].hasPrefix("-") && parts.allSatisfy {
            !$0.isEmpty && $0.count <= 100 && $0 != "." && $0 != ".." &&
                $0.utf8.allSatisfy { (48 ... 57).contains($0) || (65 ... 90).contains($0) ||
                    (97 ... 122).contains($0) || [45, 46, 95].contains($0)
                }
        }
    }

    public var url: URL {
        URL(string: "https://github.com")!.appending(path: repository)
            .appending(path: "pull/\(number)")
    }

    public var appURL: URL {
        URL(string: "mrreview://pr")!.appending(path: "\(repository)/\(number)")
    }

    public init?(url: URL) {
        guard let parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
              parts.user == nil, parts.password == nil, parts.port == nil, parts.query == nil,
              parts.fragment == nil, url.absoluteString.utf8.count <= 4096 else { return nil }
        var fields = parts.percentEncodedPath.split(
            separator: "/",
            omittingEmptySubsequences: false,
        )
        guard fields.first == "" else { return nil }
        fields.removeFirst()
        switch (parts.scheme?.lowercased(), parts.percentEncodedHost?.lowercased()) {
            case ("https", "github.com"):
                if fields.last == "" {
                    fields.removeLast()
                }
                if fields.count == 5,
                   ["files", "changes", "commits"].contains(fields[4])
                {
                    fields.removeLast()
                }
                guard fields.count == 4, fields.remove(at: 2) == "pull" else { return nil }
            case ("mrreview", "pr"): break
            default: return nil
        }
        guard fields.count == 3, !fields[0].hasPrefix("-"),
              let number = Int(fields[2]), number > 0,
              String(number) == fields[2] else { return nil }
        let repository = fields.prefix(2).joined(separator: "/")
        guard Self.validRepository(repository) else { return nil }
        self.init(repository: repository, number: number)
    }
}

public struct PullRepository: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public let name: String
    public let account: String
    public let registration: UUID

    public init(id: String, name: String, account: String, registration: UUID) {
        self.id = id
        self.name = name
        self.account = account
        self.registration = registration
    }
}

public struct PullSummary: Codable, Hashable, Sendable, Identifiable {
    public let id: PullID
    public let title: String
    public let baseRef: String
    public let headRef: String
    public let base: String
    public let head: String
    public let draft: Bool
    public let state: String
    public let bodyDigest: String?

    public init(
        id: PullID,
        title: String,
        baseRef: String,
        headRef: String,
        base: String,
        head: String,
        draft: Bool,
        state: String,
        bodyDigest: String? = nil,
    ) {
        self.id = id
        self.title = title
        self.baseRef = baseRef
        self.headRef = headRef
        self.base = base
        self.head = head
        self.draft = draft
        self.state = state
        self.bodyDigest = bodyDigest
    }
}

public struct PullListing: Codable, Hashable, Sendable {
    public let repository: PullRepository
    public let pulls: [PullSummary]
    public let issue: String?
    public let denied: Bool
    /// Optional display data keyed by PR number within this repository.
    public let details: [Int: PullListDetails]?

    public init(
        repository: PullRepository,
        pulls: [PullSummary],
        issue: String?,
        denied: Bool = false,
        details: [Int: PullListDetails]? = nil,
    ) {
        self.details = details
        self.denied = denied
        self.repository = repository
        self.pulls = pulls
        self.issue = issue
    }
}

public struct PullListDetails: Codable, Hashable, Sendable {
    public let changes: PullChangeCounts?
    /// A complete ordered stack including this PR, or empty when unavailable.
    public let stack: [Int]
    public let focus: [String]
    /// Includes distinct reasons beyond the bounded preview.
    public let focusCount: Int?

    public init(
        changes: PullChangeCounts? = nil,
        stack: [Int] = [],
        focus: [String] = [],
        focusCount: Int? = nil,
    ) {
        self.changes = changes
        self.stack = stack
        self.focus = focus
        self.focusCount = focusCount
    }
}

public struct PullChangeCounts: Codable, Hashable, Sendable {
    public let categories: [PullChangeCount]
    public let total: PullChangeCount

    public init(categories: [PullChangeCount], total: PullChangeCount) {
        self.categories = categories
        self.total = total
    }
}

public struct PullChangeCount: Codable, Hashable, Sendable {
    public let category: String
    public let files: Int
    public let additions: Int
    public let deletions: Int
    /// Missing when the source does not report binary file counts.
    public let binary: Int?

    public init(category: String, files: Int, additions: Int, deletions: Int, binary: Int? = nil) {
        self.category = category
        self.files = files
        self.additions = additions
        self.deletions = deletions
        self.binary = binary
    }
}

public struct PullMetadata: Codable, Hashable, Sendable {
    public let summary: PullSummary
    public let body: String?
    public let stack: [PullSummary]
    public let issue: String?

    public init(summary: PullSummary, body: String?, stack: [PullSummary], issue: String?) {
        self.summary = summary
        self.body = body
        self.stack = stack
        self.issue = issue
    }
}

public struct PullReview: Codable, Hashable, Sendable {
    public let repository: PullRepository
    public let metadata: PullMetadata
    public let diff: PullDiff
    public let focus: [PullFocus]
    public let plans: [PullPlan]
    public let archives: [PullArchive]?

    public init(
        repository: PullRepository,
        metadata: PullMetadata,
        diff: PullDiff,
        focus: [PullFocus],
        plans: [PullPlan],
        archives: [PullArchive]? = nil,
    ) {
        self.repository = repository
        self.metadata = metadata
        self.diff = diff
        self.focus = focus
        self.plans = plans
        self.archives = archives
    }
}

public struct PullFocus: Codable, Hashable, Sendable {
    public let reason: String
    public let fileID: String?
    public let side: PullSide?
    public let lines: ClosedRange<Int>?
    public let issue: String?

    public init(
        reason: String,
        fileID: String?,
        side: PullSide?,
        lines: ClosedRange<Int>?,
        issue: String?,
    ) {
        self.reason = reason
        self.fileID = fileID
        self.side = side
        self.lines = lines
        self.issue = issue
    }
}

public struct PullPlan: Codable, Hashable, Sendable {
    public let series: String
    public let phase: String?
    public let destination: ReviewDestination?
    public let issue: String?

    public init(series: String, phase: String?, destination: ReviewDestination?, issue: String?) {
        self.series = series
        self.phase = phase
        self.destination = destination
        self.issue = issue
    }
}

public struct PullRead: Codable, Hashable, Sendable {
    public let id: PullID
    public let registration: UUID
    public let comparison: String
    public let fileID: String

    public init(id: PullID, registration: UUID, comparison: String, fileID: String) {
        self.id = id
        self.registration = registration
        self.comparison = comparison
        self.fileID = fileID
    }
}

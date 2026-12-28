import Foundation

/// A PR pin or a plan revision/live digest. A bookmark also includes the
/// exact file, line, section or discussion visited by the reader.
public enum ProgressReview: Codable, Hashable, Sendable {
    case pull(PullDestination)
    case plan(ReviewDestination)

    public var url: URL {
        switch self {
            case let .pull(value): value.url
            case let .plan(value): value.url
        }
    }
}

public enum ProgressQuery: Codable, Sendable {
    case version
    case read(ProgressReview)
    case write(ProgressWrite)
    case compare(ProgressTarget)
    case viewerOptions(ProgressTarget)
    case viewer(ProgressTarget, choiceID: String, side: PullSide)
    case image(ProgressTarget, part: Int, side: PullSide)
}

public struct ProgressTarget: Codable, Hashable, Sendable {
    public let review: ProgressReview
    public let fileID: String
    public let fingerprint: String
    public let generation: UUID

    public init(review: ProgressReview, fileID: String, fingerprint: String, generation: UUID) {
        self.review = review
        self.fileID = fileID
        self.fingerprint = fingerprint
        self.generation = generation
    }
}

public enum ProgressAction: Codable, Hashable, Sendable {
    case review
    case skip
    case reset
    case acknowledge
    case undo
    case opened
    case bookmark(ProgressReview, sequence: Int64)
}

public struct ProgressWrite: Codable, Hashable, Sendable, Identifiable {
    public let id: UUID
    public let target: ProgressTarget
    public let action: ProgressAction

    public init(id: UUID = UUID(), target: ProgressTarget, action: ProgressAction) {
        self.id = id
        self.target = target
        self.action = action
    }
}

public struct ProgressReceipt: Codable, Hashable, Sendable {
    public let id: UUID
    public let applied: Bool
    public let version: UUID

    public init(id: UUID, applied: Bool, version: UUID) {
        self.id = id
        self.applied = applied
        self.version = version
    }
}

public enum ProgressState: String, Codable, Hashable, Sendable {
    case remaining
    case reviewed
    case skipped
    case acknowledged
}

public struct ProgressFile: Codable, Hashable, Sendable, Identifiable {
    /// Matches the PR manifest file ID or plan page ID unless withdrawn.
    public var id: String {
        target.fileID
    }

    public let path: String
    public let target: ProgressTarget
    public let state: ProgressState
    public let editable: Bool
    public let withdrawn: Bool
    public let changed: Bool
    public let reason: String?
    public let issue: String?
    public let canCompare: Bool
    public let preferComparison: Bool

    public init(
        path: String,
        target: ProgressTarget,
        state: ProgressState,
        editable: Bool = true,
        withdrawn: Bool = false,
        changed: Bool = false,
        reason: String? = nil,
        issue: String? = nil,
        canCompare: Bool = false,
        preferComparison: Bool = false,
    ) {
        self.path = path
        self.target = target
        self.state = state
        self.editable = editable
        self.withdrawn = withdrawn
        self.changed = changed
        self.reason = reason
        self.issue = issue
        self.canCompare = canCompare
        self.preferComparison = preferComparison
    }
}

public struct ProgressBookmark: Codable, Hashable, Sendable, Identifiable {
    public var id: String {
        deviceID
    }

    public let deviceID: String
    public let deviceName: String
    public let currentDevice: Bool
    public let location: ProgressReview
    public let target: ProgressTarget
    public let sequence: Int64
    public let saved: Date
    /// The corresponding file in this inventory, only when its input still matches.
    public let restoredFileID: String?

    public init(
        deviceID: String,
        deviceName: String,
        currentDevice: Bool,
        location: ProgressReview,
        target: ProgressTarget,
        sequence: Int64,
        saved: Date,
        restoredFileID: String?,
    ) {
        self.deviceID = deviceID
        self.deviceName = deviceName
        self.currentDevice = currentDevice
        self.location = location
        self.target = target
        self.sequence = sequence
        self.saved = saved
        self.restoredFileID = restoredFileID
    }
}

public struct ProgressSnapshot: Codable, Hashable, Sendable {
    public let review: ProgressReview
    public let version: UUID
    /// Historical snapshots never move the active inventory backwards.
    public let current: Bool
    public let files: [ProgressFile]
    public let bookmarks: [ProgressBookmark]
    public let undo: ProgressTarget?

    public init(
        review: ProgressReview,
        version: UUID,
        current: Bool,
        files: [ProgressFile],
        bookmarks: [ProgressBookmark] = [],
        undo: ProgressTarget? = nil,
    ) {
        self.review = review
        self.version = version
        self.current = current
        self.files = files
        self.bookmarks = bookmarks
        self.undo = undo
    }
}

public struct ProgressComparison: Codable, Hashable, Sendable {
    public let before: String
    public let after: String
    public let parts: [ProgressPart]

    public init(before: String, after: String, parts: [ProgressPart]) {
        self.before = before
        self.after = after
        self.parts = parts
    }
}

public struct ProgressPart: Codable, Hashable, Sendable {
    public let title: String
    public let lines: [PullLine]
    public let oldImage: Bool
    public let newImage: Bool
    public let issue: String?

    public init(
        title: String,
        lines: [PullLine] = [],
        oldImage: Bool = false,
        newImage: Bool = false,
        issue: String? = nil,
    ) {
        self.title = title
        self.lines = lines
        self.oldImage = oldImage
        self.newImage = newImage
        self.issue = issue
    }
}

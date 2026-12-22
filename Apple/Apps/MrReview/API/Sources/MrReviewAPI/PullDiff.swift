import Foundation

/// The base tip supplies settings. The merge base is the old side of the patch.
public struct PullDiff: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public let base: String
    public let mergeBase: String
    public let head: String
    public let files: [PullFile]

    public init(id: String, base: String, mergeBase: String, head: String, files: [PullFile]) {
        self.id = id
        self.base = base
        self.mergeBase = mergeBase
        self.head = head
        self.files = files
    }
}

public enum PullSide: String, Codable, Hashable, Sendable {
    case old
    case new
}

public struct PullBlob: Codable, Hashable, Sendable {
    public let path: String
    public let mode: String
    public let oid: String

    /// Git names are arbitrary bytes. Even valid UTF-8 names can compare equal
    /// under Unicode normalization. Use the file handle for all reads.
    public let rawPath: Data

    public init(path: String, mode: String, oid: String, rawPath: Data? = nil) {
        self.path = path
        self.mode = mode
        self.oid = oid
        self.rawPath = rawPath ?? Data(path.utf8)
    }

    public var imageType: String? {
        guard mode == "100644" || mode == "100755" else { return nil }
        switch (path as NSString).pathExtension.lowercased() {
            case "png": return "image/png"
            case "jpg", "jpeg": return "image/jpeg"
            case "gif": return "image/gif"
            case "webp": return "image/webp"
            case "heic": return "image/heic"
            default: return nil
        }
    }
}

public struct PullFile: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    /// Git's change letter, including R (rename), C (copy) and T (type change).
    public let status: String
    public let old: PullBlob?
    public let new: PullBlob?
    public let additions: Int?
    public let deletions: Int?

    public var path: String {
        new?.path ?? old?.path ?? ""
    }

    public var isImage: Bool {
        old?.imageType != nil || new?.imageType != nil
    }

    public init(
        id: String,
        status: String,
        old: PullBlob?,
        new: PullBlob?,
        additions: Int?,
        deletions: Int?,
    ) {
        self.id = id
        self.status = status
        self.old = old
        self.new = new
        self.additions = additions
        self.deletions = deletions
    }

    public subscript(side: PullSide) -> PullBlob? {
        switch side {
            case .old: old
            case .new: new
        }
    }
}

public struct PullPatch: Codable, Hashable, Sendable {
    public let file: PullFile
    public let lines: [PullLine]
    public let issue: String?

    /// Displayed Markdown code lines, including delimiters, when a hunk
    /// skips possible fence boundaries. Older patches omit these hints.
    public let oldCodeLines: IndexSet?
    public let newCodeLines: IndexSet?

    public init(
        file: PullFile,
        lines: [PullLine],
        issue: String?,
        oldCodeLines: IndexSet? = nil,
        newCodeLines: IndexSet? = nil,
    ) {
        self.file = file
        self.lines = lines
        self.issue = issue
        self.oldCodeLines = oldCodeLines
        self.newCodeLines = newCodeLines
    }
}

public struct PullLine: Codable, Hashable, Sendable {
    public enum Kind: String, Codable, Hashable, Sendable {
        case context
        case addition
        case deletion
        case header
        case note
    }

    public let kind: Kind
    public let old: Int?
    public let new: Int?
    /// Source text excludes the diff marker. Header and note rows have no source coordinates.
    public let text: String

    public init(kind: Kind, old: Int?, new: Int?, text: String) {
        self.kind = kind
        self.old = old
        self.new = new
        self.text = text
    }
}

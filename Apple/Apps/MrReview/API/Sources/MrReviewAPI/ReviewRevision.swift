import Foundation

/// A logical input changed against one parent. Both hashes refer to the exact
/// captured bytes. A missing side means the file was added or removed.
public struct ReviewInputChange: Codable, Hashable, Sendable {
    public let path: String
    public let parent: String?
    public let before: String?
    public let after: String?

    public init(path: String, parent: String?, before: String?, after: String?) {
        self.path = path
        self.parent = parent
        self.before = before
        self.after = after
    }
}

/// The ID survives a merge. Display order can change when siblings are reconciled.
public struct ReviewRevision: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public let title: String
    public let author: String
    public let explanation: String
    public let digest: String
    public let created: Date
    public let parents: [String]
    public let base: String?
    public let order: [String]
    public let changes: [ReviewInputChange]

    public init(
        id: String,
        title: String,
        author: String,
        explanation: String,
        digest: String,
        created: Date,
        parents: [String],
        base: String?,
        order: [String],
        changes: [ReviewInputChange] = [],
    ) {
        self.id = id
        self.title = title
        self.author = author
        self.explanation = explanation
        self.digest = digest
        self.created = created
        self.parents = parents
        self.base = base
        self.order = order
        self.changes = changes
    }
}

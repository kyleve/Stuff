import Foundation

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
    }
}

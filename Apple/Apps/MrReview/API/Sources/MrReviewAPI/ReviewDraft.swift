import Foundation

/// A private composer snapshot. Two devices editing the same version produce
/// different children. Keep both until the owner sends or discards each one.
public struct ReviewDraft: Codable, Hashable, Sendable {
    public let draftID: String
    public let versionID: String
    public let parentVersionID: String?
    public let payload: Data
    public let destination: String?

    public init(
        draftID: String,
        versionID: String,
        parentVersionID: String?,
        payload: Data,
        destination: String? = nil,
    ) {
        self.draftID = draftID
        self.versionID = versionID
        self.parentVersionID = parentVersionID
        self.payload = payload
        self.destination = destination
    }
}

public enum ReviewDraftChange: Codable, Hashable, Sendable {
    case save(ReviewDraft)
    case remove(draftID: String, versionID: String)
}

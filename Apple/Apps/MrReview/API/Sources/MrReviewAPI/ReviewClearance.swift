import Foundation

public struct ClearanceResult: Codable, Hashable, Sendable {
    public let status: String
    public let blockers: [String]
    public let unknowns: [String]

    public init(status: String, blockers: [String] = [], unknowns: [String] = []) {
        self.status = status
        self.blockers = blockers
        self.unknowns = unknowns
    }
}

public struct ReviewClearance: Codable, Hashable, Sendable {
    public let checkedAt: String?
    public let scope: String
    public let signOff: ClearanceResult
    public let completion: ClearanceResult
    public let publication: String
    public let evidence: [String]

    public init(
        checkedAt: String?,
        scope: String,
        signOff: ClearanceResult,
        completion: ClearanceResult,
        publication: String,
        evidence: [String],
    ) {
        self.checkedAt = checkedAt
        self.scope = scope
        self.signOff = signOff
        self.completion = completion
        self.publication = publication
        self.evidence = evidence
    }
}

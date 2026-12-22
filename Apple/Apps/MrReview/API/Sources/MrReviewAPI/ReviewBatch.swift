import Foundation

/// The ID locates a private request in one checkout. Copying or displaying
/// the request does not send it to an agent or grant permission to publish.
public struct ReviewBatch: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public let fingerprint: String
    public let requestIDs: [String]
    public let latestEvents: [String: String]
    public let issues: [String]
    public let branch: String
    public let files: [String]
    public let removedInputs: [String: String]
    public let registration: String?
    public let draftDigest: String?
    public let historyDigest: String?
    public let discussionDigest: String?
    public let guidanceDigest: String?

    public init(
        id: String,
        fingerprint: String,
        requestIDs: [String],
        latestEvents: [String: String],
        issues: [String],
        branch: String = "",
        files: [String] = [],
        removedInputs: [String: String] = [:],
        registration: String? = nil,
        draftDigest: String? = nil,
        historyDigest: String? = nil,
        discussionDigest: String? = nil,
        guidanceDigest: String? = nil,

    ) {
        self.id = id
        self.fingerprint = fingerprint
        self.requestIDs = requestIDs
        self.latestEvents = latestEvents
        self.issues = issues
        self.branch = branch
        self.files = files
        self.removedInputs = removedInputs
        self.registration = registration
        self.draftDigest = draftDigest
        self.historyDigest = historyDigest
        self.discussionDigest = discussionDigest
        self.guidanceDigest = guidanceDigest
    }

    /// A pasted request and an ACP turn convey exactly the same authority.
    public func handoff(series: String) -> String? {
        guard let registration, issues.isEmpty else { return nil }
        let intent = requestIDs.isEmpty
            ? "Publish this reviewed series only. Leave all pending work untouched."
            : "Handle only the selected requests, reply in place, then publish this reviewed series."
        return """
        Mr Review batch \(id) for Plans/\(series), checkout and branch identity \(registration).
        Inspect this exact request with the trusted Mr Review batch show command. \(intent)
        Follow the planning workflow and verify the batch before committing and pushing. Stop for renewed confirmation if the preview changed. This request does not authorize implementation or sign-off.
        """
    }
}

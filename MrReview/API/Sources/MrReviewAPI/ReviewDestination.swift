import Foundation

/// A navigation request. Only the user's paired service may resolve these opaque IDs.
public struct ReviewDestination: Hashable, Codable, Sendable {
    public let reviewID: String
    public let pageID: String
    public let section: String?
    public let digest: String?
    public let revision: String?
    public let from: String?
    public let thread: String?
    public let note: String?

    public init(
        reviewID: String,
        pageID: String,
        section: String? = nil,
        digest: String? = nil,
        revision: String? = nil,
        from: String? = nil,
        thread: String? = nil,
        note: String? = nil,
    ) {
        self.reviewID = reviewID
        self.pageID = pageID
        self.section = section
        self.digest = digest
        self.revision = revision
        self.from = from
        self.thread = thread
        self.note = note
    }

    public var url: URL {
        var parts = URLComponents()
        parts.scheme = "mrreview"
        parts.host = "plan"
        parts.path = "/\(reviewID)/\(pageID)"
        let fields = [
            ("revision", revision),
            ("from", from),
            ("thread", thread),
            ("note", note),
            ("section", section),
            ("digest", digest),
        ].compactMap { key, value in value.map { URLQueryItem(name: key, value: $0) } }
        parts.queryItems = fields.isEmpty ? nil : fields
        // Components here have a fixed authority and Foundation encodes all dynamic values.
        return parts.url!
    }

    public init?(url: URL) {
        guard url.absoluteString.utf8.count <= 4096,
              let parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
              parts.scheme?.lowercased() == "mrreview", parts.percentEncodedHost == "plan",
              parts.user == nil, parts.password == nil, parts.port == nil, parts.fragment == nil
        else { return nil }
        let ids = parts.percentEncodedPath.split(separator: "/", omittingEmptySubsequences: false)
        guard ids.count == 3, ids[0].isEmpty, Self.validID(String(ids[1])),
              Self.validID(String(ids[2])) else { return nil }
        var values: [String: String] = [:]
        for item in parts.queryItems ?? [] {
            guard ["section", "digest", "revision", "from", "thread", "note"].contains(item.name),
                  values[item.name] == nil, let value = item.value, !value.isEmpty,
                  value.utf8.count <= 512,
                  value.rangeOfCharacter(from: .controlCharacters) == nil,
                  item.name == "section" || Self.validID(value)
            else { return nil }
            values[item.name] = value
        }
        guard values["revision"] == nil || values["digest"] == nil,
              values["thread"] == nil || values["note"] == nil else { return nil }
        self.init(
            reviewID: String(ids[1]),
            pageID: String(ids[2]),
            section: values["section"],
            digest: values["digest"],
            revision: values["revision"],
            from: values["from"],
            thread: values["thread"],
            note: values["note"],
        )
    }

    private static func validID(_ value: String) -> Bool {
        !value.isEmpty && value.utf8.count <= 256 && value != "." && value != ".." &&
            value.utf8.allSatisfy { byte in
                (48 ... 57).contains(byte) || (65 ... 90).contains(byte) || (97 ... 122)
                    .contains(byte) ||
                    [45, 46, 95, 126].contains(byte)
            }
    }
}

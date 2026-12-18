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
    public let association: PullAssociation?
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
        association: PullAssociation? = nil,
    ) {
        self.reviewID = reviewID
        self.pageID = pageID
        self.section = section
        self.digest = digest
        self.revision = revision
        self.from = from
        self.thread = thread
        self.association = association
        self.note = note
    }

    public var url: URL {
        var parts = URLComponents()
        parts.scheme = "mrreview"
        parts.host = "plan"
        parts.path = "/\(reviewID)/\(pageID)"
        var fields = [
            ("revision", revision),
            ("from", from),
            ("thread", thread),
            ("note", note),
            ("section", section),
            ("digest", digest),
        ].compactMap { key, value in value.map { URLQueryItem(name: key, value: $0) } }
        if let association {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys]
            // The association contains only strings, UUIDs and a PR number.
            let encoded = try! encoder.encode(association)
            fields.append(URLQueryItem(name: "association", value: encoded.base64EncodedString()))
        }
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
            guard ["section", "digest", "revision", "from", "thread", "note", "association"]
                .contains(item.name),
                values[item.name] == nil, let value = item.value, !value.isEmpty,
                value.utf8.count <= (item.name == "association" ? 2048 : 512),
                value.rangeOfCharacter(from: .controlCharacters) == nil,
                item.name == "section" || item.name == "association" || Self.validID(value)
            else { return nil }
            values[item.name] = value
        }
        guard values["revision"] == nil || values["digest"] == nil,
              values["thread"] == nil || values["note"] == nil else { return nil }
        var association: PullAssociation?
        if let encoded = values["association"] {
            guard let bytes = Data(base64Encoded: encoded),
                  let value = try? JSONDecoder().decode(PullAssociation.self, from: bytes)
            else { return nil }
            association = value
        }
        self.init(
            reviewID: String(ids[1]),
            pageID: String(ids[2]),
            section: values["section"],
            digest: values["digest"],
            revision: values["revision"],
            from: values["from"],
            thread: values["thread"],
            note: values["note"],
            association: association,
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

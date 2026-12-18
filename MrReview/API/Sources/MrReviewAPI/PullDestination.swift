import Foundation

/// Links retain both the service registration and exact comparison. No
/// account, branch or network address is taken from a link to configure access.
public struct PullDestination: Hashable, Codable, Sendable {
    public let id: PullID
    public let registration: UUID
    public let comparison: String
    public let fileID: String?
    public let side: PullSide?
    public let lines: ClosedRange<Int>?
    public let threadID: String?
    public let viewer: ViewerSelection?

    public init(
        id: PullID,
        registration: UUID,
        comparison: String,
        fileID: String?,
        side: PullSide?,
        lines: ClosedRange<Int>?,
        threadID: String? = nil,
        viewer: ViewerSelection? = nil,
    ) {
        self.id = id
        self.registration = registration
        self.comparison = comparison
        self.fileID = fileID
        self.side = side
        self.lines = lines
        self.threadID = threadID
        self.viewer = viewer
    }

    public var url: URL {
        var parts = URLComponents(url: id.appURL, resolvingAgainstBaseURL: false)!
        var fields = [
            URLQueryItem(name: "review", value: registration.uuidString),
            URLQueryItem(name: "comparison", value: comparison),
        ]
        if let viewer {
            fields.append(.init(name: "viewer", value: viewer.target))
            if let id = viewer.source {
                fields.append(.init(name: "source", value: id))
            }
            if let id = viewer.recording, let state = viewer.state {
                fields.append(.init(name: "recording", value: id))
                fields.append(.init(name: "state", value: String(state)))
            }
        }
        if let threadID {
            fields.append(.init(name: "thread", value: threadID))
        }
        if let fileID {
            fields.append(.init(name: "file", value: fileID))
        }
        if let side {
            fields.append(.init(name: "side", value: side.rawValue))
        }
        if let lines {
            fields.append(.init(
                name: "lines",
                value: "\(lines.lowerBound)-\(lines.upperBound)",
            ))
        }
        parts.queryItems = fields
        return parts.url!
    }

    public init?(url: URL) {
        guard url.absoluteString.utf8.count <= 4096, url.scheme?.lowercased() == "mrreview",
              var parts = URLComponents(url: url, resolvingAgainstBaseURL: false)
        else { return nil }
        var values = [String: String]()
        for field in parts.queryItems ?? [] {
            guard [
                "review",
                "comparison",
                "file",
                "side",
                "lines",
                "thread",
                "viewer",
                "source",
                "recording",
                "state",
            ].contains(field.name),
                values[field.name] == nil, let value = field.value, !value.isEmpty,
                value.utf8.count <= 256,
                value
                    .allSatisfy({
                        $0.isASCII && ($0.isLetter || $0.isNumber || "-_.~".contains($0))
                    }) else { return nil }
            values[field.name] = value
        }
        parts.query = nil
        guard let plain = parts.url, let id = PullID(url: plain),
              let registration = values["review"].flatMap(UUID.init(uuidString:)),
              let comparison = values["comparison"] else { return nil }
        let file = values["file"]
        let side = values["side"].flatMap(PullSide.init(rawValue:))
        guard values["side"] == nil || (side != nil && file != nil) else { return nil }
        var lines: ClosedRange<Int>?
        if let range = values["lines"] {
            let bounds = range.split(separator: "-", omittingEmptySubsequences: false)
            guard side != nil, bounds.count == 2, let start = Int(bounds[0]),
                  let end = Int(bounds[1]),
                  start > 0, start <= end, end <= Int(Int32.max) else { return nil }
            lines = start ... end
        }
        var viewer: ViewerSelection?
        if let target = values["viewer"] {
            guard file == nil, values["thread"] == nil else { return nil }
            let state = values["state"].flatMap(Int.init)
            guard values["state"] == nil || state != nil,
                  let checked = ViewerSelection(
                      target: target,
                      source: values["source"],
                      recording: values["recording"],
                      state: state,
                  )
            else { return nil }
            viewer = checked
        } else if values["source"] != nil || values["recording"] != nil || values["state"] !=
            nil
        {
            return nil
        }
        self.init(
            id: id,
            registration: registration,
            comparison: comparison,
            fileID: file,
            side: side,
            lines: lines,
            threadID: values["thread"],
            viewer: viewer,
        )
    }
}

/// Repository setup stays on the local command socket. Paired devices may change private review
/// state.
public enum PullQuery: Codable, Sendable {
    case verifyAlert(String)
    case inbox(InboxRequest)
    case validate(PullAssociation, reviewID: String)
    case code(PullDestination, CodeOperation)
    case progress(ProgressQuery)
    case ruleVersion
    case setProtocolViewer(PullDestination, enabled: Bool)
    case viewers(PullDestination, preview: Bool)
    case viewer(PullDestination, targetID: String, preview: Bool)
    case rules(PullRead, preview: Bool)
    case override(PullRead, level: PullCriticality?, version: UUID)
    case preview(PullDestination)
    case sources
    case listings
    case open(PullID)
    case openCurrent(PullID)
    case pinned(PullDestination)
    case files(PullPageRequest)
    case patch(PullRead, context: Int)
    case syntax(SyntaxRequest)
    case image(PullRead, side: PullSide)
    case document(PullRead, side: PullSide)
    case documentAsset(PullRead, side: PullSide, assetID: String)
}

/// A plan opened through a PR keeps its original checkout binding even while
/// offline. Retiring and re-registering the same directory starts a new binding.
public struct PullAssociation: Codable, Hashable, Sendable {
    public let id: PullID
    public let registration: UUID
    public let comparison: String
    public let binding: UUID
    public let series: String
    public let checksum: String?
    public let revision: String?

    public init(
        id: PullID,
        registration: UUID,
        comparison: String,
        binding: UUID,
        series: String,
        checksum: String?,
        revision: String?,
    ) {
        self.id = id
        self.registration = registration
        self.comparison = comparison
        self.binding = binding
        self.series = series
        self.checksum = checksum
        self.revision = revision
    }
}

public struct PullRuleResult: Codable, Hashable, Sendable {
    public let classification: PullClassification
    public let tree: String
    public let version: UUID
    public let override: PullCriticality?
    public let suspended: String?

    public init(
        classification: PullClassification,
        tree: String,
        version: UUID,
        override: PullCriticality?,
        suspended: String?,
    ) {
        self.classification = classification
        self.tree = tree
        self.version = version
        self.override = override
        self.suspended = suspended
    }
}

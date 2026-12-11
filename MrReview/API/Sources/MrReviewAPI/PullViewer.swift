import Foundation

public enum PullViewerKind: String, Codable, Hashable, Sendable {
    case file
    case folder
}

public struct PullViewerIndex: Codable, Hashable, Sendable {
    public var protocolOverride: Bool = false
    public let targets: [PullViewerTarget]
    public let warnings: [String]

    public init(
        targets: [PullViewerTarget],
        warnings: [String],
    ) {
        self.targets = targets
        self.warnings = warnings
    }
}

public struct PullViewerTarget: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public let viewer: String
    public let kind: PullViewerKind
    public let path: String
    public let rule: String
    public let fileIDs: [String]

    public init(
        id: String,
        viewer: String,
        kind: PullViewerKind,
        path: String,
        rule: String,
        fileIDs: [String],
    ) {
        self.id = id
        self.viewer = viewer
        self.kind = kind
        self.path = path
        self.rule = rule
        self.fileIDs = fileIDs
    }
}

public struct PullViewerManifest: Codable, Hashable, Sendable {
    public let format: Int
    public let viewer: String
    public let comparison: String
    public let target: PullViewerTarget
    public let title: String
    public let summary: String
    public let old: PullProtocolSnapshot?
    public let new: PullProtocolSnapshot?
    public let changes: [PullViewerChange]
    public let sources: [PullViewerSource]
    public var warnings: [String]
    public var evidence: [ProtocolEvidence]

    public init(
        format: Int,
        viewer: String,
        comparison: String,
        target: PullViewerTarget,
        title: String,
        summary: String,
        old: PullProtocolSnapshot?,
        new: PullProtocolSnapshot?,
        changes: [PullViewerChange],
        sources: [PullViewerSource],
        warnings: [String],
        evidence: [ProtocolEvidence] = [],
    ) {
        self.format = format
        self.viewer = viewer
        self.comparison = comparison
        self.target = target
        self.title = title
        self.summary = summary
        self.old = old
        self.new = new
        self.changes = changes
        self.sources = sources
        self.warnings = warnings
        self.evidence = evidence
    }
}

public struct PullProtocolSnapshot: Codable, Hashable, Sendable {
    public let revision: String
    public let inputs: [PullViewerInput]
    public let nodes: [PullProtocolNode]
    public let cases: [PullProtocolCase]

    public init(
        revision: String,
        inputs: [PullViewerInput],
        nodes: [PullProtocolNode],
        cases: [PullProtocolCase],
    ) {
        self.revision = revision
        self.inputs = inputs
        self.nodes = nodes
        self.cases = cases
    }
}

public struct PullViewerInput: Codable, Hashable, Sendable {
    public let path: String
    public let digest: String
    public let role: String
    public let sourceID: String

    public init(
        path: String,
        digest: String,
        role: String,
        sourceID: String,
    ) {
        self.path = path
        self.digest = digest
        self.role = role
        self.sourceID = sourceID
    }
}

public struct PullProtocolNode: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public let name: String
    public let kind: String
    public let bodyDigest: String
    public let detail: String
    public let sourceID: String
    public let reads: [String]
    public let writes: [String]

    public init(
        id: String,
        name: String,
        kind: String,
        detail: String,
        bodyDigest: String,
        sourceID: String,
        reads: [String],
        writes: [String],
    ) {
        self.id = id
        self.name = name
        self.kind = kind
        self.detail = detail
        self.bodyDigest = bodyDigest
        self.sourceID = sourceID
        self.reads = reads
        self.writes = writes
    }
}

public struct PullProtocolCase: Codable, Hashable, Sendable {
    public let name: String
    public let expectation: String
    public let settings: String
    public let sourceID: String?

    public init(
        name: String,
        expectation: String,
        settings: String,
        sourceID: String?,
    ) {
        self.name = name
        self.expectation = expectation
        self.settings = settings
        self.sourceID = sourceID
    }
}

public struct PullViewerChange: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public let label: String
    public let status: String
    public let oldID: String?
    public let newID: String?

    public init(
        id: String,
        label: String,
        status: String,
        oldID: String?,
        newID: String?,
    ) {
        self.id = id
        self.label = label
        self.status = status
        self.oldID = oldID
        self.newID = newID
    }
}

public struct PullViewerSource: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public let side: PullSide
    public let revision: String
    public let path: String
    public let lines: ClosedRange<Int>?
    public let fileID: String?
    public let text: String

    public init(
        id: String,
        side: PullSide,
        revision: String,
        path: String,
        lines: ClosedRange<Int>?,
        fileID: String?,
        text: String,
    ) {
        self.id = id
        self.side = side
        self.revision = revision
        self.path = path
        self.lines = lines
        self.fileID = fileID
        self.text = text
    }
}

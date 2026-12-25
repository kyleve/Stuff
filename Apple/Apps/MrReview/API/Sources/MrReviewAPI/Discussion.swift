import Foundation

public enum DiscussionActor: Codable, Hashable, Sendable {
    case owner(String)
    case agent(String)
}

public enum DiscussionHandler: String, Codable, Sendable {
    case batch
    case immediate
}

public enum GuidanceKind: String, Codable, Sendable {
    case hint
    case preference
    case requirement
}

public enum GuidanceScope: Codable, Hashable, Sendable {
    case series
    case page(String)
    case target
}

public enum DiscussionAction: Codable, Hashable, Sendable {
    case post(
        anchor: DiscussionAnchor,
        body: String,
        handler: DiscussionHandler,
        draftID: String,
        versionID: String,
        threadID: String? = nil,
        openingID: String? = nil,
    )
    case reply(
        threadID: String,
        requestID: String,
        assignmentID: String,
        openingID: String,
        body: String,
    )
    case transfer(
        threadID: String,
        requestID: String,
        assignmentID: String,
        openingID: String,
        handler: DiscussionHandler,
    )
    case cancel(recordID: String, expected: String, requestID: String)
    case startEdit(recordID: String, requestID: String, assignmentID: String)
    case reconcile(recordID: String, expected: String, reason: String)
    case resolve(threadID: String, expected: String)
    case reopen(threadID: String, expected: String)
    case reattach(recordID: String, expected: String, anchor: DiscussionAnchor)
    case guide(
        anchor: DiscussionAnchor?,
        body: String,
        kind: GuidanceKind,
        scope: GuidanceScope,
        source: String? = nil,
        promotedFrom: String? = nil,
        noteID: String? = nil,
        expected: String? = nil,
        reason: String? = nil,
    )
    case adopt(noteID: String, expected: String, reason: String)
    case decline(noteID: String, expected: String, reason: String)
    case withdraw(noteID: String, expected: String, reason: String, replacementID: String? = nil)
    case queueEdit(noteID: String, expected: String)
    case evidence(noteID: String, expected: String, body: String, requestID: String? = nil)
}

extension DiscussionAction {
    /// Only conversation messages cite the version read and can become guidance.
    /// A reason or evidence may contain prose without being a message.
    public var isMessage: Bool {
        switch self {
            case .post, .reply: true
            case .guide, .transfer, .cancel, .startEdit, .reconcile, .resolve, .reopen, .reattach,
                 .adopt, .decline, .withdraw, .queueEdit, .evidence: false
        }
    }

    public var recordID: String? {
        switch self {
            case let .post(_, _, _, _, _, id, _), let .guide(_, _, _, _, _, _, id, _, _): id
            case let .reply(id, _, _, _, _), let .transfer(id, _, _, _, _), let .cancel(id, _, _),
                 let .startEdit(id, _, _), let .reconcile(id, _, _), let .resolve(id, _),
                 let .reopen(
                     id,
                     _,
                 ),
                 let .reattach(id, _, _), let .adopt(id, _, _), let .decline(id, _, _),
                 let .withdraw(id, _, _, _), let .queueEdit(id, _), let .evidence(id, _, _, _): id
        }
    }

    public var text: String? {
        switch self {
            case let .post(_, text, _, _, _, _, _), let .reply(_, _, _, _, text),
                 let .guide(_, text, _, _, _, _, _, _, _), let .evidence(_, _, text, _),
                 let .reconcile(_, _, text), let .adopt(_, _, text), let .decline(_, _, text),
                 let .withdraw(_, _, text, _): text
            case .transfer, .cancel, .startEdit, .resolve, .reopen, .reattach, .queueEdit: nil
        }
    }

    /// A follow-up post keeps the original thread's context, even when its draft
    /// carried an anchor. Only a new opening or an explicit reattachment moves it.
    public var target: DiscussionAnchor? {
        switch self {
            case let .post(anchor, _, _, _, _, nil, _), let .reattach(_, _, anchor): anchor
            case let .guide(anchor, _, _, _, _, _, _, _, _): anchor
            case .post(_, _, _, _, _, .some, _), .reply, .transfer, .cancel, .startEdit, .reconcile,
                 .resolve, .reopen, .adopt, .decline, .withdraw, .queueEdit, .evidence: nil
        }
    }
}

public enum DiscussionError: Error, LocalizedError, Sendable {
    case conflict(String)
    case invalid(String)
    case forbidden(String)
    case damaged(String)

    public var errorDescription: String? {
        switch self {
            case let .conflict(message), let .invalid(message), let .forbidden(message),
                 let .damaged(message): message
        }
    }
}

public struct SourceSpan: Codable, Hashable, Sendable {
    public let start: Int
    public let end: Int

    public init(
        start: Int,
        end: Int,
    ) {
        self.start = start
        self.end = end
    }
}

public struct DiscussionAnchor: Codable, Hashable, Sendable {
    public let page: String
    public let blockID: String
    public let digest: String
    public let revision: String?
    public let quote: String?
    public let spans: [SourceSpan]
    public let assetDigest: String?

    public init(
        page: String,
        blockID: String,
        digest: String,
        revision: String? = nil,
        quote: String? = nil,
        spans: [SourceSpan] = [],
        assetDigest: String? = nil,
    ) {
        self.page = page
        self.blockID = blockID
        self.digest = digest
        self.revision = revision
        self.quote = quote
        self.spans = spans
        self.assetDigest = assetDigest
    }
}

/// The side the author actually read. A follow-up can discuss another revision
/// while its conversation remains attached to the original passage.
public struct DiscussionVersion: Codable, Hashable, Sendable {
    public let revision: String?
    public let digest: String

    public init(revision: String? = nil, digest: String) {
        self.revision = revision
        self.digest = digest
    }
}

public struct DiscussionMutation: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public let authorizingDigest: String?
    /// Private consent binding. Never copy the agent selection into Git events.
    public let association: PullAssociation?
    public let agentID: String?
    public let viewed: DiscussionVersion?
    public let action: DiscussionAction

    public init(
        id: String = UUID().uuidString.lowercased(),
        action: DiscussionAction,
        viewed: DiscussionVersion? = nil,
        authorizingDigest: String? = nil,
        agentID: String? = nil,
        association: PullAssociation? = nil,
    ) {
        self.id = id
        self.authorizingDigest = authorizingDigest
        self.association = association
        self.agentID = agentID
        self.viewed = viewed
        self.action = action
    }
}

public struct DiscussionReceipt: Codable, Hashable, Sendable {
    public let recordID: String
    public let eventID: String
    public let replayed: Bool

    public init(
        recordID: String,
        eventID: String,
        replayed: Bool = false,
    ) {
        self.recordID = recordID
        self.eventID = eventID
        self.replayed = replayed
    }
}

public struct DiscussionContext: Codable, Hashable, Sendable {
    public let anchor: DiscussionAnchor
    public let excerpt: String
    public let kind: BlockKind
    public let caption: String?
    public let blockDigest: String
    public let heading: String?
    public let before: String?
    public let after: String?
    public let asset: ReviewAsset?

    public init(
        anchor: DiscussionAnchor,
        excerpt: String,
        blockDigest: String,
        kind: BlockKind = .paragraph,
        caption: String? = nil,
        heading: String? = nil,
        before: String? = nil,
        after: String? = nil,
        asset: ReviewAsset? = nil,
    ) {
        self.anchor = anchor
        self.excerpt = excerpt
        self.kind = kind
        self.caption = caption
        self.blockDigest = blockDigest
        self.heading = heading
        self.before = before
        self.after = after
        self.asset = asset
    }
}

public struct DiscussionEvent: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public let actor: DiscussionActor
    public let timestamp: String
    public let authorizingDigest: String?
    public let viewed: DiscussionVersion?
    public let action: DiscussionAction
    public let context: DiscussionContext?
    public let follows: String?

    public init(
        id: String,
        actor: DiscussionActor,
        timestamp: String,
        action: DiscussionAction,
        viewed: DiscussionVersion? = nil,
        authorizingDigest: String? = nil,
        context: DiscussionContext? = nil,
        follows: String? = nil,
    ) {
        self.id = id
        self.actor = actor
        self.timestamp = timestamp
        self.authorizingDigest = authorizingDigest
        self.viewed = viewed
        self.action = action
        self.context = context
        self.follows = follows
    }
}

public struct DiscussionRequest: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public let assignmentID: String
    public let openingID: String
    public let handler: DiscussionHandler
    public let started: Bool

    public init(
        id: String,
        assignmentID: String,
        openingID: String,
        handler: DiscussionHandler,
        started: Bool = false,
    ) {
        self.id = id
        self.assignmentID = assignmentID
        self.openingID = openingID
        self.handler = handler
        self.started = started
    }
}

public struct ReviewThread: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public let events: [DiscussionEvent]
    public let anchor: DiscussionAnchor
    public let placement: DiscussionAnchor?
    public let openingID: String
    public let resolved: Bool
    public let pending: [DiscussionRequest]
    public let editsNeedReview: Bool
    public var latest: String {
        events.last?.id ?? id
    }

    public init(
        id: String,
        events: [DiscussionEvent],
        anchor: DiscussionAnchor,
        placement: DiscussionAnchor? = nil,
        openingID: String,
        resolved: Bool = false,
        pending: [DiscussionRequest] = [],
        editsNeedReview: Bool = false,
    ) {
        self.id = id
        self.events = events
        self.anchor = anchor
        self.placement = placement
        self.openingID = openingID
        self.resolved = resolved
        self.pending = pending
        self.editsNeedReview = editsNeedReview
    }
}

public struct GuidanceNote: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public let events: [DiscussionEvent]
    public let anchor: DiscussionAnchor?
    public let placement: DiscussionAnchor?
    public let effective: DiscussionEvent?
    public let proposal: DiscussionEvent?
    public let pending: [DiscussionRequest]
    public let editsNeedReview: Bool
    public var latest: String {
        events.last?.id ?? id
    }

    public init(
        id: String,
        events: [DiscussionEvent],
        anchor: DiscussionAnchor? = nil,
        placement: DiscussionAnchor? = nil,
        effective: DiscussionEvent? = nil,
        proposal: DiscussionEvent? = nil,
        pending: [DiscussionRequest] = [],
        editsNeedReview: Bool = false,
    ) {
        self.id = id
        self.events = events
        self.anchor = anchor
        self.placement = placement
        self.effective = effective
        self.proposal = proposal
        self.pending = pending
        self.editsNeedReview = editsNeedReview
    }
}

/// Capture order within one mini and review store. Only compare snapshots
/// of the same discussion. Neither a wall clock nor a content version.
public struct DiscussionOrder: Codable, Hashable, Sendable, Comparable {
    public static let header = "X-Mr-Review-Discussion-Order"

    public var headerValue: String {
        "\(launch).\(sequence)"
    }

    public init?(headerValue: String) {
        let values = headerValue.split(separator: ".", omittingEmptySubsequences: false)
        guard values.count == 2, let launch = UInt64(values[0]), let sequence = UInt64(values[1])
        else { return nil }
        self.init(launch: launch, sequence: sequence)
    }

    public let launch: UInt64
    public let sequence: UInt64

    public init(launch: UInt64, sequence: UInt64) {
        self.launch = launch
        self.sequence = sequence
    }

    public static func < (lhs: Self, rhs: Self) -> Bool {
        (lhs.launch, lhs.sequence) < (rhs.launch, rhs.sequence)
    }
}

public struct ReviewDiscussion: Codable, Hashable, Sendable {
    public var captureOrder: DiscussionOrder?
    public static let responseByteLimit = 24 * 1024 * 1024

    public let threads: [ReviewThread]
    public let guidance: [GuidanceNote]
    public let earlierGuidance: [GuidanceNote]?
    public let issues: [String]
    public let digest: String
    public let unreferencedEvidence: [String]
    public let guidanceDigest: String

    public init(
        threads: [ReviewThread] = [],
        guidance: [GuidanceNote] = [],
        earlierGuidance: [GuidanceNote]? = nil,
        issues: [String] = [],
        digest: String = "",
        unreferencedEvidence: [String] = [],
        guidanceDigest: String = "",
    ) {
        self.threads = threads
        self.guidance = guidance
        self.earlierGuidance = earlierGuidance
        self.issues = issues
        self.digest = digest
        self.unreferencedEvidence = unreferencedEvidence
        self.guidanceDigest = guidanceDigest
    }
}

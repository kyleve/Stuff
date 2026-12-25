import Foundation
import HTTPTypes
import Hummingbird
import MrReviewAPI
@testable import MrReviewCore
@testable import MrReviewServiceCore
import Testing

struct WorldRoute: Hashable {
    let method: HTTPRequest.Method
    let path: String

    init(_ method: HTTPRequest.Method, _ path: String) {
        self.method = method
        self.path = RouterPath(path).description
    }

    func matches(_ request: URLRequest) -> Bool {
        guard request.httpMethod == method.rawValue, let url = request.url else { return false }
        let actual = url.path.split(separator: "/")
        let template = path.split(separator: "/")
        return actual.count == template.count && zip(actual, template).allSatisfy {
            $1.hasPrefix("{") || $1 == $0
        }
    }
}

/// One row per distinct action. The test argument selects the fixture. Each
/// fixture must observe both the refusal and the authorized exchange for every
/// row it owns. A refusal-only fixture is listed separately below.
enum WorldAction: CaseIterable, Sendable {
    case pair
    case generation
    case storageReport
    case replacement
    case eventsHTTP
    case versions
    case scan
    case indexed
    case content
    case revision
    case history
    case asset
    case evidence
    case answers
    case retryAnswer
    case batch
    case clearance
    case discussion
    case drafts
    case saveDraft
    case removeDraft
    case post
    case followUp
    case ask
    case agentReply
    case toBatch
    case toImmediate
    case cancel
    case startEdit
    case reconcile
    case resolve
    case reopen
    case reattach
    case guide
    case adopt
    case decline
    case withdraw
    case queueEdit
    case agentEvidence
    case inbox
    case longInbox
    case snooze
    case unsnooze
    case copied
    case opened
    case verifyAlert
    case progressVersion
    case planProgress
    case pullProgress
    case mark
    case skip
    case reset
    case acknowledge
    case undo
    case visit
    case bookmark
    case compare
    case progressOptions
    case progressViewer
    case progressImage
    case sources
    case listings
    case open
    case current
    case pinned
    case validate
    case files
    case patch
    case document
    case documentAsset
    case image
    case patchSyntax
    case progressSyntax
    case snippet
    case ruleVersion
    case rules
    case proposedRules
    case preview
    case setOverride
    case clearOverride
    case enableViewer
    case disableViewer
    case viewers
    case proposedViewers
    case viewer
    case proposedViewer
    case threads
    case saveCode
    case saveReply
    case discardCode
    case askCode
    case previewCode
    case submit
    case reconcileCode
    case confirmDiscard
    case resolveCode
    case reopenCode

    enum Fixture: CaseIterable, Sendable {
        case access
        case discussion
        case progress
        case comparison
        case agent
        case delivery
        case discard
    }

    /// Reads can update the service's index, caches and device observation.
    /// Only the listed operations may change owner work or send feedback.
    enum Effect {
        case read
        case pairing
        case privateState
        case checkout
        case github
        case agent
    }

    struct Contract {
        let test: Fixture
        let requirements: [Int]
        let route: WorldRoute
        let result: String
        let effect: Effect

        init(
            _ test: Fixture,
            _ requirements: [Int],
            _ route: WorldRoute,
            _ result: String,
            _ effect: Effect,
        ) {
            self.test = test
            self.requirements = requirements
            self.route = route
            self.result = result
            self.effect = effect
        }
    }

    var contract: Contract {
        let plan = "/api/reviews/:id"
        let pull = "/api/pulls/:owner/:repo/:number"
        let comparisons = "/api/comparisons"
        let command = WorldRoute(.post, "/api/pulls")
        let mutation = WorldRoute(.post, plan + "/discussion")
        return switch self {
            case .pair: .init(.access, [9, 10], .init(.post, "/api/pair"), "One grant", .pairing)
            case .storageReport:
                .init(
                    .access,
                    [10],
                    .init(.post, "/api/storage-report"),
                    "Last approved storage report for this grant",
                    .privateState,
                )
            case .generation, .replacement:
                .init(
                    .access,
                    [10, 29],
                    .init(.post, "/api/generation"),
                    "Current generation",
                    .pairing,
                )
            case .eventsHTTP:
                .init(.access, [28], .init(.get, "/api/events"), "Reject without upgrade", .read)
            case .versions: .init(
                    .access,
                    [28, 39],
                    .init(.get, "/api/changes"),
                    "Version vector",
                    .read,
                )
            case .scan, .indexed: .init(
                    .access,
                    [2, 28],
                    .init(.get, "/api/sync"),
                    "Inventory and cursor",
                    .read,
                )
            case .content, .revision: .init(
                    .access,
                    [1, 3, 4, 11, 12, 21],
                    .init(.get, plan),
                    "Exact digest",
                    .read,
                )
            case .history: .init(
                    .access,
                    [3, 4],
                    .init(.get, plan + "/history"),
                    "Named revisions",
                    .read,
                )
            case .asset: .init(
                    .access,
                    [1, 3],
                    .init(.get, plan + "/assets/:asset"),
                    "Pinned image bytes",
                    .read,
                )
            case .evidence: .init(
                    .access,
                    [5],
                    .init(.get, plan + "/discussion/evidence/:digest"),
                    "Referenced image",
                    .read,
                )
            case .answers: .init(
                    .discussion,
                    [19],
                    .init(.get, plan + "/answers"),
                    "Agent and jobs",
                    .read,
                )
            case .retryAnswer: .init(
                    .agent,
                    [19],
                    .init(.post, plan + "/answers"),
                    "Retry exact assignment",
                    .agent,
                )
            case .batch: .init(
                    .discussion,
                    [7, 19],
                    .init(.post, plan + "/batch"),
                    "Selected request IDs",
                    .read,
                )
            case .clearance: .init(
                    .discussion,
                    [8, 36],
                    .init(.get, plan + "/clearance"),
                    "Current sign-off status",
                    .read,
                )
            case .discussion: .init(
                    .discussion,
                    [5, 35],
                    .init(.get, plan + "/discussion"),
                    "Ordered thread and notes",
                    .read,
                )
            case .drafts: .init(
                    .discussion,
                    [30],
                    .init(.get, plan + "/drafts"),
                    "Private tips",
                    .read,
                )
            case .saveDraft, .removeDraft:
                .init(
                    .discussion,
                    [29, 30],
                    .init(.post, plan + "/drafts"),
                    "Updated private tips",
                    .privateState,
                )
            case .post, .followUp: .init(
                    .discussion,
                    [5, 6, 29],
                    mutation,
                    "One post receipt",
                    .checkout,
                )
            case .ask, .toImmediate: .init(.agent, [19], mutation, "Authorized assignment", .agent)
            case .agentReply, .startEdit, .agentEvidence:
                .init(.discussion, [7, 19, 35], mutation, "Reject agent action by owner", .read)
            case .toBatch: .init(.agent, [19], mutation, "Return to batch", .checkout)
            case .cancel, .reconcile:
                .init(.discussion, [7, 19], mutation, "Updated pending requests", .checkout)
            case .resolve, .reopen, .reattach:
                .init(.discussion, [5, 8], mutation, "Updated opening or placement", .checkout)
            case .guide, .adopt, .decline, .withdraw, .queueEdit:
                .init(.discussion, [35, 36], mutation, "Updated note or assignment", .checkout)
            case .inbox: .init(.discussion, [27], .init(.get, "/api/inbox"), "Home rows", .read)
            case .longInbox: .init(
                    .discussion,
                    [27, 28],
                    command,
                    "Reject expired cursor via POST",
                    .read,
                )
            case .snooze, .unsnooze, .copied: .init(
                    .discussion,
                    [27],
                    command,
                    "Updated Home reason",
                    .privateState,
                )
            case .opened: .init(.comparison, [27], command, "Retire new PR badge", .privateState)
            case .verifyAlert: .init(.discussion, [27], command, "Revalidated row", .read)
            case .progressVersion: .init(
                    .progress,
                    [26],
                    .init(.get, "/api/progress/version"),
                    "Ledger version",
                    .read,
                )
            case .planProgress: .init(
                    .progress,
                    [26, 30],
                    .init(.get, "/api/progress"),
                    "Page decisions",
                    .read,
                )
            case .pullProgress: .init(
                    .comparison,
                    [26, 30],
                    .init(.get, "/api/progress"),
                    "File decisions",
                    .read,
                )
            case .mark, .skip, .reset, .acknowledge, .undo, .visit:
                .init(.progress, [26], command, "Receipt for exact target", .privateState)
            case .bookmark: .init(.progress, [30], command, "Latest device location", .privateState)
            case .compare: .init(.progress, [26], command, "Changes since mark", .read)
            case .progressOptions, .progressViewer: .init(
                    .comparison,
                    [26, 31],
                    command,
                    "Saved viewer inputs",
                    .read,
                )
            case .progressImage: .init(.progress, [26], command, "Selected image side", .read)
            case .sources: .init(
                    .comparison,
                    [13],
                    .init(.get, "/api/repositories"),
                    "Enabled repositories",
                    .read,
                )
            case .listings: .init(
                    .comparison,
                    [13, 22, 28],
                    .init(.get, "/api/pulls"),
                    "Open PRs by registration",
                    .read,
                )
            case .open: .init(
                    .comparison,
                    [13, 39],
                    .init(.get, pull),
                    "First comparison page",
                    .read,
                )
            case .current: .init(
                    .comparison,
                    [12, 13],
                    .init(.get, pull + "/current"),
                    "Latest observed head",
                    .read,
                )
            case .pinned: .init(
                    .comparison,
                    [13, 18],
                    .init(.get, comparisons),
                    "Exact pinned head",
                    .read,
                )
            case .validate: .init(.comparison, [14], command, "Check plan binding", .read)
            case .files: .init(
                    .comparison,
                    [13],
                    .init(.get, comparisons + "/files"),
                    "Ordered manifest page",
                    .read,
                )
            case .patch: .init(
                    .comparison,
                    [13, 16],
                    .init(.get, comparisons + "/patch"),
                    "Source coordinates",
                    .read,
                )
            case .document: .init(
                    .comparison,
                    [14],
                    .init(.get, comparisons + "/document"),
                    "Markdown at head",
                    .read,
                )
            case .documentAsset: .init(
                    .comparison,
                    [14],
                    .init(.get, comparisons + "/document-asset"),
                    "Embedded figure",
                    .read,
                )
            case .image: .init(
                    .comparison,
                    [13],
                    .init(.get, comparisons + "/image"),
                    "Compared image bytes",
                    .read,
                )
            case .patchSyntax, .snippet: .init(.comparison, [13, 39], command, "Syntax runs", .read)
            case .progressSyntax: .init(.progress, [26], command, "Comparison syntax", .read)
            case .ruleVersion: .init(
                    .comparison,
                    [25],
                    .init(.get, "/api/rules/version"),
                    "Settings version",
                    .read,
                )
            case .rules, .proposedRules:
                .init(
                    .comparison,
                    [15, 16, 25, 38],
                    .init(.get, comparisons + "/rules"),
                    "Effective file settings",
                    .read,
                )
            case .preview: .init(.comparison, [25, 38], command, "Proposed settings", .read)
            case .setOverride, .clearOverride: .init(
                    .comparison,
                    [25],
                    command,
                    "New file choice",
                    .privateState,
                )
            case .enableViewer, .disableViewer: .init(
                    .comparison,
                    [31],
                    command,
                    "Temporary viewer choice",
                    .privateState,
                )
            case .viewers, .proposedViewers:
                .init(
                    .comparison,
                    [31],
                    .init(.get, comparisons + "/viewers"),
                    "Eligible targets",
                    .read,
                )
            case .viewer, .proposedViewer:
                .init(
                    .comparison,
                    [31, 32],
                    .init(.get, comparisons + "/viewer"),
                    "Pinned manifest",
                    .read,
                )
            case .threads: .init(
                    .comparison,
                    [17],
                    .init(.get, comparisons + "/threads"),
                    "GitHub and private workspace",
                    .read,
                )
            case .saveCode, .saveReply, .discardCode:
                .init(.comparison, [17, 18, 30], command, "Private draft versions", .privateState)
            case .askCode: .init(.comparison, [20], command, "Authorized private question", .agent)
            case .previewCode: .init(.delivery, [17], command, "Exact selection", .privateState)
            case .submit, .resolveCode, .reopenCode: .init(
                    .delivery,
                    [17],
                    command,
                    "Journal selected action",
                    .github,
                )
            case .reconcileCode: .init(
                    .delivery,
                    [17],
                    command,
                    "Inspect existing delivery",
                    .privateState,
                )
            case .confirmDiscard: .init(
                    .discard,
                    [17],
                    command,
                    "Verify remote discard",
                    .privateState,
                )
        }
    }
}

extension WorldAction {
    /// Derive the observed action from the bytes the listener actually got.
    /// Keep switches exhaustive even for requests with no successful fixture.
    static func observed(_ action: DiscussionAction) -> Self {
        switch action {
            case .post(_, _, .batch, _, _, nil, _): .post
            case .post(_, _, .batch, _, _, .some, _): .followUp
            case .post(_, _, .immediate, _, _, _, _): .ask
            case .reply: .agentReply
            case .transfer(_, _, _, _, .batch): .toBatch
            case .transfer(_, _, _, _, .immediate): .toImmediate
            case .cancel: .cancel
            case .startEdit: .startEdit
            case .reconcile: .reconcile
            case .resolve: .resolve
            case .reopen: .reopen
            case .reattach: .reattach
            case .guide: .guide
            case .adopt: .adopt
            case .decline: .decline
            case .withdraw: .withdraw
            case .queueEdit: .queueEdit
            case .evidence: .agentEvidence
        }
    }

    static func observed(_ query: PullQuery) -> Self {
        switch query {
            case .verifyAlert: .verifyAlert
            case let .inbox(request):
                switch request {
                    case let .read(after): (after?.utf8.count ?? 0) > 4096 ? .longInbox : .inbox
                    case .copied: .copied
                    case .opened: .opened
                    case let .save(change): change.due == nil ? .unsnooze : .snooze
                }
            case .validate: .validate
            case let .code(_, operation):
                switch operation {
                    case .read: .threads
                    case let .save(draft): draft.threadID == nil ? .saveCode : .saveReply
                    case .discard: .discardCode
                    case .ask: .askCode
                    case .preview: .previewCode
                    case .submit: .submit
                    case .reconcile: .reconcileCode
                    case .confirmDiscard: .confirmDiscard
                    case .thread(_, _, true): .resolveCode
                    case .thread(_, _, false): .reopenCode
                }
            case let .progress(request):
                switch request {
                    case .version: .progressVersion
                    case .read(.plan): .planProgress
                    case .read(.pull): .pullProgress
                    case .compare: .compare
                    case .viewerOptions: .progressOptions
                    case .viewer: .progressViewer
                    case .image: .progressImage
                    case let .write(write):
                        switch write.action {
                            case .review: .mark
                            case .skip: .skip
                            case .reset: .reset
                            case .acknowledge: .acknowledge
                            case .undo: .undo
                            case .opened: .visit
                            case .bookmark: .bookmark
                        }
                }
            case .ruleVersion: .ruleVersion
            case let .setProtocolViewer(_, enabled): enabled ? .enableViewer : .disableViewer
            case let .viewers(_, preview): preview ? .proposedViewers : .viewers
            case let .viewer(_, _, preview): preview ? .proposedViewer : .viewer
            case let .rules(_, preview): preview ? .proposedRules : .rules
            case .override(_, nil, _): .clearOverride
            case .override(_, .some, _): .setOverride
            case .preview: .preview
            case .sources: .sources
            case .listings: .listings
            case .open: .open
            case .openCurrent: .current
            case .pinned: .pinned
            case .files: .files
            case .patch: .patch
            case .syntax(.patch): .patchSyntax
            case .syntax(.progress): .progressSyntax
            case .syntax(.snippet): .snippet
            case .image: .image
            case .document: .document
            case .documentAsset: .documentAsset
        }
    }

    func verify(_ request: URLRequest) throws {
        let route = contract.route
        try #require(route.matches(request), "Unexpected route for \(self)")
        let url = try #require(request.url)
        let components = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false))
        let fields = components.queryItems ?? []
        let observed: Self
        if route.method == .post {
            let bytes = try #require(request.httpBody)
            let decoder = JSONDecoder()
            switch url.lastPathComponent {
                case "pulls": observed = try Self.observed(decoder.decode(
                        PullQuery.self,
                        from: bytes,
                    ))
                case "discussion": observed = try Self.observed(decoder.decode(
                        DiscussionMutation.self,
                        from: bytes,
                    ).action)
                case "drafts":
                    switch try decoder.decode(ReviewDraftChange.self, from: bytes) {
                        case .save: observed = .saveDraft
                        case .remove: observed = .removeDraft
                    }
                case "storage-report":
                    try #require(decoder.decode(ClientStorageReport.self, from: bytes).isValid)
                    observed = .storageReport
                case "generation":
                    let request = try decoder.decode(ReviewGenerationRequest.self, from: bytes)
                    observed = request.replacement == nil ? .generation : .replacement
                case "pair": observed = .pair
                case "answers": observed = .retryAnswer
                case "batch": observed = .batch
                default: throw ReviewClientError.invalidResponse
            }
        } else if let query = ReadResource.parse(
            path: Array(url.pathComponents.dropFirst(2)),
            query: fields,
        ) {
            observed = Self.observed(query)
        } else if route.path == "/api/sync" {
            observed = fields.contains(URLQueryItem(name: "refresh", value: "0")) ? .indexed : .scan
        } else if route.path == "/api/reviews/{id}" {
            observed = fields.contains(where: { $0.name == "revision" }) ? .revision : .content
        } else {
            let matching = Self.allCases.filter { $0.contract.route == route }
            try #require(matching.count == 1)
            observed = try #require(matching.first)
        }
        try #require(observed == self)
    }
}

import Foundation
import MrReviewAPI

func requireMessage(_ value: String) throws {
    guard !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
          value.utf8.count <= 64 * 1024,
          !value.unicodeScalars
              .contains(where: { $0.value < 32 && ![9, 10, 13].contains($0.value) })
    else {
        throw DiscussionError
            .invalid("Provide nonempty text up to 64 KiB without control characters.")
    }
}

extension DiscussionActor {
    var isOwner: Bool {
        if case .owner = self {
            return true
        }
        return false
    }

    var name: String {
        switch self {
            case let .owner(name), let .agent(name): name
        }
    }
}

extension DiscussionAction {
    var recordID: String? {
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

    var text: String? {
        switch self {
            case let .post(_, text, _, _, _, _, _), let .reply(_, _, _, _, text),
                 let .guide(_, text, _, _, _, _, _, _, _), let .evidence(_, _, text, _),
                 let .reconcile(_, _, text), let .adopt(_, _, text), let .decline(_, _, text),
                 let .withdraw(_, _, text, _): text
            case .transfer, .cancel, .startEdit, .resolve, .reopen, .reattach, .queueEdit: nil
        }
    }

    var target: DiscussionAnchor? {
        switch self {
            case let .post(anchor, _, _, _, _, nil, _), let .reattach(_, _, anchor): anchor
            case let .guide(anchor, _, _, _, _, _, _, _, _): anchor
            default: nil
        }
    }
}

/// Both the writer and the independent export validator replay this state machine.
/// IDs for openings, assignments and requests are the events that created them.
struct DiscussionRecord {
    let id: String
    let isNote: Bool
    private(set) var events: [DiscussionEvent] = []
    private(set) var context: DiscussionContext?
    private var opening: String?
    private var resolved = false
    private var effective: DiscussionEvent?
    private var proposal: DiscussionEvent?
    private var ownerDecision = false
    private var pending: [DiscussionRequest] = []
    private var interrupted = false

    init(id: String, isNote: Bool) {
        self.id = id
        self.isNote = isNote
    }

    var path: String {
        "review/\(isNote ? "guidance" : "threads")/\(id).md"
    }

    func thread(in content: ReviewContent, revision: String?) -> ReviewThread? {
        guard let opening, let context else { return nil }
        return .init(
            id: id,
            events: events,
            anchor: context.anchor,
            placement: context.placed(in: content, revision: revision),
            openingID: opening,
            resolved: resolved,
            pending: pending,
            editsNeedReview: interrupted,
        )
    }

    func note(in content: ReviewContent, revision: String?) -> GuidanceNote? {
        guard isNote else { return nil }
        return .init(
            id: id,
            events: events,
            anchor: context?.anchor,
            placement: context?.placed(in: content, revision: revision),
            effective: effective,
            proposal: proposal,
            pending: pending,
            editsNeedReview: interrupted,
        )
    }

    private func requireLatest(_ expected: String?) throws {
        guard events.last?.id == expected else {
            throw DiscussionError
                .conflict("This record changed. Review its latest entry before deciding.")
        }
    }

    private func request(
        _ id: String,
        assignment: String? = nil,
        openingID: String? = nil,
    ) throws -> Int {
        guard let index = pending.firstIndex(where: { $0.id == id }),
              assignment == nil || assignment == pending[index].assignmentID,
              openingID == nil || openingID == pending[index].openingID
        else { throw DiscussionError.conflict("That request is no longer assigned here.") }
        return index
    }

    private mutating func cancelAll() {
        interrupted = interrupted || pending.contains(where: \.started)
        pending.removeAll()
    }

    mutating func append(_ event: DiscussionEvent, handler: DiscussionHandler) throws {
        let owner = event.actor.isOwner
        func require(_ allowed: Bool) throws {
            guard allowed
            else { throw DiscussionError.forbidden("This actor cannot perform that action.") }
        }
        guard RevisionEntry.validID(event.id), !events.isEmpty || id == event.id,
              event.action.recordID == id || event.action.recordID == nil,
              event.context?.anchor == (event.follows == nil ? event.action.target : nil)
        else { throw DiscussionError.invalid("Invalid event, record or target.") }
        try RevisionEntry.validateLabel(event.actor.name)
        try event.context?.verify()
        if let text = event.action.text {
            try requireMessage(text)
        }
        if !owner, handler == .immediate {
            guard case .reply = event.action
            else { throw DiscussionError.forbidden("Immediate agents can only answer.") }
        }
        switch event.action {
            case let .post(anchor, _, destination, draft, version, thread, period):
                try require(owner && !isNote)
                guard RevisionEntry.validID(draft), RevisionEntry.validID(version),
                      draft != version,
                      !resolved
                else {
                    throw DiscussionError
                        .conflict("Check the draft IDs and reopen a resolved thread first.")
                }
                if events.isEmpty {
                    guard thread == nil, period == nil, event.follows == nil else {
                        throw DiscussionError
                            .invalid("An initial post cannot identify an earlier opening.")
                    }
                    context = event.context
                    opening = event.id
                } else {
                    if let follows = event.follows {
                        guard let prior = events.lastIndex(where: { $0.id == follows }),
                              !events[prior...]
                                  .contains(where: {
                                      if case .reattach = $0.action {
                                          true
                                      } else {
                                          false
                                      }
                                  })
                        else {
                            throw DiscussionError
                                .conflict("The destination changed since the previous send.")
                        }
                    }
                    guard try discussionJSON(context?.anchor) == discussionJSON(anchor),
                          let opening,
                          (thread == id && period == opening) ||
                          (event.follows != nil && thread == nil && opening == id)
                    else {
                        throw DiscussionError
                            .conflict("The discussion moved or reopened. Confirm the destination.")
                    }
                }
                pending.append(.init(
                    id: event.id,
                    assignmentID: event.id,
                    openingID: opening ?? event.id,
                    handler: destination,
                ))
            case let .reply(_, requestID, assignment, period, _):
                try require(!owner && !isNote)
                let index = try request(requestID, assignment: assignment, openingID: period)
                try require(pending[index].handler == handler)
                pending.remove(at: index)
            case let .transfer(_, requestID, assignment, period, destination):
                try require(owner && !isNote)
                let index = try request(requestID, assignment: assignment, openingID: period)
                guard pending[index].handler != destination
                else { throw DiscussionError.conflict("Already assigned.") }
                interrupted = interrupted || pending[index].started
                pending[index] = .init(
                    id: requestID,
                    assignmentID: event.id,
                    openingID: period,
                    handler: destination,
                )
            case let .cancel(_, expected, requestID):
                try require(owner)
                try requireLatest(expected)
                let removed = try pending.remove(at: request(requestID))
                interrupted = interrupted || removed.started
            case let .startEdit(_, requestID, assignment):
                try require(!owner && handler == .batch)
                let index = try request(requestID, assignment: assignment)
                let current = pending[index]
                guard current.handler == .batch, !current.started, !interrupted else {
                    throw DiscussionError
                        .conflict("Review earlier edits and the active assignment before editing.")
                }
                pending[index] = .init(
                    id: requestID,
                    assignmentID: assignment,
                    openingID: current.openingID,
                    handler: .batch,
                    started: true,
                )
            case let .reconcile(_, expected, _):
                try require(owner)
                try requireLatest(expected)
                guard interrupted
                else { throw DiscussionError.conflict("There are no interrupted edits.") }
                interrupted = false
            case let .resolve(_, expected):
                try require(owner && !isNote)
                try requireLatest(expected)
                guard !resolved else { throw DiscussionError.conflict("Already resolved.") }
                cancelAll()
                resolved = true
            case let .reopen(_, expected):
                try require(owner && !isNote)
                try requireLatest(expected)
                guard resolved else { throw DiscussionError.conflict("Already open.") }
                resolved = false
                opening = event.id
            case let .reattach(_, expected, _):
                try require(owner)
                try requireLatest(expected)
                context = event.context
            case let .guide(_, _, kind, scope, source, _, noteID, expected, reason):
                try require(isNote)
                try requireLatest(expected)
                guard events.isEmpty == (noteID == nil), events.isEmpty || reason != nil else {
                    throw DiscussionError.invalid("Identify the note and explain a revision.")
                }
                if let source {
                    try requireMessage(source)
                }
                if let reason {
                    try requireMessage(reason)
                }
                switch scope {
                    case .series: break
                    case let .page(path): _ = try FileTree.components(path)
                    case .target:
                        guard event.context != nil
                        else { throw DiscussionError.invalid("Choose a target for this scope.")
                        }
                }
                // A citation is evidence for review. It cannot grant an agent authority
                // to invent a requirement, replace an owner's decision or edit a peer.
                if owner ||
                    (!ownerDecision && kind != .requirement &&
                        (effective == nil || effective?.actor == event.actor))
                {
                    cancelAll()
                    effective = event
                    proposal = nil
                    context = event.context
                    ownerDecision = owner
                } else {
                    proposal = event
                    if effective == nil {
                        context = event.context
                    }
                }
            case let .adopt(_, expected, _), let .decline(_, expected, _):
                try require(owner && isNote)
                try requireLatest(expected)
                guard let candidate = proposal
                else { throw DiscussionError.conflict("No pending proposal.") }
                if case .adopt = event.action {
                    cancelAll()
                    // With no effective note the owner moved the proposal itself.
                    // When both exist, the move belongs to the effective note only.
                    if effective != nil {
                        context = candidate.context
                    }
                    effective = candidate
                    ownerDecision = true
                }
                proposal = nil
            case let .withdraw(_, expected, _, _):
                try require(owner && isNote)
                try requireLatest(expected)
                guard effective != nil || proposal != nil
                else { throw DiscussionError.conflict("Already inactive.") }
                cancelAll()
                effective = nil
                proposal = nil
                ownerDecision = true
            case let .queueEdit(_, expected):
                try require(owner && isNote)
                try requireLatest(expected)
                guard let effective,
                      pending.isEmpty
                else { throw DiscussionError.conflict("Choose an active, unqueued note.") }
                pending.append(.init(
                    id: event.id,
                    assignmentID: event.id,
                    openingID: effective.id,
                    handler: .batch,
                ))
            case let .evidence(_, expected, _, requestID):
                try require(!owner && isNote)
                try requireLatest(expected)
                if let requestID {
                    try pending.remove(at: request(requestID))
                }
        }
        events.append(event)
    }
}

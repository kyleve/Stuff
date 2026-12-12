import MrReviewAPI
import MrReviewCore
import SwiftUI

extension ReviewNavigation {
    var association: PullAssociation? {
        request?.target.association ?? draftAssociation
    }

    func retireInbox(plans: Set<String>, registrations: Set<UUID>) {
        settings = false
        message = nil
        // Access loss invalidates Home's projection globally. A window reading
        // a different source can keep its scroll, editor and navigation stack.
        if let removed = path.firstIndex(where: { push in
            switch push {
                case let .plan(plan), let .link(.plan(plan), _):
                    !InboxTarget.passage(plan).permitted(registrations, plans: plans)
                case let .link(.pull(_, pinned), _):
                    pinned.map { !registrations.contains($0.registration) } ?? false
                case .pull: false
            }
        }) {
            path.removeSubrange(removed...)
        }
        guard fromInbox else { return }
        switch selection {
            case let .plan(id):
                if plans.contains(id),
                   association.map({ registrations.contains($0.registration) }) ?? true
                {
                    return
                }
            case .pull:
                if let registration = inboxRegistration ?? pinned?.registration,
                   registrations.contains(registration)
                {
                    return
                }
            case nil: break
        }
        selection = nil
        clearInboxRoute()
        request = nil
        pinned = nil
        resumeOnOpen = nil
        path = []
        column = .sidebar
        opening = UUID()
    }

    func clearInboxRoute() {
        inboxRowID = nil
        checkCurrentLink = false
        fromInbox = false
        openOutbox = false
        inboxPlan = nil
        draftAssociation = nil
        inboxCode = nil
        inboxRegistration = nil
    }

    func showOutbox(_ id: String, association: PullAssociation?) {
        selection = .plan(id)
        clearInboxRoute()
        request = nil
        resumeOnOpen = nil
        draftAssociation = association
        openOutbox = true
        fromInbox = true
        path = []
        opening = UUID()
        column = .detail
    }

    func open(_ target: InboxTarget, session: ReviewSession) {
        guard session.paired, target.permitted(
            session.pullRegistrations ?? [],
            plans: Set(session.reviews.map(\.id)),
        ) else {
            message = "This review is no longer available. Refresh the inbox."
            return
        }
        // Validate the saved version before changing selection. A draft can
        // originate in a registered PR even when opened from standalone Home.
        var draftOrigin: PullAssociation?
        if case let .draft(id, draftID, version, _) = target {
            guard let draft = session.outbox(id).drafts
                .first(where: { $0.draftID == draftID && $0.versionID == version }),
                let form = try? JSONDecoder().decode(DiscussionDraft.self, from: draft.payload)
            else {
                message = "That draft version is unavailable. Check the saved text in Connection."
                return
            }
            draftOrigin = form.association
        }
        clearInboxRoute()
        request = nil
        pinned = nil
        resumeOnOpen = nil
        switch target {
            case let .passage(value): open(value.url); fromInbox = true; return
            case let .bookmark(bookmark): open(bookmark.location.url); fromInbox = true; return
            case let .plan(id):
                selection = .plan(id)
                resumeOnOpen = UUID()
            case let .draft(id, _, _, _), let .batch(id):
                selection = .plan(id)
                draftAssociation = draftOrigin
                inboxPlan = target
            case let .pull(id, registration):
                selection = .pull(id)
                inboxRegistration = registration
                resumeOnOpen = UUID()
            case let .code(code):
                selection = .pull(code.id)
                inboxRegistration = code.registration
                pinned = code.anchor?.destination
                inboxCode = code
        }
        fromInbox = true
        opening = UUID()
        path = []
        column = .detail
        pasting = false
        settings = false
    }
}

extension DiscussionReader {
    func openInbox(_ target: InboxTarget) {
        switch target {
            case .batch: browse(.batch)
            case let .draft(_, id, version, _):
                guard let draft = outbox.drafts
                    .first(where: { $0.draftID == id && $0.versionID == version }),
                    let form = try? JSONDecoder().decode(
                        DiscussionDraft.self,
                        from: draft.payload,
                    ),
                    form.association == association
                else {
                    browse(.drafts)
                    error = InboxRouteError.missing
                    return
                }
                resume(draft)
            default: break
        }
    }
}

enum InboxRouteError: LocalizedError {
    case missing
    var errorDescription: String? {
        "This exact item is no longer available. Refresh the review and check its saved discussion."
    }
}

extension PullReader {
    func revealInbox(_ target: InboxCodeTarget) {
        guard let code else { return }
        func missing() {
            code.open()
            code.operationIssue = InboxRouteError.missing.errorDescription
        }
        guard target.registration == review.repository.registration,
              target.id == review.metadata.summary.id else { return missing() }
        if let version = target.draft {
            guard let draft = code.drafts.first(where: { $0.version == version }),
                  draft.anchor == target.anchor else { return missing() }
            if code.held.contains(version) {
                code.deliveryFocus = code.state?.submissions
                    .first(where: {
                        $0.holdsDrafts && $0.preview.drafts
                            .contains(where: { $0.version == version })
                    })?.id
                code.open()
            } else {
                code.edit(draft.anchor, thread: draft.threadID, saved: draft)
            }
        } else if let question = target.question {
            guard code.state?.questions.contains(where: { $0.id == question }) == true
            else { return missing() }
            code.open(.exchange(question))
        } else if let id = target.submission {
            guard code.state?.submissions.contains(where: { $0.id == id }) == true
            else { return missing() }
            code.deliveryFocus = id
            code.open()
        } else if let id = target.action {
            guard code.state?.actions.contains(where: { $0.id == id }) == true
            else { return missing() }
            code.deliveryFocus = id
            code.open()
        } else if let id = target.threadID {
            guard let thread = code.feedback?.threads.first(where: { $0.id == id }),
                  target.messageID
                      .map({ message in thread.messages.contains { $0.id == message } }) ?? true
            else { return missing() }
            if let anchor = code.anchor(for: thread) {
                go(anchor.destination)
            }
            code.messageFocus = target.messageID
            code.open(.thread(id))
        } else if let url = target.url,
                  code.feedback?.pending.contains(where: { $0.summary.url == url }) == true
        {
            code.pendingFocus = url
            code.open()
        } else {
            missing()
        }
    }
}

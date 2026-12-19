import MrReviewAPI
import MrReviewCore
import SwiftUI

extension EnvironmentValues {
    @Entry var reviewActive = true
    @Entry var revealReview: (@MainActor () -> Void)?
    @Entry var reviewShelf: ReviewShelf?
}

/// One shelf per window. The order changes only on open and close so swiping
/// up and then down always takes the reviewer back to the same place.
@MainActor @Observable
final class ReviewShelf {
    private(set) var active = ReviewNavigation()
    private var branches: [ReviewNavigation] = []

    var open: [ReviewNavigation] {
        if branches.isEmpty {
            return active.selection == nil ? [] : [active]
        }
        return branches
    }

    func choose(_ id: UUID) {
        guard let branch = open.first(where: { $0.id == id }) else { return }
        active = branch
        active.resume()
    }

    /// A stack member has its own card just like a PR selected from Home.
    /// Returning from an existing card must leave its editor and position intact.
    func openMember(_ id: PullID, from source: ReviewNavigation, registration: UUID) {
        guard source === active, source.registration == registration,
              case let .pull(current) = source.selection, current != id,
              current.repository.lowercased() == id.repository.lowercased() else { return }
        let member = ReviewNavigation()
        member.selection = .pull(id)
        member.inboxRegistration = registration
        member.visit(.review)
        show(member, exact: false)
        active.stackReturn = .init(source: source.id, page: active.topID)
    }

    /// An unrelated link needs its own card. Otherwise retiring the source
    /// unmounts the linked review too, including any text being edited there.
    func follow(_ url: URL) {
        guard active.selection != nil else { active.open(url); return }
        let candidate = ReviewNavigation()
        candidate.open(url)
        if let message = candidate.message {
            active.message = message
            return
        }
        candidate.returnTo = active.id
        show(candidate, exact: true)
    }

    /// Back only refers to a card still open in this window. Never recreate
    /// a closed or revoked review from its original URL.
    private func origin(of navigation: ReviewNavigation) -> ReviewNavigation? {
        if let visit = navigation.stackReturn, visit.page == navigation.topID,
           let previous = open.first(where: { $0.id == visit.source })
        {
            return previous
        }
        let id: UUID? = switch navigation.path.last {
            case let .target(destination, _): destination.returnTo
            case .plan: nil
            case nil: navigation.returnTo
        }
        guard let id, id != navigation.id else { return nil }
        return open.first { $0.id == id }
    }

    func hasReturnLink(_ navigation: ReviewNavigation) -> Bool {
        origin(of: navigation) != nil
    }

    func back(from navigation: ReviewNavigation, pageID: UUID) {
        guard navigation === active, navigation.topID == pageID else { return }
        let previous = origin(of: navigation)
        if let previous, let visit = navigation.stackReturn, visit.page == pageID,
           previous.id == visit.source
        {
            navigation.stackReturn = nil
            active = previous
            previous.resume()
        } else if navigation.path.isEmpty {
            guard let previous, navigation.canCloseReview() else { return }
            branches.removeAll { $0 === navigation }
            active = previous
            previous.resume()
        } else if navigation.backOneReview(), let previous {
            active = previous
            previous.resume()
        }
    }

    func close() {
        guard active.canCloseReview() else { return }
        let wasHome = active.focus == .library
        var remaining = open
        guard let index = remaining.firstIndex(where: { $0 === active }) else { return }
        remaining.remove(at: index)
        branches = remaining
        if remaining.isEmpty {
            active = ReviewNavigation()
        } else {
            active = remaining[min(index, remaining.count - 1)]
            if wasHome {
                active.visit(.library)
            } else {
                active.resume()
            }
        }
    }

    func reset() {
        branches = []
        active = ReviewNavigation()
    }

    func retire(plans: Set<String>, registrations: Set<UUID>) {
        let previous = open
        for branch in previous.isEmpty ? [active] : previous {
            branch.retireInbox(plans: plans, registrations: registrations)
        }
        branches = previous.filter { $0.permitted(plans, registrations) }
        if !branches.contains(where: { $0 === active }) {
            active = branches.first ?? ReviewNavigation()
            active.visit(.library)
        }
    }

    func open(
        _ target: InboxTarget,
        session: ReviewSession,
        row: InboxEntry.ID? = nil,
        listed: Bool = false,
    ) {
        let candidate = ReviewNavigation()
        candidate.open(target, session: session)
        if let message = candidate.message {
            active.message = message
            return
        }
        candidate.inboxRowID = row
        if listed {
            candidate.resumeOnOpen = nil
        }
        switch target {
            case .plan, .pull: show(candidate, exact: false)
            default: show(candidate, exact: true)
        }
    }

    func outbox(_ id: String, association: PullAssociation?) {
        let candidate = ReviewNavigation()
        candidate.showOutbox(id, association: association)
        show(candidate, exact: true)
    }

    func resolved(_ branch: ReviewNavigation, id: PullID, registration: UUID) {
        guard branch.selection == .pull(id), branch.registration == nil else { return }
        branch.inboxRegistration = registration
        // A bare URL may still be loading when Home opens the registered
        // review. Merge only the as-yet unused card once its source is known.
        guard branch.path.isEmpty, !branch.columns.inspecting, !branch.columns.hasPendingEdits,
              let existing = open.first(where: {
                  $0 !== branch && $0.matches(branch) && $0.canPushTarget
              })
        else { return }
        branches.removeAll { $0 === branch }
        if active === branch {
            active = existing
            if branch.focus == .library {
                existing.visit(.library)
            } else {
                // Keep the original URL's current-comparison check and let
                // Back return to any editor already open on the other card.
                let destination = ReviewNavigation()
                destination.open(.pull(id, nil))
                destination.inboxRegistration = registration
                destination.returnTo = branch.returnTo
                show(destination, exact: true)
            }
        }
    }

    func show(_ candidate: ReviewNavigation, exact: Bool) {
        guard candidate.selection != nil else { return }
        // A notification can replace an open sheet. Avoid leaving it on top
        // of the requested thread or bringing it back on the next switch.
        active.pasting = false
        active.settings = nil
        active.preview = nil
        var available = open
        if let existing = available.first(where: {
            $0.matches(candidate) && (!exact || $0.canPushTarget)
        }) {
            active = existing
            existing.inboxRowID = candidate.inboxRowID
            if exact {
                // Keep the original editor underneath a notification or a
                // selected reply. Back can then restore that exact editor.
                existing.location.reader?.beforePush()
                existing.path.append(.target(candidate))
                existing.visit(.review)
            } else {
                existing.resume()
            }
        } else {
            available.append(candidate)
            branches = available
            active = candidate
        }
    }
}

extension ReviewNavigation: Hashable {
    @discardableResult func backOneReview() -> Bool {
        guard !columns.revealPendingEdit(), !path.isEmpty else { return false }
        // A refreshed toolbar can point at the right path before its reader
        // replaces the outgoing panel. Don't pop the editor in that gap.
        guard !columns.hasPendingEdits(on: topID) else { return false }
        path.removeLast()
        return true
    }

    func canCloseReview() -> Bool {
        guard columns.hasPendingEdits else { return true }
        if !columns.revealPendingEdit() {
            visit(.review)
            message = "Go back to the earlier review and save or discard your edits before closing."
        }
        return false
    }

    nonisolated static func == (lhs: ReviewNavigation, rhs: ReviewNavigation) -> Bool {
        lhs === rhs
    }

    nonisolated func hash(into hasher: inout Hasher) {
        hasher.combine(ObjectIdentifier(self))
    }

    var registration: UUID? {
        inboxRegistration ?? pinned?.registration ?? association?.registration
    }

    /// A registered plan in a PR can lose access independently. Anything
    /// pushed above it would disappear when we pop that plan.
    fileprivate var canPushTarget: Bool {
        path.allSatisfy { destination in
            switch destination {
                case .plan: false
                case .target: true
            }
        }
    }

    func matches(_ other: ReviewNavigation) -> Bool {
        guard registration == other.registration,
              association == other.association else { return false }
        switch (selection, other.selection) {
            case let (.pull(lhs), .pull(rhs)):
                return lhs.number == rhs.number && lhs.repository.lowercased() == rhs.repository
                    .lowercased()
            default: return selection == other.selection
        }
    }

    func permitted(_ plans: Set<String>, _ registrations: Set<UUID>) -> Bool {
        if let registration, !registrations.contains(registration) {
            return false
        }
        switch selection {
            case let .plan(id): return plans.contains(id)
            case .pull: return registration != nil
            case nil: return false
        }
    }

    func choice(in index: ReviewListIndex?) -> PaneChoice? {
        switch selection {
            case let .plan(plan):
                let title = index?[.plan(plan)]?.original ?? "Plan"
                return PaneChoice(id: id, title: title, label: "Plan")
            case let .pull(pull):
                let number = "#\(pull.number)"
                let info = registration.flatMap { index?[.pull(pull, $0)] }
                let title = info.map { "\($0.source) · \($0.original)" } ?? "Pull request \(number)"
                return PaneChoice(id: id, title: title, label: number)
            case nil: return nil
        }
    }
}

import MrReviewAPI
import MrReviewCore
import SwiftUI

/// Keep parsing at the edge. The URL can name a destination but cannot
/// configure a service or perform a review action.
enum ReviewLink: Hashable {
    case plan(ReviewDestination)
    case pull(PullID, PullDestination?)

    init?(_ url: URL) {
        if let plan = ReviewDestination(url: url) {
            self = .plan(plan)
        } else if let target = PullDestination(url: url) {
            self = .pull(target.id, target)
        } else if let id = PullID(url: url) {
            self = .pull(id, nil)
        } else {
            return nil
        }
    }

    var selection: LibrarySelection {
        switch self {
            case let .plan(plan): .plan(plan.reviewID)
            case let .pull(id, _): .pull(id)
        }
    }

    /// Only a resolved comparison or draft digest can match an open reader.
    /// The link may omit detail, such as a thread or a file within a PR.
    func matches(_ visible: ReviewLink) -> Bool {
        switch (self, visible) {
            case let (.plan(wanted), .plan(here)):
                wanted.reviewID == here.reviewID && wanted.association == here.association
                    && (wanted.revision != nil || wanted.digest != nil)
                    && wanted.revision == here.revision && wanted.digest == here.digest
                    && wanted.from == here.from && wanted.pageID == here.pageID
                    && (wanted.section == nil || wanted.section == here.section)
                    && (wanted.thread == nil || wanted.thread == here.thread)
                    && (wanted.note == nil || wanted.note == here.note)
            case let (.pull(_, wanted?), .pull(_, here?)):
                wanted.id.number == here.id.number
                    && wanted.id.repository.lowercased() == here.id.repository.lowercased()
                    && wanted.registration == here.registration
                    && wanted.comparison == here.comparison
                    && (wanted.viewer == nil || wanted.viewer == here.viewer)
                    && (wanted.fileID == nil || wanted.fileID == here.fileID)
                    && (wanted.side == nil || wanted.side == here.side)
                    && (wanted.lines == nil || wanted.lines == here.lines)
                    && (wanted.threadID == nil || wanted.threadID == here.threadID)
            default: false
        }
    }

    @MainActor func authorized(in session: ReviewSession) -> Bool {
        guard session.paired else { return false }
        switch self {
            case let .plan(plan):
                guard session.reviews.contains(where: { $0.id == plan.reviewID && !$0.paused })
                else { return false }
                return plan.association
                    .map { session.pullRegistrations?.contains($0.registration) == true } ?? true
            case let .pull(_, pin):
                return pin
                    .map { session.pullRegistrations?.contains($0.registration) == true } ?? false
        }
    }

    @MainActor func verified(in session: ReviewSession) async throws -> ReviewLink {
        // An enabled repository may now designate a different plan checkout.
        // Apply the same binding check as opening a new RegisteredPlan.
        if case let .plan(plan) = self, let association = plan.association {
            try await session.validate(association, reviewID: plan.reviewID)
        }
        switch self {
            case let .pull(id, nil):
                let pin = try await session.currentComparison(id)
                return .pull(pin.id, pin)
            case let .plan(plan) where plan.revision == nil && plan.digest == nil:
                await session.refresh()
                guard case .current = session.connection,
                      let summary = session.reviews.first(where: { $0.id == plan.reviewID }),
                      summary.issue == nil else { throw ReviewClientError.unavailable }
                return .plan(.init(
                    reviewID: plan.reviewID,
                    pageID: plan.pageID,
                    section: plan.section,
                    digest: summary.digest,
                    from: plan.from,
                    thread: plan.thread,
                    note: plan.note,
                    association: plan.association,
                ))
            case .plan, .pull: return self
        }
    }
}

extension ReviewNavigation {
    /// In-app navigation and phone links push above the current review.
    /// Back then restores the original reader, including its pinned inputs.
    func follow(_ url: URL) {
        guard let link = ReviewLink(url) else {
            message = "Check the plan, pull request, version or discussion link."
            return
        }
        guard selection != nil else { open(link); return }
        location.reader?.beforePush()
        path.append(.link(link, UUID()))
        column = .detail
        pasting = false
        settings = false
    }

    func open(_ link: ReviewLink) {
        selection = link.selection
        clearInboxRoute()
        resumeOnOpen = nil
        request = nil
        pinned = nil
        switch link {
            case let .plan(plan): request = Request(target: plan)
            case let .pull(_, pin):
                pinned = pin
                checkCurrentLink = pin == nil
        }
        opening = UUID()
        path = []
        column = .detail
        pasting = false
        settings = false
    }
}

extension PullReader {
    var readingDestination: PullDestination {
        let file = top.flatMap { indices[$0.file] == nil ? nil : $0.reviewFile }
        if let file, let top, top.blockID != nil, let line = top.line, readsDocument(file) {
            return destination(file, side: top.side, lines: line ... line)
        }
        // A fold inherits the first omitted row's ID. Sharing that ID as a
        // visible line would activate a window that still hides the passage.
        let visible = currentRow?.omitted == 0 && file.map { !isHidden($0) } == true
        var side = visible ? top?.side : nil
        var lines = visible ? top?.line.map { $0 ... $0 } : nil
        // A split row's ID can belong to the deletion while the selected
        // range belongs to the addition. Match the selected side only while
        // the requested range is still at the reading position.
        if visible, let target, target.fileID == file, let range = target.lines,
           currentRow?.intersects(target.side, range.lowerBound ... range.lowerBound) == true,
           warning == nil
        {
            side = target.side
            lines = range
        }
        return destination(file, side: side, lines: lines)
    }

    var windowLink: ReviewLink {
        if let browser = viewers, browser.presented != nil, !browser.preview,
           let selected = browser.selection
        {
            return .pull(review.metadata.summary.id, destination(viewer: selected))
        }
        // A bookmark can remember the paragraph line. An explicit source link
        // still needs a window that actually displays that change.
        var here = top?.blockID == nil ? readingDestination : destination(topFile)
        var thread: String?
        if let code, code.presented {
            let current: String? = switch code.path.last {
                case let .thread(id): id
                case let .editor(id): code.editors[id]?.thread
                case .question, .exchange, .preview, nil: nil
            }
            if let current,
               let visible = code.feedback?.threads.first(where: { $0.id == current })
            {
                thread = current
                // Opening a marker inline need not scroll its line to the top.
                // A visible reply and its source can still satisfy the exact link.
                if let anchor = code.anchor(for: visible), shows(anchor) {
                    here = anchor.destination
                }
            }
        }
        // A closed file is still a useful bookmark, but focusing this window
        // for a file link would leave the requested content folded away.
        if let file = here.fileID, isHidden(file) || hidesArchive(file) {
            here = destination()
        }
        let id = review.metadata.summary.id
        return .pull(id, .init(
            id: id,
            registration: review.repository.registration,
            comparison: review.diff.id,
            fileID: here.fileID,
            side: here.side,
            lines: here.lines,
            threadID: thread,
        ))
    }
}

extension DisplayedReview {
    func windowLink(_ discussion: DiscussionReader) -> ReviewLink {
        var thread: String?
        var note: String?
        if discussion.presented {
            let visible: DiscussionItem? = if let composer = discussion.composer {
                if case let .comment(reply?) = composer.form.purpose {
                    .thread(reply.threadID)
                } else {
                    nil
                }
            } else {
                discussion.selected
            }
            let versions = [discussion.discussion, discussion.earlier].compactMap(\.self)
            switch visible {
                case let .thread(id):
                    if versions.contains(where: { $0.threads.contains { $0.id == id } }) {
                        thread = id
                    }
                case let .note(id):
                    if versions.contains(where: { $0.guidance.contains { $0.id == id } }) {
                        note = id
                    }
                case nil: break
            }
        }
        return .plan(.init(
            reviewID: discussion.reviewID,
            pageID: pageID,
            section: section,
            digest: revision == nil ? reader.content.digest : nil,
            revision: revision?.id,
            from: showingChanges ? earlier?.id : nil,
            thread: thread,
            note: note,
            association: discussion.association,
        ))
    }
}

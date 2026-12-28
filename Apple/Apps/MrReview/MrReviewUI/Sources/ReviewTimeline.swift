import MrReviewAPI
import MrReviewCore
import SwiftUI

/// The live draft follows the ordered archive. A fork has no implicit draft
/// base until reconciliation identifies one tip. Either sibling can still
/// be chosen explicitly, and a reconciliation uses its recorded parent.
struct ReviewTimeline {
    var revisions: [ReviewRevision] = []
    var incomplete = false

    func index(_ revision: String?) -> Int? {
        guard let revision else { return revisions.count }
        return revisions.firstIndex { $0.id == revision }
    }

    var tips: [ReviewRevision] {
        let parents = Set(revisions.flatMap(\.parents))
        return revisions.filter { !parents.contains($0.id) }
    }

    var forked: Bool {
        tips.count > 1
    }

    func siblings(of item: ReviewRevision) -> [ReviewRevision] {
        let parents = Set(item.parents)
        return revisions.filter { other in
            guard other.id != item.id else { return false }
            return parents.isEmpty ? other.parents.isEmpty : !parents
                .isDisjoint(with: other.parents)
        }
    }

    func neighbor(of revision: String?, direction: Int) -> Int? {
        guard !incomplete, let current = index(revision) else { return nil }
        if !forked {
            let candidate = current + direction
            return (0 ... revisions.count).contains(candidate) ? candidate : nil
        }
        // While branches are unordered only an unambiguous graph edge is a
        // valid step. The draft has no parent until a tip has been chosen.
        guard let revision else { return nil }
        let choices = direction < 0 ? revisions[current].parents : revisions
            .filter { $0.parents.contains(revision) }.map(\.id)
        guard choices.count == 1 else { return nil }
        return index(choices[0])
    }

    func stepTitle(from current: ReviewRevision?, to index: Int?, fallback: String) -> String {
        guard let current, let index, revisions.indices.contains(index),
              siblings(of: current).contains(where: { $0.id == revisions[index].id })
        else { return fallback }
        return "\(fallback) · Sibling \(revisions[index].title)"
    }

    func bases(for revision: String?) -> [ReviewRevision] {
        guard let revision else { return revisions }
        guard index(revision) != nil else { return [] }
        // The service emits parents before children, even for an unresolved
        // fork. Exclude descendants, but permit either direction between
        // independent branches before and after reconciliation.
        var descendants: Set<String> = [revision]
        for item in revisions where !descendants.isDisjoint(with: item.parents) {
            descendants.insert(item.id)
        }
        return revisions.filter { !descendants.contains($0.id) }
    }

    func preferredBase(for revision: String?) -> String? {
        guard let revision else {
            guard !incomplete else { return nil }
            return tips.count == 1 ? tips[0].id : nil
        }
        guard let item = revisions.first(where: { $0.id == revision }) else { return nil }
        return item.base ?? (item.parents.count == 1 ? item.parents.first : nil)
    }

    func resolve(_ revision: String?) throws -> ReviewRevision? {
        guard let revision else { return nil }
        guard let result = revisions.first(where: { $0.id == revision })
        else { throw ReviewClientError.unavailable }
        return result
    }

    func comparison(_ base: String?, before revision: String?) throws -> ReviewRevision? {
        guard let base else { return nil }
        guard let item = bases(for: revision).first(where: { $0.id == base })
        else { throw ReviewClientError.unavailable }
        return item
    }
}

@MainActor @Observable
final class DisplayedReview {
    let reader: ReaderState
    let revision: ReviewRevision?
    var title: String {
        revision?.title ?? "Latest draft"
    }

    var earlier: ReviewRevision?
    var before: ReviewContent?
    var showingChanges = false
    var comparison = ReviewComparisonState()
    var comparisonPage: String
    var comparisonStart: String?

    init(reader: ReaderState, revision: ReviewRevision?) {
        self.reader = reader
        self.revision = revision
        comparisonPage = reader.page.id
    }

    var navigationID: UUID {
        showingChanges ? comparison.navigationID : reader.navigationID
    }

    var pageID: String {
        showingChanges ? comparisonPage : reader.page.id
    }

    var section: String? {
        if showingChanges {
            return comparison.section
        }
        guard let top = reader.top,
              let index = reader.page.blocks.firstIndex(where: { $0.id == top }) else { return nil }
        return reader.page.blocks[...index].last(where: { $0.anchor != nil })?.anchor
    }

    func link(_ reviewID: String, association: PullAssociation? = nil) -> URL {
        ReviewDestination(
            reviewID: reviewID,
            pageID: pageID,
            section: section,
            digest: revision == nil ? reader.content.digest : nil,
            revision: revision?.id,
            from: showingChanges ? earlier?.id : nil,
            association: association,
        ).url
    }
}

@MainActor @Observable
final class ReviewDetailModel {
    struct Selection {
        let revision: String?
        let base: String?
        var link: ReviewDestination?
        var refreshDraft = false
        let nonce = UUID()
    }

    var timeline = ReviewTimeline()
    var displayed: DisplayedReview?
    var received: ReviewNavigation.Request?
    var draftAtSelection: String?
    private var openError: (any Error)?
    private var historyError: (any Error)?

    var problem: String? {
        guard let openError else { return nil }
        return ReviewSession.isOffline(openError)
            ? "Reconnect to open the requested version."
            : "Couldn’t open the requested version. " + explanation(openError)
    }

    var historyOffline: Bool {
        historyError.map(ReviewSession.isOffline) ?? false
    }

    var historyProblem: String? {
        guard let historyError else { return nil }
        if historyOffline {
            return "Version history isn’t saved on this device."
        }
        return "History unavailable. " + explanation(historyError)
    }

    var versionsOpen = false
    var requested: Selection?
    var loading = false
    private var requestID = UUID()
    private var handled: UUID?
    private(set) var retryID = UUID()

    var pending: Selection? {
        requested?.nonce == handled ? nil : requested
    }

    func retryOfflineHistory() {
        // Restore the version picker after reconnecting without reopening
        // a requested version the reviewer left pending.
        guard historyOffline, pending == nil else { return }
        retry()
    }

    func retry() {
        // A history retry must leave the current page and comparison pinned.
        // Only a failed navigation should try to install a different display.
        retryID = UUID()
    }

    func choose(_ revision: String?, comparing base: String? = nil, refreshDraft: Bool = false) {
        versionsOpen = false
        openError = nil
        if let displayed, revision == displayed.revision?.id, !refreshDraft,
           base == nil || base == displayed.earlier?.id
        {
            if base == nil, displayed.showingChanges {
                if displayed.reader.content.pages
                    .contains(where: { $0.id == displayed.comparisonPage })
                {
                    if let section = displayed.comparison.section {
                        displayed.reader.open(page: displayed.comparisonPage, section: section)
                    } else {
                        displayed.reader.show(displayed.reader.position, remembering: false)
                    }
                } else {
                    displayed.reader.message = "This page was removed. Showing the previous reading location."
                }
            }
            if base != nil, displayed.comparisonPage != displayed.reader.page.id,
               displayed.reader.content.pages
                   .contains(where: { $0.id == displayed.comparisonPage })
            {
                // The reader moved on while changes were hidden. Follow that
                // page, but preserve an explicitly compared deleted page.
                displayed.comparisonPage = displayed.reader.page.id
                displayed.comparisonStart = displayed.section
                displayed.comparison = ReviewComparisonState()
            }
            displayed.showingChanges = base != nil
            handled = requested?.nonce
            return
        }
        requested = Selection(revision: revision, base: base, refreshDraft: refreshDraft)
    }

    func step(to index: Int) {
        guard (0 ... timeline.revisions.count).contains(index) else { return }
        let id = index == timeline.revisions.count ? nil : timeline.revisions[index].id
        choose(
            id,
            comparing: displayed?.showingChanges == true ? timeline.preferredBase(for: id) : nil,
            refreshDraft: id == nil,
        )
    }

    func toggleChanges() {
        guard let displayed else { return }
        if displayed.showingChanges {
            choose(displayed.revision?.id)
        } else if let base = displayed.earlier?.id ?? timeline
            .preferredBase(for: displayed.revision?.id)
        {
            choose(displayed.revision?.id, comparing: base)
        } else {
            versionsOpen = true
        }
    }

    func refreshHistory(incomplete: Bool, _ load: () async throws -> [ReviewRevision]) async {
        do {
            let revisions = try await load()
            guard !Task.isCancelled else { return }
            timeline = ReviewTimeline(revisions: revisions, incomplete: incomplete)
            historyError = nil
        } catch {
            guard !Task.isCancelled else { return }
            timeline = ReviewTimeline(incomplete: true)
            historyError = error
        }
    }

    func load(
        _ selection: Selection,
        read: (ReviewRevision?, Bool) async throws -> ReviewContent,
    ) async {
        let attempt = UUID()
        requestID = attempt
        loading = true
        defer {
            if requestID == attempt {
                loading = false
            }
        }
        do {
            if let historyError, selection.revision != nil || selection.base != nil {
                throw historyError
            }
            let revision = try timeline.resolve(selection.revision)
            let earlier = try timeline.comparison(selection.base, before: revision?.id)
            let existing = displayed
            let reuse = existing != nil && existing?.revision?.id == revision?.id && !selection
                .refreshDraft && selection.link == nil
            let current: DisplayedReview
            if reuse, let existing {
                current = existing
            } else {
                let content = try await read(
                    revision,
                    selection.base == nil && !selection.refreshDraft,
                )
                guard requestID == attempt, !Task.isCancelled else { return }
                guard let first = content.pages.first
                else { throw ReviewClientError.invalidResponse }
                let reader = ReaderState(content: content, page: first)
                current = DisplayedReview(reader: reader, revision: revision)
                if existing?.reader.focusOnly == true {
                    reader.toggleFocus()
                }
                if let link = selection.link {
                    if let expected = link.digest, expected != content.digest {
                        throw ReviewClientError.changed
                    }
                    if earlier == nil || content.pages.contains(where: { $0.id == link.pageID }) {
                        reader.open(page: link.pageID, section: link.section)
                    }
                } else if let existing {
                    reader.restore(existing.reader)
                }
            }
            if let earlier {
                let before = try await read(earlier, false)
                guard requestID == attempt, !Task.isCancelled else { return }
                let page = selection.link?.pageID ?? existing?.pageID ?? current.reader.page.id
                let section = selection.link?.section ?? existing?.section
                current.earlier = earlier
                current.before = before
                current.comparisonPage = page
                current.comparisonStart = section
                current.comparison = ReviewComparisonState()
                current.comparison.section = section
                current.showingChanges = true
            }
            displayed = current
            handled = selection.nonce
            openError = nil
        } catch {
            guard requestID == attempt, !Task.isCancelled else { return }
            openError = error
        }
    }
}

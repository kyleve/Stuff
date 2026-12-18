import MrReviewAPI
import MrReviewCore
import SwiftUI

@MainActor
protocol DiscussionSession: AnyObject {
    var reviews: [ReviewSummary] { get }
    var connection: ReviewSession.Connection { get }
    var checked: Date? { get }
    func discussion(_ reviewID: String, revision: String?) async throws -> ReviewDiscussion
    func evidence(_ reviewID: String, digest: String) async throws -> Data
    func outbox(_ reviewID: String) -> ReviewOutbox
    func saveDraft(_ draft: ReviewDraft, reviewID: String) async throws
    func discardDraft(_ draft: ReviewDraft, reviewID: String) async throws
    func submit(_ mutation: DiscussionMutation, reviewID: String, draft: ReviewDraft?) async throws
    func retryPending(_ id: String, reviewID: String) async throws
    func discardPending(_ id: String, reviewID: String) async throws
    func answers(_ reviewID: String) async throws -> ImmediateAnswers
    func retry(_ retry: ImmediateRetry, reviewID: String) async throws -> ImmediateAnswers
    func clearance(_ reviewID: String) async throws -> ReviewClearance
    func previewBatch(_ reviewID: String, requestIDs: [String]) async throws -> ReviewBatch
    func copied(_ batch: InboxCopy) async throws
    func refresh() async
}

extension ReviewSession: DiscussionSession {
    func copied(_ batch: InboxCopy) async throws {
        _ = try await inbox(.copied(batch))
    }
}

extension EnvironmentValues {
    @Entry var discussionReader: DiscussionReader?
    @Entry var passageDiscussion: PassageDiscussion?
}

/// One margin per window. Durable drafts and pending operations belong to
/// ReviewSession and remain available after closing the margin or the window.
@MainActor @Observable
final class DiscussionReader {
    enum ListKind: String, CaseIterable, Identifiable {
        case discussions = "Threads"
        case guidance = "Guidance"
        case batch = "Batch"
        case drafts = "Drafts"
        case clearance = "Sign-off and completion"
        var id: Self {
            self
        }
    }

    let session: any DiscussionSession
    let reviewID: String
    let model: ReviewDetailModel
    let association: PullAssociation?
    let activity = ReviewActivity()

    var summary: ReviewSummary? {
        session.reviews.first { $0.id == reviewID }
    }

    var outbox: ReviewOutbox {
        session.outbox(reviewID)
    }

    var display: DisplayedReview? {
        model.displayed
    }

    private(set) var discussionRequest: UUID?
    var presented: Bool {
        get { discussionRequest != nil }
        set { discussionRequest = newValue ? UUID() : nil }
    }

    var list = ListKind.discussions
    var selected: DiscussionItem?
    private var preferredVersion: DiscussionVersion?
    var choices: Set<DiscussionItem>?
    var picking = false
    var composer: DiscussionComposer?
    var unsaved: [DiscussionComposer] = []
    var sending = false
    var error: (any Error)?
    private var lastSubmission: String?
    private var reloadID = UUID()
    private(set) var versionID = UUID()
    var notice: String? {
        guard let id = lastSubmission else { return nil }
        if outbox.receipts[id] != nil {
            return "Saved on Mac mini · See Sign-off and completion for publication status"
        }
        if let issue = outbox
            .problems[id]
        {
            return issue + " Open Drafts to review the pending send."
        }
        if outbox.pending
            .contains(where: { $0.id == id })
        {
            return "On this device · Awaiting a receipt from the Mac mini"
        }
        return nil
    }

    var discussion: ReviewDiscussion?
    var earlier: ReviewDiscussion?
    var index = DiscussionIndex()
    var earlierIndex = DiscussionIndex()
    var loadError: (any Error)?
    var pendingLink: DiscussionItem? {
        didSet { pendingPosition = display?.navigationID }
    }

    private var pendingPosition: UUID?
    private var restore: (() -> Void)?
    var canReturn: Bool {
        restore != nil
    }

    init(
        session: any DiscussionSession,
        reviewID: String,
        model: ReviewDetailModel,
        association: PullAssociation? = nil,
    ) {
        self.association = association
        self.session = session
        self.reviewID = reviewID
        self.model = model
    }

    func reload() async {
        guard let display, summary != nil else { return }
        let attempt = UUID()
        reloadID = attempt
        let revision = display.revision?.id
        let base = display.showingChanges ? display.earlier?.id : nil
        do {
            let value = try await session.discussion(reviewID, revision: revision)
            guard !Task.isCancelled, reloadID == attempt else { return }
            discussion = value
            index = DiscussionIndex(value, digest: display.reader.content.digest)
            earlier = nil
            earlierIndex = DiscussionIndex()
            if let base, let before = display.before {
                let old = try await session.discussion(reviewID, revision: base)
                guard !Task.isCancelled, reloadID == attempt else { return }
                earlier = old
                earlierIndex = DiscussionIndex(old, digest: before.digest)
            }
            loadError = nil
            if let item = pendingLink {
                let unchanged = pendingPosition == display.navigationID
                pendingLink = nil
                if unchanged, !presented, composer == nil {
                    open(item, reveal: true)
                }
            }
        } catch {
            guard !Task.isCancelled, reloadID == attempt else { return }
            loadError = error
        }
    }

    func refresh() {
        Task {
            await session.refresh()
            await reload()
            await refreshActivity()
        }
    }

    func browse(_ kind: ListKind, only: Set<DiscussionItem>? = nil) {
        closeEditor()
        list = kind
        selected = nil
        choices = only
        presented = true
    }

    func open(_ item: DiscussionItem, reveal: Bool, version: DiscussionVersion? = nil) {
        closeEditor()
        preferredVersion = version
        selected = item
        switch item {
            case .thread: list = .discussions
            case .note: list = .guidance
        }
        presented = true
        if reveal {
            showPassage(item)
        }
    }

    func openMarks(_ marks: [DiscussionMark]) {
        if marks.count == 1, let item = marks.first?.id {
            open(item, reveal: false, version: marks.first?.anchor.version)
        } else {
            browse(.discussions, only: Set(marks.map(\.id)))
        }
    }

    func showPassage(_ item: DiscussionItem) {
        guard let display else { return }
        let old = display
            .showingChanges && earlierIndex[item] != nil &&
            (index[item] == nil || preferredVersion == earlierIndex[item]?.version)
        guard let anchor = old ? earlierIndex[item] : index[item],
              let page = (old ? display.before : display.reader.content)?.pages.first(where: {
                  $0.path == anchor.page
              }) else { return }
        if restore == nil {
            let restoreReader = display.reader.returnFromDiscussion()
            let comparison = display.comparison, page = display.comparisonPage,
                start = display.comparisonStart
            restore = { [weak display] in
                restoreReader()
                display?.comparison = comparison
                display?.comparisonPage = page
                display?.comparisonStart = start
            }
        }
        if display.showingChanges, let before = display.before,
           let temporary = display.comparison.revealing(
               anchor.blockID,
               earlier: old,
               in: page.id,
               before: before,
               after: display.reader.content,
           )
        {
            display.comparisonPage = page.id
            display.comparisonStart = nil
            display.comparison = temporary
        } else if !display.showingChanges {
            display.reader.show(Passage(page: page.id, block: anchor.blockID), remembering: false)
        }
    }

    func returnToReading() {
        restore?()
        restore = nil
    }

    func changedVersion() {
        preferredVersion = nil
        versionID = UUID()
        reloadID = UUID()
        pendingLink = nil
        restore = nil
        discussion = nil
        earlier = nil
        loadError = nil
        index = DiscussionIndex()
        earlierIndex = DiscussionIndex()
    }

    func target(pageID: String, block: ReviewBlock, earlierSide: Bool) -> DiscussionTarget? {
        guard let display, let content = earlierSide ? display.before : display.reader.content,
              let page = content.pages.first(where: { $0.id == pageID }) else { return nil }
        return DiscussionTarget(
            content: content,
            revision: earlierSide ? display.earlier?.id : display.revision?.id,
            page: page,
            block: block,
        )
    }

    func viewedVersion(for thread: ReviewThread) -> DiscussionVersion? {
        guard let display else { return nil }
        let item = DiscussionItem.thread(thread.id)
        if display.showingChanges, let earlier = earlierIndex[item],
           preferredVersion == earlier.version || index[item] == nil
        {
            return earlier.version
        }
        return DiscussionVersion(
            revision: display.revision?.id,
            digest: display.reader.content.digest,
        )
    }

    func reply(to thread: ReviewThread) {
        guard let viewed = viewedVersion(for: thread) else { return }
        compose(DiscussionDraft(
            purpose: .comment(.init(threadID: thread.id, openingID: thread.openingID)),
            anchor: thread.anchor,
            viewed: viewed,
            excerpt: thread.events.last { $0.context != nil }?.context?.excerpt ?? "",
        ))
    }

    /// The last copy can be behind another editor or a closed discussion.
    /// A saved version can leave the reader even while device sync is offline.
    var pendingEditor: DiscussionComposer? {
        if let composer, composer.current == nil {
            return composer
        }
        return unsaved.first { $0.current == nil }
    }

    var draftIssue: String? {
        guard let editor = pendingEditor else { return nil }
        switch editor.saveState {
            case .failed: return "A draft could not be saved. Retry it before moving."
            case .idle, .saving: return "Wait for the draft to save, then try again."
        }
    }

    func recover(_ editor: DiscussionComposer) {
        guard editor.current == nil else { return }
        if composer !== editor {
            guard unsaved.contains(where: { $0 === editor }) else { return }
            closeEditor()
            unsaved.removeAll { $0 === editor }
            composer = editor
        }
        picking = false
        presented = true
    }

    func discardFailedEdit(_ editor: DiscussionComposer) {
        guard composer === editor, editor.failure != nil else { return }
        // The last successful version may still be in the outbox.
        // A failed edit has no new durable version to delete.
        composer = nil
        picking = false
    }

    func closeEditor() {
        if let composer, composer.current == nil, !unsaved.contains(where: { $0 === composer }) {
            unsaved.append(composer)
        }
        unsaved.removeAll { $0.current != nil }
        composer = nil
        picking = false
    }

    func compose(_ form: DiscussionDraft, saved: ReviewDraft? = nil) {
        guard summary != nil else { return }
        var form = form
        if saved == nil {
            form.association = association
        }
        guard form.association == association else {
            error = DiscussionError.conflict(
                "This draft belongs to a different review. Reopen the original review or copy the draft from Settings → Saved Text and choose a new destination.",
            )
            return
        }
        closeEditor()
        let editor = DiscussionComposer(form: form, saved: saved) { [session, reviewID] in
            try await session.saveDraft($0, reviewID: reviewID)
        }
        composer = editor
        presented = true
        editor.save()
    }

    func resume(_ draft: ReviewDraft) {
        do {
            try compose(
                JSONDecoder().decode(DiscussionDraft.self, from: draft.payload),
                saved: draft,
            )
        } catch {
            self.error = error
        }
    }

    func pickTarget() {
        picking = true
        presented = false
    }

    func choose(_ target: DiscussionTarget, selection: ProseSelection?, guidance: Bool) {
        guard summary != nil else { return }
        if picking, let composer {
            composer.form.attach(target, selection: selection)
            picking = false
            presented = true
            return
        }
        var form =
            DiscussionDraft(purpose: guidance ? .guidance(editing: nil, promotedFrom: nil) :
                .comment(nil))
        form.attach(target, selection: selection)
        form.scope = .target
        compose(form)
    }

    func reattach(id: String, latest: String) {
        compose(DiscussionDraft(purpose: .reattach(.init(id: id, expected: latest))))
        pickTarget()
    }

    func submit(
        _ action: DiscussionAction,
        from editor: DiscussionComposer? = nil,
        permission: AnswerAuthorization? = nil,
    ) {
        guard summary != nil, !sending, editor == nil || editor?.current != nil else { return }
        if let editor, editor.form.association != association {
            return
        }
        if let permission, !accepts(permission) {
            return
        }
        let draft = editor?.current
        // Guided edits have no separate shared-send ID on the wire. Use the
        // immutable draft version as their operation ID across device retries.
        let mutation = if case .post = action {
            DiscussionMutation(
                action: action,
                viewed: editor?.form.viewed,
                authorizingDigest: permission?.discussionDigest,
                agentID: permission?.agent.id,
                association: association,
            )
        } else if let draft {
            DiscussionMutation(id: draft.versionID, action: action, association: association)
        } else {
            DiscussionMutation(
                action: action,
                authorizingDigest: permission?.discussionDigest,
                agentID: permission?.agent.id,
                association: association,
            )
        }
        sending = true
        Task {
            defer { sending = false }
            do {
                try await session.submit(mutation, reviewID: reviewID, draft: draft)
                lastSubmission = mutation.id
                if let editor, composer === editor, editor.current == draft {
                    browse(.drafts)
                }
                await reload()
                await refreshActivity()
            } catch { self.error = error }
        }
    }

    func discard(_ draft: ReviewDraft) {
        Task {
            do {
                try await session.discardDraft(draft, reviewID: reviewID)
                if composer?.current == draft {
                    closeEditor()
                }
            } catch { self.error = error }
        }
    }

    func retryPending(_ id: String) {
        Task {
            do { try await session.retryPending(id, reviewID: reviewID) }
            catch { self.error = error }
        }
    }

    func discardPending(_ id: String) {
        Task {
            do { try await session.discardPending(id, reviewID: reviewID) }
            catch { self.error = error }
        }
    }
}

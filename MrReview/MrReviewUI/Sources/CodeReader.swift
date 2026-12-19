import Foundation
import MrReviewAPI
import MrReviewCore
import Observation
import OSLog

@MainActor
struct CodeService {
    let load: () async throws -> ReviewSession.DiscussionRead
    let change: (CodeOperation) async throws -> CodeWorkspace
    let preview: ([UUID]) async throws -> CodePreview
    var refusal: ((CodeDraft) -> CodeDraftProblem?)?

    static func live(_ session: ReviewSession, _ review: PullReview) -> Self {
        Self(
            load: { try await session.readDiscussion(review) },
            change: { try await session.changeCode(review, $0) },
            preview: { try await session.previewCode(review, versions: $0) },
            refusal: { session.refusal(for: $0) },
        )
    }
}

@MainActor @Observable
final class CodeReader {
    enum Page: Hashable {
        case thread(String)
        case delivery(UUID?)
        case editor(UUID)
        case question(CodeAnchor, UUID?)
        case exchange(UUID)
        case preview(UUID, CodePreview)
    }

    var review: PullReview
    let paths: [Data: [PullFile]]
    private(set) var service: CodeService
    private var workspace: CodeWorkspace?
    var state: CodeWorkspace? {
        get { workspace }
        set {
            guard workspace != newValue else { return }
            if workspace?.feedback != newValue?.feedback {
                cachedDiscussion = nil
            }
            workspace = newValue
            marks.replace(with: indexMarks())
            selected.formIntersection(drafts.map(\.version))
        }
    }

    let marks: CodeMarkIndex
    private(set) var readFailure: (any Error)?
    var offline: Bool {
        readFailure.map(ReviewSession.isOffline) == true
    }

    var issue: String? {
        if offline {
            return feedback == nil ? "Discussion unavailable offline." : "Showing saved discussion."
        }
        return readFailure.map(explanation)
    }

    var attention: String? {
        if checkDelivery {
            return "Check delivery history"
        }
        return offline ? state?.issue : issue ?? state?.issue
    }

    var operationIssue: String?
    var draftsExpanded = false
    @ObservationIgnored private var cachedDiscussion: CodeDiscussionIndex?
    var discussion: CodeDiscussionIndex? {
        guard let feedback else { return nil }
        if let cachedDiscussion {
            return cachedDiscussion
        }
        let result = CodeDiscussionIndex(feedback)
        cachedDiscussion = result
        return result
    }

    var hasDelivery: Bool {
        guard let state else { return false }
        return !state.submissions.isEmpty || !state.actions.isEmpty
    }

    var checkDelivery: Bool {
        guard let state else { return false }
        return state.submissions.contains { $0.holdsDrafts || $0.issue != nil }
            || state.actions.contains { $0.stage == .uncertain || $0.issue != nil }
    }

    var messageFocus: String?
    var pendingFocus: URL?
    private(set) var discussionRequest: UUID?
    var presented: Bool {
        get { discussionRequest != nil }
        set { discussionRequest = newValue ? UUID() : nil }
    }

    var path = [Page]() {
        didSet {
            guard oldValue != path else { return }
            // Back and switching discussions can park an unfinished comment.
            // Keep only those editors once their page leaves the stack.
            for case let .editor(id) in oldValue where !path.contains(.editor(id)) {
                if editors[id]?.hasPendingEdits == false {
                    editors[id] = nil
                }
            }
        }
    }

    /// The index stays mounted behind an open thread. Split the one route at
    /// the thread so neither native stack pushes a duplicate of the other card.
    var threadCardID: String? {
        guard case let .thread(id) = path.first else { return nil }
        return id
    }

    var listPath: [Page] {
        get { threadCardID == nil ? path : [] }
        set {
            if threadCardID == nil {
                path = newValue
            }
        }
    }

    var replyPath: [Page] {
        get { Array(path.dropFirst()) }
        set {
            if let id = threadCardID {
                path = [.thread(id)] + newValue
            }
        }
    }

    func closeThread() {
        if threadCardID != nil {
            path = []
        }
    }

    var selected = Set<UUID>()
    var rangeStart: CodeAnchor?
    private(set) var editors = [UUID: CodeEditor]()
    private(set) var busy = false
    private var readID = UUID()
    private var writes = 0
    private enum DeferredRead {
        case requested
        case overlappingWrites
    }

    private var deferredRead: DeferredRead?

    init(_ review: PullReview, service: CodeService) {
        self.review = review
        marks = CodeMarkIndex(files: review.diff.files)
        var matches = [Data: [PullFile]]()
        for file in review.diff.files {
            for path in Set([file.old?.rawPath, file.new?.rawPath].compactMap(\.self)) {
                matches[path, default: []].append(file)
            }
        }
        paths = matches
        self.service = service
    }

    /// ReviewColumns holds this discussion owner for the life of the reader.
    /// Retire any outstanding read before reconnecting it to a new description.
    func reconnect(_ service: CodeService) {
        readID = UUID()
        self.service = service
        path = []
        editors = [:]
        state = nil
        readFailure = nil
        operationIssue = nil
    }

    var feedback: CodeFeedback? {
        state?.feedback
    }

    var drafts: [CodeDraft] {
        state?.drafts ?? []
    }

    func replies(to threadID: String) -> [CodeDraft] {
        // Thread IDs survive new pushes. A draft still belongs to the exact
        // comparison that was open when the author wrote it.
        drafts.filter { $0.threadID == threadID && $0.anchor.target.comparison == review.diff.id }
    }

    var current: Bool {
        guard let scope = feedback?.scope else { return false }
        return scope.id == review.metadata.summary.id && scope.repository.registration == review
            .repository.registration
            && scope.base == review.diff.base && scope.head == review.diff.head && scope
            .baseRef == review.metadata.summary.baseRef
    }

    var held: Set<UUID> {
        Set((state?.submissions ?? []).filter(\.holdsDrafts)
            .flatMap { $0.preview.drafts.map(\.version) })
    }

    var holdsComparison: Bool {
        presented || hasPendingEdits || busy || writes != 0 || rangeStart != nil
    }

    var hasPendingEdits: Bool {
        editors.values.contains(where: \.hasPendingEdits)
    }

    func editing(_ draft: CodeDraft) -> Bool {
        editors.values.contains { $0.owns(draft.version) && $0.hasPendingEdits }
    }

    func refusal(for draft: CodeDraft) -> CodeDraftProblem? {
        guard state?.unsynced.contains(draft.version) == true else { return nil }
        return service.refusal?(draft)
    }

    func eligible(_ draft: CodeDraft) -> Bool {
        draft.anchor.target.comparison == review.diff.id && state?.unsynced
            .contains(draft.version) == false &&
            !held.contains(draft.version) && !editing(draft) && !draft.body
            .trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var canPreview: Bool {
        canPreview(selected)
    }

    private func canPreview(_ versions: Set<UUID>) -> Bool {
        current && issue == nil && state?.issue == nil && feedback?.pending.isEmpty == true &&
            !versions.isEmpty && versions.isSubset(of: Set(drafts.filter(eligible).map(\.version)))
    }

    func refresh() async {
        guard writes == 0 else {
            // A reconnect during a local save must still finish the read.
            if deferredRead == nil {
                deferredRead = .requested
            }
            return
        }
        let id = UUID()
        readID = id
        do {
            let result = try await service.load()
            guard !Task.isCancelled, readID == id else { return }
            switch result {
                case let .current(value): accept(value)
                case let .offline(saved, error):
                    state = saved
                    readFailure = error
            }
        } catch {
            if !Task.isCancelled, readID == id {
                readFailure = error
            }
        }
    }

    private func accept(_ result: CodeWorkspace) {
        state = result
        if readFailure != nil {
            readFailure = nil
        }
    }

    /// Private saves can finish while another window is submitting or this window
    /// is refreshing. Re-read once overlapping writes settle rather than
    /// guessing which returned workspace is newer.
    func change(_ action: CodeOperation) async throws {
        readID = UUID()
        if writes != 0 {
            deferredRead = .overlappingWrites
        }
        writes += 1
        defer {
            writes -= 1
            if writes == 0, deferredRead != nil {
                deferredRead = nil
                Task { await refresh() }
            }
        }
        // A private save or removal of a refused draft can finish locally.
        // Only a response from the mini clears a previous read failure.
        let local: Bool = switch action {
            case .save: true
            case let .discard(version):
                drafts.contains { $0.version == version && refusal(for: $0) != nil }
            case .read, .ask, .preview, .submit, .reconcile, .confirmDiscard, .thread: false
        }
        let result = try await service.change(action)
        // A pending read alone cannot supersede a write. Publish the result
        // before its caller navigates, even if the follow-up read fails.
        guard deferredRead != .overlappingWrites else { return }
        if local {
            state = result
        } else {
            accept(result)
        }
    }

    func perform(_ operation: CodeOperation, then success: @escaping @MainActor () -> Void = {}) {
        guard !busy else { return }
        busy = true
        Task {
            defer { busy = false }
            do {
                try await change(operation)
                success()
            } catch {
                operationIssue = explanation(error) + " Check the latest status before trying again."
                await refresh()
            }
        }
    }

    /// A shortcut from the editor must never replace a multi-draft selection
    /// or preview an older save while the next edit is still being written.
    func canPreview(_ editor: CodeEditor) -> Bool {
        guard !busy, let version = previewVersion(editor) else { return false }
        return canPreview([version])
    }

    private func previewVersion(_ editor: CodeEditor) -> UUID? {
        guard presented, path.last == .editor(editor.id), editors[editor.id] === editor,
              !editor.hasPendingEdits, let version = editor.saved?.version,
              selected.isEmpty || selected == [version] else { return nil }
        return version
    }

    func preview(from editor: CodeEditor? = nil) {
        guard !busy else { return }
        let origin = discussionRequest
        let initial = selected
        let versions: [UUID]
        if let editor {
            guard let version = previewVersion(editor) else { return }
            versions = [version]
        } else {
            versions = drafts.map(\.version).filter(initial.contains)
        }
        let requested = Set(versions)
        guard canPreview(requested) else { return }
        busy = true
        Task {
            defer { busy = false }
            do {
                let result = try await service.preview(versions)
                guard discussionRequest == origin else { return }
                if let editor {
                    guard let version = previewVersion(editor), versions == [version]
                    else { return }
                }
                guard selected == initial, canPreview(requested),
                      Set(result.drafts.map(\.version)) == requested
                else {
                    operationIssue = "The selection changed. Preview again."
                    return
                }
                selected = requested
                // A wide window can preview its draft selection while a thread
                // is open alongside it. Only editor previews belong to a thread.
                if editor == nil {
                    closeThread()
                }
                path.append(.preview(UUID(), result))
            } catch {
                operationIssue = explanation(error)
                await refresh()
            }
        }
    }

    func open(_ page: Page? = nil) {
        guard let page else {
            path = []
            presented = true
            return
        }
        switch page {
            case let .thread(id) where id == threadCardID:
                // A second tap also brings a parked reply back with its editor intact.
                break
            case .thread, .delivery, .exchange:
                path = [page]
            case .preview, .editor, .question:
                if !presented {
                    path = []
                }
                path.append(page)
        }
        presented = true
    }

    func resumePendingEdit() {
        if let editor = editors.values.first(where: \.hasPendingEdits) {
            resume(editor)
        }
    }

    func resume(_ editor: CodeEditor) {
        guard editors[editor.id] === editor else { return }
        let page = Page.editor(editor.id)
        if !presented || (threadCardID != nil && editor.thread != threadCardID) {
            path = [page]
        } else if let index = path.firstIndex(of: page) {
            path.removeSubrange(path.index(after: index)...)
        } else {
            path.append(page)
        }
        presented = true
    }

    func cancel(_ editor: CodeEditor) {
        guard !editor.saving, path.last == .editor(editor.id), editors[editor.id] === editor
        else { return }
        path.removeLast()
        editors[editor.id] = nil
    }

    func edit(
        _ source: CodeAnchor,
        thread: String? = nil,
        saved: CodeDraft? = nil,
        excerpt: String? = nil,
    ) {
        if saved == nil, source.side == .old,
           let file = paths[Data(source.path.utf8)]?
               .first(where: { $0.id == source.target.fileID }),
           !file.path.utf8.elementsEqual(source.path.utf8)
        {
            operationIssue = "GitHub can’t verify the old name of a renamed file. Comment on the file or the new side."
            return
        }
        var anchor = source
        // A rejected legacy reply can be saved again with the same text and
        // thread. Never move a draft to another comparison or another file.
        if let saved, refusal(for: saved) != nil, let thread, saved.threadID == thread,
           let match = feedback?.threads.first(where: { $0.id == thread }),
           let repaired = replyAnchor(for: match),
           repaired.target == saved.anchor.target,
           repaired.path.utf8.elementsEqual(saved.anchor.path.utf8)
        {
            anchor = repaired
        }
        if let existing = editors.values.first(where: { editor in
            if let saved {
                return editor.owns(saved.version)
            }
            return excerpt == nil && editor.thread == thread && editor.anchor == anchor &&
                (editor.saved == nil || (thread != nil && editor.hasPendingEdits))
        }) {
            if let excerpt {
                existing.append(excerpt)
            }
            resume(existing)
            return
        }
        let editor = CodeEditor(anchor: anchor, thread: thread, saved: saved) { [
            weak self,
            service,
        ] draft in
            if let self {
                try await change(.save(draft))
            } else {
                _ = try await service.change(.save(draft))
            }
        }
        if let excerpt {
            editor.append(excerpt)
        }
        editors[editor.id] = editor
        resume(editor)
    }
}

@MainActor @Observable
final class CodeEditor: Identifiable {
    let id = UUID()
    let draftID: UUID
    let anchor: CodeAnchor
    let thread: String?
    private let write: @MainActor (CodeDraft) async throws -> Void
    private(set) var saved: CodeDraft?
    private(set) var attributed: Bool
    var text: String {
        didSet {
            // The whole review observes whether it can close. Only invalidate
            // that guard when an edit actually changes the answer.
            guard !oldValue.utf8.elementsEqual(text.utf8),
                  case let .editing(changed) = saveState else { return }
            let dirty = differsFromSaved
            if changed != dirty {
                saveState = .editing(changed: dirty)
            }
        }
    }

    private enum Save {
        case editing(changed: Bool)
        case writing(CodeDraft)
        case failed(CodeDraft, any Error)
    }

    private var saveState = Save.editing(changed: false)

    var saving: Bool {
        if case .writing = saveState {
            return true
        }
        return false
    }

    var failure: (any Error)? {
        if case let .failed(_, error) = saveState {
            return error
        }
        return nil
    }

    var hasPendingEdits: Bool {
        if case let .editing(changed) = saveState {
            return changed
        }
        return true
    }

    private var differsFromSaved: Bool {
        !text.utf8.elementsEqual((saved?.body ?? "").utf8) ||
            attributed != (saved?.includesAgentText ?? false) ||
            (saved != nil && saved?.anchor != anchor)
    }

    var validation: CodeDraftProblem? {
        CodeDraftProblem.validation(body: text, anchor: anchor)
    }

    var canSave: Bool {
        !saving && hasPendingEdits &&
            (failure != nil ||
                (validation == nil && !text.trimmingCharacters(in: .whitespacesAndNewlines)
                    .isEmpty))
    }

    var changedSinceFailure: Bool {
        guard case let .failed(attempt, _) = saveState else { return false }
        return !text.utf8.elementsEqual(attempt.body.utf8) || attributed != attempt
            .includesAgentText
    }

    func owns(_ version: UUID) -> Bool {
        if saved?.version == version {
            return true
        }
        switch saveState {
            case .editing: return false
            case let .writing(draft), let .failed(draft, _): return draft.version == version
        }
    }

    init(
        anchor: CodeAnchor,
        thread: String?,
        saved: CodeDraft?,
        write: @escaping @MainActor (CodeDraft) async throws -> Void,
    ) {
        self.anchor = anchor
        self.thread = thread
        self.write = write
        self.saved = saved
        draftID = saved?.id ?? UUID()
        attributed = saved?.includesAgentText ?? false
        text = saved?.body ?? ""
        saveState = .editing(changed: differsFromSaved)
    }

    func append(_ excerpt: String) {
        guard !excerpt.isEmpty else { return }
        attributed = true
        text += (text.isEmpty ? "" : "\n\n") + excerpt
    }

    func save() {
        guard canSave else { return }
        // A lost acknowledgement may hide a successful write. Retry that
        // exact version. Any later keystrokes require their own Save tap.
        let draft: CodeDraft = if case let .failed(attempt, _) = saveState {
            attempt
        } else {
            CodeDraft(
                id: draftID,
                version: UUID(),
                parent: saved?.version,
                anchor: anchor,
                threadID: thread,
                body: text,
                includesAgentText: attributed,
            )
        }
        saveState = .writing(draft)
        Task {
            do {
                try await write(draft)
                saved = draft
                saveState = .editing(changed: differsFromSaved)
            } catch {
                Logger(subsystem: "com.stuff.mrreview", category: "code-editor")
                    .error("Private draft save failed: \(error, privacy: .private)")
                saveState = .failed(draft, error)
            }
        }
    }
}

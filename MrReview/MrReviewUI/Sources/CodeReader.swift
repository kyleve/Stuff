import Foundation
import MrReviewAPI
import MrReviewCore
import Observation

@MainActor
struct CodeService {
    let load: () async throws -> CodeWorkspace
    let change: (CodeOperation) async throws -> CodeWorkspace
    let preview: ([UUID]) async throws -> CodePreview
    static func live(_ session: ReviewSession, _ review: PullReview) -> Self {
        Self(
            load: { try await session.codeWorkspace(review) },
            change: { try await session.changeCode(review, $0) },
            preview: { try await session.previewCode(review, versions: $0) },
        )
    }
}

@MainActor @Observable
final class CodeReader {
    enum Page: Hashable {
        case thread(String)
        case editor(UUID)
        case question(CodeAnchor, UUID?)
        case exchange(UUID)
        case preview(UUID, CodePreview)
    }

    var review: PullReview
    let paths: [Data: [PullFile]]
    let service: CodeService
    private var workspace: CodeWorkspace?
    var state: CodeWorkspace? {
        get { workspace }
        set {
            guard workspace != newValue else { return }
            workspace = newValue
            marks.replace(with: indexMarks())
            selected.formIntersection(drafts.map(\.version))
        }
    }

    let marks: CodeMarkIndex
    var issue: String?
    var operationIssue: String?
    var deliveryFocus: UUID?
    var messageFocus: String?
    var pendingFocus: URL?
    var presented = false
    var path = [Page]()
    var selected = Set<UUID>()
    var rangeStart: CodeAnchor?
    var editors = [UUID: CodeEditor]()
    private(set) var busy = false
    private var readID = UUID()
    private var writes = 0
    private var concurrent = false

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

    var feedback: CodeFeedback? {
        state?.feedback
    }

    var drafts: [CodeDraft] {
        state?.drafts ?? []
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

    func eligible(_ draft: CodeDraft) -> Bool {
        draft.anchor.target.comparison == review.diff.id && state?.unsynced
            .contains(draft.version) == false &&
            !held.contains(draft.version) && !draft.body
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
        guard writes == 0 else { return }
        let id = UUID()
        readID = id
        do {
            let result = try await service.load()
            guard !Task.isCancelled, readID == id else { return }
            accept(result)
        } catch {
            if !Task.isCancelled, readID == id {
                issue = explanation(error)
            }
        }
    }

    private func accept(_ result: CodeWorkspace) {
        state = result
        if issue != nil {
            issue = nil
        }
    }

    /// Autosaves can finish while another window is submitting or this window
    /// is refreshing. Re-read once overlapping writes settle rather than
    /// guessing which returned workspace is newer.
    func change(_ action: CodeOperation) async throws {
        readID = UUID()
        concurrent = concurrent || writes != 0
        writes += 1
        defer {
            writes -= 1
            if writes == 0, concurrent {
                concurrent = false
                Task { await refresh() }
            }
        }
        let result = try await service.change(action)
        if !concurrent {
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
              !editor.saving, editor.failure == nil, let version = editor.saved?.version,
              selected.isEmpty || selected == [version] else { return nil }
        return version
    }

    func preview(from editor: CodeEditor? = nil) {
        guard !busy else { return }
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
                path.append(.preview(UUID(), result))
            } catch {
                operationIssue = explanation(error)
                await refresh()
            }
        }
    }

    func open(_ page: Page? = nil) {
        if !presented {
            path = []
        }
        if let page {
            path.append(page)
        }
        presented = true
    }

    func edit(
        _ anchor: CodeAnchor,
        thread: String? = nil,
        saved: CodeDraft? = nil,
        excerpt: String? = nil,
    ) {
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
        open(.editor(editor.id))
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
    private(set) var saving = false
    private(set) var failure: String?
    private(set) var attributed: Bool
    private var next: CodeDraft?
    var text: String {
        didSet {
            if !oldValue.utf8.elementsEqual(text.utf8) {
                save()
            }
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
    }

    func append(_ excerpt: String) {
        attributed = true
        text += (text.isEmpty ? "" : "\n\n") + excerpt
    }

    func save() {
        guard !saving else { return }
        saving = true
        failure = nil
        Task {
            defer { saving = false }
            do {
                // Retry the same immutable version first after a lost reply.
                // Subsequent typing becomes its child, preserving concurrent edits.
                while next != nil || saved?.body.utf8.elementsEqual(text.utf8) != true || saved?
                    .includesAgentText != attributed
                {
                    let draft = next ?? CodeDraft(
                        id: draftID,
                        version: UUID(),
                        parent: saved?.version,
                        anchor: anchor,
                        threadID: thread,
                        body: text,
                        includesAgentText: attributed,
                    )
                    next = draft
                    try await write(draft)
                    saved = draft
                    next = nil
                }
            } catch { failure = explanation(error) }
        }
    }
}

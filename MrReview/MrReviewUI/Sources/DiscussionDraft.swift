import Foundation
import MrReviewAPI
import MrReviewCore
import Observation
import OSLog

/// This is the private, editable payload. Keep the original opening and the
/// version being decided on even if the reader refreshes while the form is open.
struct DiscussionDraft: Codable, Equatable {
    struct Record: Codable, Equatable {
        let id: String
        let expected: String
    }

    struct Reply: Codable, Equatable {
        let threadID: String
        let openingID: String
    }

    enum Decision: String, Codable {
        case adopt
        case decline
        case withdraw
        case supersede
        case reconcile

        var label: String {
            switch self {
                case .adopt: "Adopt proposal"
                case .decline: "Decline proposal"
                case .withdraw: "Withdraw guidance"
                case .supersede: "Replace guidance"
                case .reconcile: "Mark edits reviewed"
            }
        }
    }

    enum Purpose: Codable, Equatable {
        case comment(Reply?)
        case guidance(editing: Record?, promotedFrom: String?)
        case reattach(Record)
        case decide(Decision, Record)
    }

    var purpose: Purpose
    var anchor: DiscussionAnchor?
    var viewed: DiscussionVersion?
    var excerpt = ""
    var paragraphAccepted = false
    var body = ""
    var kind = GuidanceKind.hint
    var scope = GuidanceScope.series
    var source = ""
    var reason = ""
    var replacement: String?
    /// Reopening in the standalone library must never remove the registration
    /// that the reviewer saw when starting this draft.
    var association: PullAssociation?

    var destination: String {
        switch purpose {
            case let .comment(reply?): reply.threadID
            case let .guidance(record?, _), let .decide(_, record), let .reattach(record): record.id
            case .comment(nil), .guidance(nil, _):
                anchor.map { $0.page + " / " + $0.blockID } ?? scope.label
        }
    }

    var title: String {
        switch purpose {
            case let .comment(reply): reply == nil ? "Comment" : "Reply"
            case let .guidance(editing, promoted):
                editing != nil ? "Amend guidance" : promoted != nil ? "Promote to guidance" : "Add guidance"
            case .reattach: "Reattach"
            case let .decide(decision, _): decision.label
        }
    }

    var needsParagraphChoice: Bool {
        if case .comment(.some) = purpose {
            return false
        }
        return anchor?.needsParagraphChoice == true && !paragraphAccepted
    }

    var canRetarget: Bool {
        switch purpose {
            case .comment(nil), .guidance(nil, nil), .reattach: true
            case .comment(.some), .guidance, .decide: false
        }
    }

    mutating func attach(_ target: DiscussionTarget, selection: ProseSelection?) {
        anchor = target.selecting(selection)
        if case .comment(nil) = purpose {
            viewed = target.anchor.version
        }
        excerpt = target.excerpt
        paragraphAccepted = false
    }

    private func nonempty(_ text: String) -> String? {
        text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : text
    }

    func action(
        draftID: String,
        versionID: String,
        handler: DiscussionHandler,
    ) -> DiscussionAction? {
        guard !needsParagraphChoice else { return nil }
        switch purpose {
            case let .comment(reply):
                guard let anchor, nonempty(body) != nil,
                      reply == nil || viewed != nil else { return nil }
                return .post(
                    anchor: anchor,
                    body: body,
                    handler: handler,
                    draftID: draftID,
                    versionID: versionID,
                    threadID: reply?.threadID,
                    openingID: reply?.openingID,
                )
            case let .guidance(editing, promoted):
                guard nonempty(body) != nil, scope != .target || anchor != nil,
                      editing == nil || nonempty(reason) != nil else { return nil }
                return .guide(
                    anchor: anchor,
                    body: body,
                    kind: kind,
                    scope: scope,
                    source: nonempty(source),
                    promotedFrom: promoted,
                    noteID: editing?.id,
                    expected: editing?.expected,
                    reason: nonempty(reason),
                )
            case let .reattach(record):
                guard let anchor else { return nil }
                return .reattach(recordID: record.id, expected: record.expected, anchor: anchor)
            case let .decide(decision, record):
                guard nonempty(reason) != nil else { return nil }
                switch decision {
                    case .adopt: return .adopt(
                            noteID: record.id,
                            expected: record.expected,
                            reason: reason,
                        )
                    case .decline: return .decline(
                            noteID: record.id,
                            expected: record.expected,
                            reason: reason,
                        )
                    case .withdraw: return .withdraw(
                            noteID: record.id,
                            expected: record.expected,
                            reason: reason,
                        )
                    case .supersede:
                        guard let replacement, replacement != record.id else { return nil }
                        return .withdraw(
                            noteID: record.id,
                            expected: record.expected,
                            reason: reason,
                            replacementID: replacement,
                        )
                    case .reconcile: return .reconcile(
                            recordID: record.id,
                            expected: record.expected,
                            reason: reason,
                        )
                }
        }
    }
}

@MainActor @Observable
final class DiscussionComposer {
    let draftID: String
    private(set) var versionID: String
    private(set) var saved: ReviewDraft?
    enum Save {
        case idle
        case saving
        case failed(any Error)
    }

    private(set) var saveState = Save.idle
    var failure: (any Error)? {
        switch saveState {
            case let .failed(error): error
            case .idle, .saving: nil
        }
    }

    private let persist: (ReviewDraft) async throws -> Void
    var form: DiscussionDraft {
        didSet {
            // Swift considers canonically equivalent strings equal. The Mac
            // verifies the original bytes for each sent version.
            guard oldValue != form || !oldValue.body.utf8.elementsEqual(form.body.utf8)
                || !oldValue.reason.utf8.elementsEqual(form.reason.utf8)
                || !oldValue.source.utf8.elementsEqual(form.source.utf8) else { return }
            versionID = UUID().uuidString.lowercased()
            save()
        }
    }

    init(
        form: DiscussionDraft,
        saved: ReviewDraft? = nil,
        persist: @escaping (ReviewDraft) async throws -> Void,
    ) {
        self.form = form
        self.saved = saved
        self.persist = persist
        draftID = saved?.draftID ?? UUID().uuidString.lowercased()
        versionID = saved?.versionID ?? UUID().uuidString.lowercased()
    }

    var current: ReviewDraft? {
        saved?.versionID == versionID ? saved : nil
    }

    /// Serialize this editor's writes and coalesce intermediate keystrokes.
    /// The parent is always the version this window actually edited. A newer
    /// version arriving from another window remains a separate draft.
    func save() {
        guard current == nil else { return }
        switch saveState {
            case .saving: return
            case .idle, .failed: saveState = .saving
        }
        Task {
            do {
                while current == nil {
                    let encoder = JSONEncoder()
                    encoder.outputFormatting = [.sortedKeys]
                    let draft = try ReviewDraft(
                        draftID: draftID,
                        versionID: versionID,
                        parentVersionID: saved?.versionID,
                        payload: encoder.encode(form),
                        destination: form.destination,
                    )
                    try await persist(draft)
                    saved = draft
                }
                saveState = .idle
            } catch {
                Logger(subsystem: "com.stuff.mrreview", category: "plan-editor")
                    .error("Private plan draft save failed: \(error, privacy: .private)")
                saveState = .failed(error)
            }
        }
    }

    func action(_ handler: DiscussionHandler) -> DiscussionAction? {
        form.action(draftID: draftID, versionID: versionID, handler: handler)
    }
}

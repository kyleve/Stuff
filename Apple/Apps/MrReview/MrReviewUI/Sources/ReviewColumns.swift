import Foundation
import SwiftUI

/// Each open review keeps its file navigator and current discussion across card switches.
@MainActor @Observable
final class ReviewColumns {
    // Each branch enters once. Parking it or switching to another review
    // must never unmount an existing reader or reset an editor.
    var hasEnteredDeck = false
    var metrics = MrReviewStylesheet.Columns()
    var inspectorWidth = MrReviewStylesheet.Discussion().marginWidth
    var width: CGFloat = 0
    var readerWidth: CGFloat?
    var compact = false
    var navigatorHidden = false
    var wideNavigator = false
    var fileRail = false
    var splitPreferred = false

    private var active: UUID?
    enum Panel {
        case plan(DiscussionReader)
        case code(PullReader, CodeReader)
    }

    private var panel: Panel?

    /// A link can push another reader over an unfinished comment. Check the
    /// whole branch on close without retaining readers after Back or revocation.
    private struct Reader {
        weak var plan: DiscussionReader?
        weak var code: CodeReader?

        @MainActor var hasPendingEdits: Bool {
            plan?.pendingEditor != nil || code?.hasPendingEdits == true
        }
    }

    private var readers: [UUID: Reader] = [:]

    private enum PendingEdit {
        case plan(DiscussionReader, DiscussionComposer)
        case code(CodeReader)
    }

    private var activeEdit: PendingEdit? {
        switch panel {
            case let .plan(reader): reader.pendingEditor.map { .plan(reader, $0) }
            case let .code(_, code): code.hasPendingEdits ? .code(code) : nil
            case nil: nil
        }
    }

    var hasPendingEdits: Bool {
        readers.values.contains(where: \.hasPendingEdits)
    }

    func hasPendingEdits(on pageID: UUID) -> Bool {
        readers[pageID]?.hasPendingEdits == true
    }

    /// Back removes just this reader. Closing the whole branch also checks
    /// for edits on readers underneath it.
    func revealPendingEdit() -> Bool {
        switch activeEdit {
            case let .plan(reader, editor):
                reader.recover(editor)
            case let .code(code):
                code.resumePendingEdit()
                code.operationIssue = "Save or cancel your comment before leaving this review."
            case nil: return false
        }
        return true
    }

    var activeCode: CodeReader? {
        guard case let .code(_, code) = panel else { return nil }
        return code
    }

    var presentedPanel: Panel? {
        inspecting ? panel : nil
    }

    var hasThread: Bool {
        inspecting && activeCode?.threadCardID != nil
    }

    var inspecting: Bool {
        discussionRequest != nil
    }

    var discussionRequest: UUID? {
        switch panel {
            case let .plan(reader): reader.discussionRequest
            case let .code(_, code): code.discussionRequest
            case nil: nil
        }
    }

    func closeDiscussion() {
        switch panel {
            case let .plan(reader): reader.presented = false
            case let .code(_, code): code.presented = false
            case nil: break
        }
    }

    var treeWidth: CGFloat {
        wideNavigator ? metrics.wideNavigator : metrics.navigator
    }

    var usingRail: Bool {
        // Pushing a registered plan preserves the underlying PR's rail choice.
        switch panel {
            case .plan: false
            case .code, nil: fileRail
        }
    }

    var navigatorWidth: CGFloat {
        usingRail ? metrics.rail : treeWidth
    }

    var canPinTree: Bool {
        !compact && (readerWidth ?? width) >= metrics.minimumReader + treeWidth
    }

    /// Opening the full tree can give the Library's space back to the reader.
    /// Consult that layout before deciding to present a second copy in a sheet.
    func canShowTree(in style: MrReviewStylesheet) -> Bool {
        guard !compact, readerWidth != nil, navigatorHidden || usingRail else { return canPinTree }
        let layout = ReviewDeckLayout(
            width: width,
            style: style,
            navigatorWidth: treeWidth,
            hasReview: true,
            hasDiscussion: inspecting,
            hasThread: hasThread,
            focus: .review,
        )
        return layout.reader.width >= metrics.minimumReader + treeWidth
    }

    var canPinRail: Bool {
        (readerWidth ?? width) >= metrics.minimumRailReader + metrics.rail
    }

    var canPin: Bool {
        usingRail ? canPinRail : canPinTree
    }

    var pinned: Bool {
        !navigatorHidden && canPin
    }

    func appeared(_ id: UUID, panel: Panel?, pageID: UUID? = nil) {
        active = id
        self.panel = panel
        readers = readers.filter { $0.value.plan != nil || $0.value.code != nil }
        // Another link may already be on top when this panel first appears.
        // Register against the page that mounted it, even when it is covered.
        let page = pageID ?? id
        switch panel {
            case let .plan(reader): readers[page] = Reader(plan: reader)
            case let .code(_, code): readers[page] = Reader(code: code)
            case nil: break
        }
    }

    func disappeared(_ id: UUID) {
        // A pushed reader can appear before the outgoing reader disappears.
        guard active == id else { return }
        active = nil
        panel = nil
    }

    func resized(_ value: CGFloat) {
        width = value
    }
}

extension EnvironmentValues {
    @Entry var reviewColumns: ReviewColumns?
    @Entry var reviewPageID: UUID?
    @Entry var libraryNavigation: ReviewNavigation?
}

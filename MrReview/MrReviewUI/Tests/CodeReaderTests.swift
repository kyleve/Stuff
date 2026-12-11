import Foundation
import MrReviewAPI
@testable import MrReviewUI
import Observation
import SwiftUI
import TestHostSupport
import Testing
import UIKit

@MainActor
struct CodeReaderTests {
    let sample = CodeExample()

    @Test func privateAnswerUsesCompactBodyAndKeepsSelectionAsTypeGrows() throws {
        let answer = "Keep [these words](Docs/Words.md) in the **draft**."
        let displayed = "Keep these words in the draft."
        let exchange = CodeExchange(
            question: .init(
                id: UUID(),
                anchor: sample.anchor,
                origin: .init(id: "example", label: "Example"),
                previous: nil,
                text: "Which words?",
            ),
            answer: answer,
            issue: nil,
        )
        let code = CodeReader(sample.review, service: sample.service)
        func content(_ size: DynamicTypeSize) -> some View {
            CodeAnswerView(code: code, exchange: exchange).reviewRoot().dynamicTypeSize(size)
        }
        let host = UIHostingController(rootView: content(.large))
        try show(host) { _ in
            @MainActor func answerView() -> UITextView? {
                hostedAccessibilityObjects(in: host.view).compactMap { $0 as? UITextView }
                    .first { $0.text == displayed }
            }
            func firstFont(_ view: UITextView?) -> UIFont? {
                view?.attributedText.attribute(.font, at: 0, effectiveRange: nil) as? UIFont
            }
            try waitFor { firstFont(answerView()) != nil }
            let view = try #require(answerView())
            let base = try #require(firstFont(view))
            let standard = UIFont.preferredFont(
                forTextStyle: .body,
                compatibleWith: UITraitCollection(preferredContentSizeCategory: .large),
            )
            #expect(base.pointSize < standard.pointSize)
            let range = (displayed as NSString).range(of: "these words")
            let url = try #require(view.attributedText.attribute(
                .link,
                at: range.location,
                effectiveRange: nil,
            ) as? URL)
            #expect(url
                .path ==
                "/\(sample.anchor.target.id.repository)/blob/\(sample.anchor.commit)/Docs/Words.md")
            let boldRange = (displayed as NSString).range(of: "draft")
            let bold = try #require(view.attributedText.attribute(
                .font,
                at: boldRange.location,
                effectiveRange: nil,
            ) as? UIFont)
            #expect(bold.fontDescriptor.symbolicTraits.contains(.traitBold))
            view.selectedRange = range
            host.rootView = content(.accessibility2)
            try waitFor { (firstFont(answerView())?.pointSize ?? 0) > base.pointSize }
            #expect(answerView()?.selectedRange == range)
            #expect(view.selectedTextRange.flatMap(view.text(in:)) == "these words")
        }
    }

    @Test func rangesUseOriginalSourceAcrossFoldsAndLayouts() throws {
        let example = PullRuleExample(), reader = example.reader()
        let lines = 9 ... 10
        let before = try #require(reader.codeAnchor(example.file, side: .old, lines: lines))
        #expect(before.commit == reader.review.diff.mergeBase)
        #expect(before.quote == "\"revision\" : \"c1605f10…\",\n\"version\" : \"0.12.0\"")
        reader.setSplit(true)
        #expect(reader.codeAnchor(example.file, side: .old, lines: lines) == before)
        #expect(reader.codeAnchor(example.file, side: .new, lines: 8 ... 10) == nil)
        #expect(reader.codeAnchor(example.file)?.side == nil)
    }

    @Test func selectedVersionsMustBeSyncedAndFreeOfOtherPendingReviews() {
        let code = CodeReader(sample.review, service: sample.service)
        let draft = sample.draft
        code.state = sample.state([draft])
        code.selected = [draft.version]
        #expect(code.canPreview)
        code.state = sample.state([draft], pending: true)
        #expect(!code.canPreview)
        code.state = sample.state([draft], unsynced: [draft.version])
        #expect(!code.canPreview)
        code.state = sample.state([sample.draft])
        #expect(code.selected.isEmpty)
    }

    @Test func unchangedDiscussionRecoversWithoutInvalidatingTheDiff() async {
        let initial = sample.state([sample.draft])
        var fail = false
        let code = CodeReader(sample.review, service: .init(
            load: {
                if fail {
                    throw CancellationError()
                }
                return initial
            },
            change: { _ in initial },
            preview: { _ in throw CancellationError() },
        ))
        await code.refresh()
        code.selected = Set(initial.drafts.map(\.version))
        withObservationTracking {
            _ = code.state
            _ = code.marks[sample.anchor.target.fileID]
        } onChange: { Issue.record("A repeated discussion refresh invalidated the diff") }
        fail = true
        await code.refresh()
        #expect(code.issue != nil)
        fail = false
        await code.refresh()
        #expect(code.issue == nil)
        #expect(code.selected == Set(initial.drafts.map(\.version)))
    }

    @Test func unrelatedWorkspaceChangesLeaveFileMarksAlone() {
        let code = CodeReader(sample.review, service: sample.service)
        let draft = sample.draft
        code.state = sample.state([draft])
        withObservationTracking {
            _ = code.marks[draft.anchor.target.fileID]
        } onChange: { Issue.record("A pending review changed the file's inline marks") }
        code.state = sample.state([draft], pending: true)
        #expect(code.feedback?.pending.isEmpty == false)
    }

    @Test func discussionInsideAFoldStillOpensTheOriginalSide() throws {
        let example = PullRuleExample()
        let code = CodeReader(sample.review, service: sample.service)
        code.state = sample.state([sample.draft])
        let rules = example.result(.unimportant).classification
        let projection = PullProjection(
            patch: example.patch,
            split: true,
            focus: [],
            only: false,
            target: nil,
            rules: rules,
        )
        let gap = try #require(projection.rows
            .first(where: { $0.omitted > 0 && $0.after?.new == 10 }))
        #expect(code.marks(in: gap).count == 2)
        let anchor = try #require(code.anchor(for: sample.thread))
        #expect(anchor.side == .new)
        #expect(anchor.lines == 10 ... 10)
    }

    @Test func visibleInlineReplyMatchesOnlyWhileItsSourceRemainsVisible() throws {
        let reader = PullReader(sample.review, discussion: sample.service)
        let code = try #require(reader.code)
        code.state = sample.state([])
        let anchor = try #require(code.anchor(for: sample.thread))
        let link = ReviewLink.pull(anchor.target.id, code.link(sample.thread))
        reader.display(PullRuleExample().patch)
        reader.visibility(.leading, of: .init(file: anchor.target.fileID))
        let line = PullPosition(file: anchor.target.fileID, side: .new, line: 10)
        reader.visibility(.visible, of: line)
        code.edit(anchor, thread: sample.thread.id)
        #expect(link.matches(reader.windowLink))
        reader.visibility(.outside, of: line)
        #expect(!link.matches(reader.windowLink))
    }

    @Test func directThreadLinkRevealsTheExactDestinationAfterRefresh() throws {
        let code = CodeReader(sample.review, service: sample.service)
        code.state = sample.state([])
        let link = try #require(PullDestination(url: code.link(sample.thread).url))
        let reader = PullReader(sample.review, pinned: link, discussion: sample.service)
        reader.code?.state = sample.state([])
        reader.openLinkedThread()
        #expect(reader.code?.path == [.thread(sample.thread.id)])
        #expect(reader.target?.lines == 10 ... 10)
        #expect(reader.target?.side == .new)
        #expect(reader.linkedThread == nil)
    }

    @Test func excerptPreservesOwnerTextAndAttributionThroughEditing() async throws {
        let draft = sample.draft
        var writes = [CodeDraft]()
        let editor = CodeEditor(anchor: draft.anchor, thread: draft.threadID, saved: draft) {
            writes.append($0)
        }
        editor.append("Just this sentence")
        try await waitForAsync { !editor.saving }
        let first = try #require(writes.first)
        #expect(first.body == draft.body + "\n\nJust this sentence")
        #expect(first.parent == draft.version)
        editor.text += " with an edit"
        try await waitForAsync { !editor.saving }
        let second = try #require(writes.last)
        #expect(second.parent == first.version)
        #expect(second.publicationBody.contains("written by the review agent"))
    }

    @Test func lostPrivateSaveRetriesSameVersionBeforeNewText() async throws {
        var writes = [CodeDraft]()
        let editor = CodeEditor(anchor: sample.anchor, thread: nil, saved: nil) { draft in
            writes.append(draft)
            if writes.count == 1 {
                throw CancellationError()
            }
        }
        editor.text = "First"
        try await waitForAsync { editor.failure != nil }
        editor.text = "Second"
        try await waitForAsync { !editor.saving }
        try #require(writes.count == 3)
        #expect(writes[0] == writes[1])
        #expect(writes[2].parent == writes[0].version)
        #expect(writes[2].body == "Second")
    }

    @Test func editorPreviewRespectsOtherSelectionsAndStillNeedsExplicitSubmission() async throws {
        let draft = sample.draft, other = sample.draft
        let state = sample.state([draft, other])
        let preview = sample.preview([draft])
        var requests = [[UUID]]()
        let code = CodeReader(sample.review, service: .init(
            load: { state },
            change: { _ in Issue.record("Preview must not submit"); return state },
            preview: { versions in requests.append(versions); return preview },
        ))
        await code.refresh()
        code.edit(draft.anchor, thread: draft.threadID, saved: draft)
        let editor = try #require(code.editors.values.first)
        code.selected = [other.version]
        #expect(!code.canPreview(editor))
        code.preview(from: editor)
        #expect(code.selected == [other.version])
        code.selected = []
        #expect(code.canPreview(editor))
        code.preview(from: editor)
        try await waitForAsync { !code.busy }
        #expect(requests == [[draft.version]])
        #expect(code.selected == [draft.version])
        guard case let .preview(_, frozen) = code.path.last else {
            Issue.record("Missing preview for the exact saved draft")
            return
        }
        #expect(try frozen.matchesExactly(preview))
    }

    @Test func lateEditorPreviewDoesNotReplaceAnotherConversation() async throws {
        let draft = sample.draft
        let state = sample.state([draft])
        var release: CheckedContinuation<CodePreview, Never>?
        let code = CodeReader(sample.review, service: .init(
            load: { state },
            change: { _ in state },
            preview: { _ in await withCheckedContinuation { release = $0 } },
        ))
        await code.refresh()
        code.edit(draft.anchor, thread: draft.threadID, saved: draft)
        let editor = try #require(code.editors.values.first)
        code.preview(from: editor)
        try await waitForAsync { release != nil }
        code.path = [.thread("another")]
        release?.resume(returning: sample.preview([draft]))
        try await waitForAsync { !code.busy }
        #expect(code.path == [.thread("another")])
        #expect(code.selected.isEmpty)
    }

    @Test func refreshAndPreviewNeverSubmit() async throws {
        let draft = sample.draft
        let state = sample.state([draft])
        let preview = sample.preview([draft])
        var writes = [CodeOperation]()
        let code = CodeReader(
            sample.review,
            service: .init(
                load: { state },
                change: { operation in writes.append(operation); return state },
                preview: { _ in preview },
            ),
        )
        await code.refresh()
        code.selected = [draft.version]
        code.preview()
        try await waitForAsync { !code.busy }
        #expect(writes.isEmpty)
        guard case let .preview(id, frozen) = code.path.last else {
            Issue.record("Missing frozen preview")
            return
        }
        #expect(try frozen.matchesExactly(preview))
        code.perform(.submit(id, frozen))
        try await waitForAsync { !code.busy }
        #expect(writes.count == 1)
    }
}

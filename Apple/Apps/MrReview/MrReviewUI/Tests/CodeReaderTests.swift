import Foundation
import MrReviewAPI
import MrReviewCore
@testable import MrReviewUI
import Observation
import SwiftUI
import TestHostSupport
import Testing
import UIKit

@MainActor
struct CodeReaderTests {
    let sample = CodeExample()

    @Test func replyUsesThreadAndFileButKeepsItsLineForDisplay() throws {
        let reader = PullReader(sample.review, discussion: sample.service)
        let code = try #require(reader.code)
        let hunk = "@@ -9,2 +9,2 @@\n context\n-old\n+new"
        let thread = sample.conversation("thread", quote: hunk)
        code.state = sample.state([], threads: [thread])
        let display = try #require(code.anchor(for: thread))
        let target = try #require(reader.replyAnchor(for: thread))
        #expect(display.quote == hunk)
        #expect(display.lines == 10 ... 10)
        #expect(target == reader.codeAnchor(PullRuleExample().patch.file))
        let draft = CodeDraft(
            id: UUID(),
            version: UUID(),
            parent: nil,
            anchor: target,
            threadID: thread.id,
            body: "Keep this inline",
            includesAgentText: false,
        )
        code.state = sample.state([draft], threads: [thread])
        let marks = try #require(code.marks[target.target.fileID])
        #expect(marks.count == 2)
        #expect(marks.allSatisfy { $0.position?.line == 10 })
        #expect(code.marks[header: target.target.fileID].isEmpty)
        let captured = [thread]
        code.state = sample.state([draft], threads: [sample.conversation("other")])
        #expect(code.displayAnchor(for: draft, in: code.feedback?.threads ?? []) == nil)
        #expect(code.displayAnchor(for: draft, in: captured) == display)
    }

    @Test func inlineQuotesNormalizeCRLFAndPreserveSpacesAndSide() throws {
        let reader = PullReader(sample.review, discussion: sample.service)
        let file = PullRuleExample().patch.file
        reader.display(PullPatch(file: file, lines: [
            .init(kind: .context, old: 9, new: 9, text: " context \r"),
            .init(kind: .deletion, old: 10, new: nil, text: "old\r"),
            .init(kind: .addition, old: nil, new: 10, text: "new\r"),
        ], issue: nil))
        let before = try #require(reader.codeAnchor(file, side: .old, lines: 9 ... 10))
        let after = try #require(reader.codeAnchor(file, side: .new, lines: 9 ... 10))
        #expect(before.quote == " context \nold")
        #expect(before.commit == sample.review.diff.mergeBase)
        #expect(after.quote == " context \nnew")
        #expect(after.commit == sample.review.diff.head)
    }

    @Test func onlyARefusedLegacyReplyOffersSavingTheRepairedTarget() throws {
        let draft = sample.draft
        var service = sample.service
        service.refusal = { _ in .refused(.changed) }
        let code = CodeReader(sample.review, service: service)
        code.state = sample.state([draft])
        code.edit(draft.anchor, thread: draft.threadID, saved: draft)
        let synced = try #require(code.editors.values.first)
        #expect(!synced.canSave)
        code.cancel(synced)

        code.state = sample.state([draft], unsynced: [draft.version])
        code.edit(draft.anchor, thread: draft.threadID, saved: draft)
        let editor = try #require(code.editors.values.first)
        #expect(editor.canSave)
        #expect(editor.text == draft.body)
        #expect(editor.thread == draft.threadID)
        #expect(editor.saved == draft)
        #expect(editor.anchor == code.replyAnchor(for: sample.thread))
        editor.text = String(repeating: "é", count: 30001)
        #expect(!editor.canSave)
        #expect(editor.validation == .bodyTooLong)
        editor.text.removeLast()
        #expect(editor.canSave)
    }

    @Test func discussionKeepsDraftSelectionWhileReadingItsThread() async throws {
        let reader = PullReader(sample.review, discussion: sample.service)
        let code = try #require(reader.code)
        let draft = sample.draft
        code.state = sample.state([draft])
        code.open()
        let navigation = ReviewNavigation()
        navigation.selection = .pull(sample.scope.id)
        navigation.columns.appeared(UUID(), panel: .code(reader, code))
        let host = UIHostingController(rootView: ReviewSplit(navigation: navigation) {
            Text("Library")
        } detail: {
            Text("Diff")
        }.frame(width: 390).reviewRoot())
        try await show(host) { _ in
            let window = try #require(host.view.window)
            @MainActor func press(_ name: String) async throws {
                try await activateHostedButton(name, in: window) { $0.contains(name) }
            }
            try await press("Private drafts")
            try await press("Include in preview")
            #expect(code.selected == [draft.version])
            try await press("Will this affect existing snapshots?")
            try await waitForHostedState("Read existing thread", in: window) {
                code.path == [.thread(sample.thread.id)] && navigation.focus == .thread
            }
            navigation.visit(.discussion)
            #expect(navigation.focus == .discussion)
            try await press("Will this affect existing snapshots?")
            try await waitForHostedState("Reveal parked thread", in: window) {
                navigation.focus == .thread
            }
            try await press("Back")
            try await waitForHostedState("Return to drafts", in: window) { code.path.isEmpty }
            try await press("Edit reply")
            try await waitForHostedState("Edit the same version", in: window) {
                guard case let .editor(id) = code.path.last else { return false }
                return code.editors[id]?.saved?.version == draft.version
            }
            #expect(code.selected == [draft.version])
            #expect(code.presented)
        }
    }

    @Test func switchingThreadsParksUnsentTextAndReopeningTheSameThreadKeepsItsReply() throws {
        let reader = PullReader(sample.review, discussion: sample.service)
        let code = try #require(reader.code)
        let navigation = ReviewNavigation()
        navigation.selection = .pull(sample.scope.id)
        navigation.columns.appeared(UUID(), panel: .code(reader, code))
        code.state = sample.state([], threads: [sample.thread, sample.conversation("other")])
        code.open(.thread(sample.thread.id))
        code.edit(sample.anchor, thread: sample.thread.id)
        let editor = try #require(code.editors.values.first)
        editor.text = "Are the screenshots current?"
        navigation.visit(.discussion)
        code.open(.thread(sample.thread.id))
        #expect(navigation.focus == .thread)
        #expect(code.replyPath == [.editor(editor.id)])
        code.open(.thread("other"))
        #expect(code.threadCardID == "other")
        #expect(code.replyPath.isEmpty)
        #expect(code.hasPendingEdits)
        code.closeThread()
        #expect(navigation.focus == .discussion)
        code.resumePendingEdit()
        #expect(code.listPath == [.editor(editor.id)])
        #expect(editor.text == "Are the screenshots current?")
    }

    @Test func indexActionsReplaceAParkedThreadInsteadOfOpeningBehindTheList() async throws {
        let draft = sample.draft
        let state = sample.state([draft])
        let preview = sample.preview([draft])
        let reader = PullReader(sample.review, discussion: .init(
            load: { .current(state) },
            change: { _ in state },
            preview: { _ in preview },
        ))
        let code = try #require(reader.code)
        code.state = state
        let navigation = ReviewNavigation()
        navigation.selection = .pull(sample.scope.id)
        navigation.columns.appeared(UUID(), panel: .code(reader, code))
        code.open(.thread(sample.thread.id))
        navigation.visit(.discussion)
        code.selected = [draft.version]
        code.preview()
        try await waitForAsync { !code.busy }
        #expect(navigation.focus == .discussion)
        guard case .preview = code.listPath.last else {
            Issue.record("Expected the preview on the visible Discussion card")
            return
        }
        code.open(.thread(sample.thread.id))
        navigation.visit(.discussion)
        let question = CodeReader.Page.exchange(UUID())
        code.open(question)
        #expect(navigation.focus == .discussion)
        #expect(code.listPath == [question])
    }

    @Test func threadOnlyEditsRepliesForTheCurrentComparison() {
        let current = sample.draft
        let target = current.anchor.target
        let previous = CodeDraft(id: UUID(), version: UUID(), parent: nil, anchor: CodeAnchor(
            target: PullRead(
                id: target.id,
                registration: target.registration,
                comparison: "previous",
                fileID: target.fileID,
            ),
            commit: "old",
            path: current.anchor.path,
            side: current.anchor.side,
            lines: current.anchor.lines,
            quote: current.anchor.quote,
        ), threadID: current.threadID, body: "Old proposal", includesAgentText: false)
        let code = CodeReader(sample.review, service: sample.service)
        code.state = sample.state([current, previous])
        #expect(code.replies(to: sample.thread.id) == [current])
        #expect(code.drafts == [current, previous])
    }

    @Test func keyboardFollowsTheDisplayedThreadOrderFromAClosedDiscussion() throws {
        let reader = PullReader(sample.review, discussion: sample.service)
        let code = try #require(reader.code)
        let reply = CodeMessage(
            id: "reply",
            author: "Alex",
            mine: false,
            body: "New reply",
            url: sample.scope.id.url,
            updated: "2026-12-14T20:00:00Z",
            reviewID: nil,
            replyTo: "first",
            state: nil,
        )
        code.state = sample.state([], threads: [
            sample.conversation("closed", resolved: true),
            sample.conversation("older"),
            sample.conversation("newer", replies: [reply]),
        ])
        for id in ["newer", "older", "closed"] {
            ThreadCommands.pull(reader)?.next?()
            #expect(code.threadCardID == id)
        }
        ThreadCommands.pull(reader)?.previous?()
        #expect(code.threadCardID == "older")
        ThreadCommands.pull(reader)?.close?()
        #expect(!code.presented)
    }

    private func workspace(_ origin: CodeOrigin, questions: [CodeExchange] = []) -> CodeWorkspace {
        .init(
            drafts: [],
            origins: [origin],
            questions: questions,
            feedback: nil,
            issue: nil,
            submissions: [],
            actions: [],
        )
    }

    @Test func privateQuestionRequiresAChoiceWhenTheSoleConversationChanges() async throws {
        let original = CodeOrigin(id: "first", label: "PR conversation")
        let replacement = CodeOrigin(id: "second", label: original.label)
        var current = workspace(original)
        var sent = [CodeQuestion]()
        let code = CodeReader(sample.review, service: .init(
            load: { .current(current) },
            change: { operation in
                guard case let .ask(question) = operation else { throw CancellationError() }
                sent.append(question)
                if question.origin == original {
                    throw URLError(.timedOut)
                }
                return current
            },
            preview: { _ in throw CancellationError() },
        ))
        await code.refresh()
        code.open(.question(sample.anchor, nil))
        let draft = CodeQuestionDraft(code: code, anchor: sample.anchor, previous: nil)
        draft.text = "What changed?"
        draft.send()
        try await waitForAsync { !code.busy }
        current = workspace(replacement)
        draft.send()
        try await waitForAsync { !code.busy }
        #expect(sent.map(\.origin) == [original, original])
        #expect(Set(sent.map(\.id)).count == 1)
        #expect(draft.disconnected && !draft.canSend)
        draft.send()
        #expect(!code.busy)
        draft.origin = replacement
        draft.send()
        try await waitForAsync { !code.busy }
        let last = try #require(sent.last)
        #expect(sent.count == 3 && last.origin == replacement && last.id != sent.first?.id)
        #expect(last.text == "What changed?")
        #expect(code.path == [.exchange(last.id)])
    }

    @Test(arguments: [false, true])
    func latePrivateAnswerPreservesEditsAndReopenedQuestions(edit: Bool) async throws {
        let origin = CodeOrigin(id: "first", label: "PR conversation")
        var release: CheckedContinuation<Void, Never>?
        let code = CodeReader(sample.review, service: .init(
            load: { .current(workspace(origin)) },
            change: { operation in
                guard case let .ask(question) = operation else { throw CancellationError() }
                await withCheckedContinuation { release = $0 }
                return workspace(
                    origin,
                    questions: [.init(question: question, answer: "Yes", issue: nil)],
                )
            },
            preview: { _ in throw CancellationError() },
        ))
        await code.refresh()
        let page = CodeReader.Page.question(sample.anchor, nil)
        code.open(page)
        let draft = CodeQuestionDraft(code: code, anchor: sample.anchor, previous: nil)
        draft.text = "Ready?"
        draft.send()
        try await waitForAsync { release != nil }
        if edit {
            draft.text = "Another question"
        } else {
            code.path.removeLast()
            code.open(page)
        }
        release?.resume()
        try await waitForAsync { !code.busy }
        #expect(code.path == [page])
        #expect(code.state?.questions.first?.question.text == "Ready?")
        #expect(draft.text == (edit ? "Another question" : "Ready?"))
    }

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

    @Test func offlineReadDoesNotImplyUnconfirmedDelivery() async throws {
        let draft = sample.draft
        let workspace = sample.state([draft])
        var offline = true
        let code = CodeReader(sample.review, service: .init(
            load: { offline ? .offline(workspace, URLError(.timedOut)) : .current(workspace) },
            change: { _ in workspace },
            preview: { _ in throw CancellationError() },
        ))
        await code.refresh()
        code.selected = [draft.version]
        #expect(code.offline && code.attention == nil)
        #expect(!code.canPreview)
        try await code.change(.save(draft))
        #expect(code.offline)
        try await code.change(.reconcile(UUID()))
        #expect(!code.offline && code.canPreview)
        await code.refresh()
        #expect(code.offline)
        offline = false
        await code.refresh()
        #expect(!code.offline && code.issue == nil)
        #expect(code.canPreview)
    }

    @Test func refreshDuringOneWriteKeepsTheResultEvenIfTheReadFails() async throws {
        let draft = sample.draft
        let workspace = sample.state([draft])
        var release: CheckedContinuation<Void, Never>?
        var reads = 0
        let code = CodeReader(sample.review, service: .init(
            load: {
                reads += 1
                throw URLError(.timedOut)
            },
            change: { _ in
                await withCheckedContinuation { release = $0 }
                return workspace
            },
            preview: { _ in throw CancellationError() },
        ))
        let write = Task { try await code.change(.save(draft)) }
        try await waitForAsync { release != nil }
        await code.refresh()
        await code.refresh()
        #expect(reads == 0)
        release?.resume()
        try await write.value
        try await waitForAsync { code.offline }
        #expect(code.drafts.first?.version == draft.version)
        #expect(reads == 1)
    }

    @Test func unchangedDiscussionRecoversWithoutInvalidatingTheDiff() async {
        let initial = sample.state([sample.draft])
        var fail = false
        let code = CodeReader(sample.review, service: .init(
            load: {
                if fail {
                    throw CancellationError()
                }
                return .current(initial)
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

    @Test func saveStagesOnePrivateVersionAndCancelKeepsItSelected() async throws {
        var writes = [CodeDraft]()
        let reader = PullReader(sample.review, discussion: .init(
            load: { .current(sample.state([])) },
            change: { action in
                guard case let .save(value) = action else {
                    Issue.record("Editing should only stage a private draft")
                    throw CancellationError()
                }
                writes.append(value)
                return sample.state([value])
            },
            preview: { _ in
                Issue.record("Unsaved edits must not preview the previous version")
                throw CancellationError()
            },
        ))
        let code = try #require(reader.code)
        code.state = sample.state([])
        code.edit(sample.anchor)
        let editor = try #require(code.editors.values.first)
        editor.text = "  \n"
        #expect(!editor.canSave)
        editor.text = "Please"
        editor.text += " check this."
        #expect(!editor.saving)
        let host = UIHostingController(rootView: CodeDiscussionView(reader: reader, code: code)
            .frame(width: 340)
            .reviewRoot())
        try await show(host) { _ in
            let window = try #require(host.view.window)
            #expect(writes.isEmpty)
            try await activateHostedButton("Save draft", in: window) { $0 == "Save draft" }
            try await waitForHostedState("Show preview after saving", in: window) {
                hostedAccessibilityObjects(in: window).contains {
                    $0.accessibilityLabel == "Preview this draft"
                }
            }
            let draft = try #require(editor.saved)
            #expect(draft.body == "Please check this.")
            #expect(draft.threadID == nil)
            #expect(writes == [draft])
            #expect(!editor.canSave)
            #expect(code.canPreview(editor))

            code.selected = [draft.version]
            editor.text += " Actually, never mind."
            #expect(!code.canPreview(editor))
            #expect(!code.canPreview)
            code.preview(from: editor)
            code.preview()
            #expect(!code.busy)
            try await activateHostedButton("Cancel", in: window) { $0 == "Cancel" }
            try await waitForHostedState("Return to drafts", in: window) { code.path.isEmpty }
            #expect(code.drafts == [draft])
            #expect(code.selected == [draft.version])
            #expect(code.canPreview)
            #expect(writes == [draft])
            #expect(!code.hasPendingEdits)
        }
    }

    @Test func replyReopensTheLocalBufferAcrossDiscussionChangesUntilCancel() throws {
        let code = CodeReader(sample.review, service: sample.service)
        code.open(.thread(sample.thread.id))
        code.edit(sample.anchor, thread: sample.thread.id)
        let editor = try #require(code.editors.values.first)
        editor.text = "What if we"
        #expect(code.hasPendingEdits)
        code.path.removeLast()
        code.presented = false
        code.edit(sample.anchor, thread: sample.thread.id)
        code.edit(sample.anchor, thread: sample.thread.id)
        #expect(code.path == [.editor(editor.id)])
        #expect(code.editors.count == 1)
        #expect(code.editors[editor.id]?.text == "What if we")
        code.path = [.thread(sample.thread.id)]
        code.resumePendingEdit()
        code.cancel(editor)
        #expect(code.path == [.thread(sample.thread.id)])
        #expect(!code.hasPendingEdits)
        code.edit(sample.anchor, thread: sample.thread.id)
        #expect(code.editors.values.first?.text == "")
    }

    @Test func typingWithinAnUnsavedReplyLeavesTheReviewCloseGuardAlone() throws {
        let code = CodeReader(sample.review, service: sample.service)
        code.edit(sample.anchor, thread: sample.thread.id)
        let editor = try #require(code.editors.values.first)
        editor.text = "Please"
        #expect(code.hasPendingEdits)
        editor.text = ""
        #expect(!code.hasPendingEdits)
        editor.text = "Can we"
        withObservationTracking {
            _ = code.hasPendingEdits
        } onChange: { Issue.record("Typing invalidated the whole review") }
        editor.text += " check this?"
        #expect(code.hasPendingEdits)
    }

    @Test func saveFreezesOneVersionWithoutFollowingLaterTyping() async throws {
        var writes = [CodeDraft]()
        var release: CheckedContinuation<Void, Never>?
        let editor = CodeEditor(anchor: sample.anchor, thread: sample.thread.id, saved: nil) {
            writes.append($0)
            await withCheckedContinuation { release = $0 }
        }
        editor.text = "First"
        editor.save()
        editor.text = "Second"
        editor.save()
        try await waitForAsync { release != nil }
        release?.resume()
        try await waitForAsync { !editor.saving }
        #expect(writes.map(\.body) == ["First"])
        #expect(editor.saved?.threadID == sample.thread.id)
        #expect(editor.text == "Second")
        #expect(editor.canSave)
    }

    @Test func excerptPreservesOwnerTextAndAttributionThroughEditing() async throws {
        let draft = sample.draft
        var writes = [CodeDraft]()
        let editor = CodeEditor(anchor: draft.anchor, thread: draft.threadID, saved: draft) {
            writes.append($0)
        }
        editor.append("Just this sentence")
        #expect(!editor.saving)
        #expect(writes.isEmpty)
        editor.save()
        try await waitForAsync { !editor.saving }
        let first = try #require(writes.first)
        #expect(first.body == draft.body + "\n\nJust this sentence")
        #expect(first.parent == draft.version)
        editor.text += " with an edit"
        #expect(!editor.saving)
        editor.save()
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
        editor.save()
        try await waitForAsync { editor.failure != nil }
        editor.text = "Second"
        #expect(editor.changedSinceFailure)
        editor.save()
        try await waitForAsync { !editor.saving }
        try #require(writes.count == 2)
        #expect(writes[0] == writes[1])
        #expect(editor.canSave)
        editor.save()
        try await waitForAsync { !editor.saving }
        try #require(writes.count == 3)
        #expect(writes[2].parent == writes[0].version)
        #expect(writes[2].body == "Second")
    }

    @Test func editorPreviewRespectsOtherSelectionsAndStillNeedsExplicitSubmission() async throws {
        let draft = sample.draft, other = sample.draft
        let state = sample.state([draft, other])
        let preview = sample.preview([draft])
        var requests = [[UUID]]()
        let code = CodeReader(sample.review, service: .init(
            load: { .current(state) },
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

    @Test(arguments: [false, true])
    func lateEditorPreviewPreservesNewerEditsOrAnotherConversation(edit: Bool) async throws {
        let draft = sample.draft
        let state = sample.state([draft])
        var release: CheckedContinuation<CodePreview, Never>?
        let code = CodeReader(sample.review, service: .init(
            load: { .current(state) },
            change: { _ in state },
            preview: { _ in await withCheckedContinuation { release = $0 } },
        ))
        await code.refresh()
        code.edit(draft.anchor, thread: draft.threadID, saved: draft)
        let editor = try #require(code.editors.values.first)
        code.preview(from: editor)
        try await waitForAsync { release != nil }
        if edit {
            editor.text += " New thought"
        } else {
            code.path = [.thread("another")]
        }
        let expectedPath = code.path
        release?.resume(returning: sample.preview([draft]))
        try await waitForAsync { !code.busy }
        #expect(code.path == expectedPath)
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
                load: { .current(state) },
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

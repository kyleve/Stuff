import Foundation
import MrReviewAPI
@testable import MrReviewUI
import SwiftUI
import TestHostSupport
import Testing
import UIKit

@MainActor
struct InlineCommentsTests {
    let sample = CodeExample()
    let patch = PullRuleExample().patch

    @Test(arguments: [false, true])
    func onePlacementPerRangeAndSideEvenWhenRowsPair(split: Bool) throws {
        let reader = PullReader(sample.review, discussion: sample.service)
        reader.display(patch)
        let code = try #require(reader.code)
        let before = sample.conversation("before", side: .old, lines: 9 ... 10)
        let after = sample.conversation("after", lines: 9 ... 10)
        let file = sample.conversation("file", side: nil, lines: nil)
        let draft = sample.draft
        let old = try #require(reader.codeAnchor(patch.file, side: .old, lines: 9 ... 10))
        let note = CodeDraft(
            id: UUID(),
            version: UUID(),
            parent: nil,
            anchor: old,
            threadID: nil,
            body: "Before",
            includesAgentText: false,
        )
        code.state = sample.state([draft, note], threads: [file, before, after, sample.thread])
        let rows = PullRow.aligned(patch, split: split)
        let all = rows.flatMap { code.marks(in: $0) }
        #expect(all.count == 5)
        #expect(Set(all.map(\.id)).count == all.count)
        let nine = try #require(rows.first { $0.before?.old == 9 })
        let ids = code.marks(in: nine).map(\.id)
        #expect(ids.contains("thread-before"))
        #expect(ids.contains("draft-" + note.version.uuidString))
        #expect(ids.contains("thread-after") == split)
        #expect(code.marks[header: patch.file.id].map(\.id) == ["thread-file"])
        let ten = try #require(rows.first { $0.after?.new == 10 })
        #expect(code.marks(in: ten).map(\.id) == [
            "thread-thread",
            "draft-" + draft.version.uuidString,
        ])
    }

    @Test func neverPromoteUnplacedFeedbackToFileOrUnattachedRepliesToNewComments() {
        let code = CodeReader(sample.review, service: sample.service)
        let draft = sample.draft
        let outdated = sample.conversation("thread", outdated: true)
        let file = sample.conversation("file", side: nil, lines: nil, outdated: true)
        let rows = PullRow.aligned(patch, split: false)
        code.state = sample.state([draft], threads: [outdated, file])
        #expect(code.marks[patch.file.id]?.count == 3)
        #expect(code.marks[header: patch.file.id].isEmpty)
        #expect(rows.allSatisfy { code.marks(in: $0).isEmpty })
        code.state = sample.state([draft], threads: [sample.conversation("unrelated")])
        #expect(rows.flatMap { code.marks(in: $0) }.map(\.id) == ["thread-unrelated"])
        code.state = sample.state([draft])
        #expect(rows.flatMap { code.marks(in: $0) }.count == 2)
    }

    @Test func formattedTextPlacesOnlyTheDisplayedSideOnce() {
        let reader = PullReader(sample.review, discussion: sample.service)
        let section = reader.sections[0]
        let blocks: [ReviewBlock] = [
            .init(id: "a", kind: .paragraph, source: "Example", line: 9, endLine: 10),
            .init(id: "b", kind: .paragraph, source: "Next", line: 10, endLine: 11),
        ]
        let page = ReviewDocument(id: "page", path: "Example.md", title: "Title", blocks: blocks)
        section.document = PullMarkdown(page: page, source: "", links: [:], assets: [:])
        reader.code?.state = sample.state(
            [],
            threads: [sample.thread, sample.conversation("old", side: .old)],
        )
        #expect(reader.code?.marks(in: blocks[0], section: section).map(\.id) == ["thread-thread"])
        #expect(reader.code?.marks(in: blocks[1], section: section).isEmpty == true)
    }

    @Test func longThreadCannotStandInForItsOffscreenLine() async throws {
        let reader = PullReader(sample.review, discussion: sample.service)
        reader.display(patch)
        let code = try #require(reader.code)
        let replies: [CodeMessage] = (0 ..< 10).map { index in
            .init(
                id: "reply-\(index)",
                author: "Sam",
                mine: false,
                body: "A longer thread, reply \(index).",
                url: sample.scope.id.url,
                updated: "Today",
                reviewID: nil,
                replyTo: "first",
                state: nil,
            )
        }
        let thread = sample.conversation("thread", replies: replies)
        code.state = sample.state([], threads: [thread])
        let link = ReviewLink.pull(sample.scope.id, code.link(thread))
        let line = PullPosition(file: "lock", side: .new, line: 10)
        let host = UIHostingController(rootView: PullDocumentRows(
            reader: reader,
            patch: { _, _ in patch },
            image: { _, _ in Data() },
        ).frame(width: 360, height: 400).reviewRoot())
        try await show(host) { _ in
            code.open(.thread(thread.id))
            let view = try #require(hostedAccessibilityObjects(in: host.view)
                .compactMap { $0 as? PullCollectionView }.first)
            let item = try #require(reader.sections[0].entries.firstIndex { $0.id == line })
            let path = IndexPath(item: item, section: 1)
            view.scrollToItem(at: path, at: .top, animated: false)
            // The collection starts with estimates and installs measured rows
            // after the hosting views have laid out the conversation.
            try await waitForHostedState("Measure the thread", in: view) {
                reader.isVisible(line) && (reader.inlineHeights[line] ?? 0) > view.bounds.height &&
                    (view.layoutAttributesForItem(at: path)?.frame.height ?? 0) > view.bounds.height
            }
            view.scrollToItem(at: path, at: .top, animated: false)
            try await waitForHostedState("Show the source", in: view) {
                link.matches(reader.windowLink)
            }
            #expect(link.matches(reader.windowLink))
            #expect(reader.shows(sample.anchor))
            view.setContentOffset(
                .init(x: 0, y: view.contentSize.height - view.bounds.height),
                animated: false,
            )
            try await waitForHostedState("Scroll past the source", in: view) {
                reader.top == line && !link.matches(reader.windowLink)
            }
            #expect(reader.isVisible(line))
            #expect(!reader.shows(sample.anchor))
        }
    }

    @Test func readMessagesExpandResolvedAndReplyFromTheDiff() async throws {
        let reader = PullReader(sample.review, discussion: sample.service)
        reader.display(patch)
        let code = try #require(reader.code)
        let draft = sample.draft
        let answer = CodeMessage(
            id: "answer",
            author: "Sam",
            mine: false,
            body: "Second message.",
            url: sample.scope.id.url,
            updated: "Today",
            reviewID: nil,
            replyTo: "first",
            state: nil,
        )
        let thread = sample.conversation("thread", replies: [answer])
        let resolved = sample.conversation("done", resolved: true)
        code.state = sample.state([draft], threads: [thread, resolved])
        let entry = try #require(reader.sections[0].entries.first {
            if case let .line(row) = $0.kind {
                return row.after?.new == 10
            }
            return false
        })
        let host = UIHostingController(rootView: PullCellContent(
            reader: reader,
            entry: entry,
            image: { _, _ in Data() },
        )
        .frame(width: 370).reviewRoot())
        try await show(host) { _ in
            let window = try #require(host.view.window)
            @MainActor func messages() -> [String] {
                hostedAccessibilityObjects(in: window).compactMap(\.accessibilityLabel)
            }
            try await waitForHostedState("Both messages and the private reply", in: window) {
                messages().contains(answer.body) && messages().contains(draft.body)
            }
            let privateReplies = messages().filter { $0 == draft.body }
            #expect(privateReplies.count == 1)
            @MainActor func press(_ name: String) async throws {
                try await activateHostedButton(name, in: window) { $0 == name }
            }
            #expect(code.marks.expanded(thread))
            #expect(!code.marks.expanded(resolved))
            #expect(!code.presented)
            try await press("Edit reply")
            guard case let .editor(id) = code.path.last else {
                Issue.record("The saved reply did not open")
                return
            }
            #expect(code.editors[id]?.saved == draft)
            code.presented = false
            try await press("Reply")
            guard case let .editor(key) = code.path.last else {
                Issue.record("The inline reply did not open")
                return
            }
            #expect(code.editors[key]?.thread == thread.id)
            #expect(code.editors[key]?.saved == nil)
            code.presented = false
            try await press("Open thread")
            #expect(code.path == [.thread(thread.id)])
            code.presented = false
            try await activateHostedButton("Resolved", in: window) { $0.contains("Resolved") }
            #expect(code.marks.expanded(resolved))
            #expect(!code.presented)
        }
    }
}

import Foundation
import MrReviewAPI
@testable import MrReviewUI
import Testing

@MainActor
struct CodeDiscussionIndexTests {
    private let scope = CodeExample().scope

    @Test func reviewsDoNotRepeatThreadMessagesEvenWhenResolvedOrFiltered() {
        let start = message("start", "Please check the bounds.")
        let reply = message("reply", "Fixed the overflow.", replyTo: start.id)
        let other = message("other", "Please check the bounds.")
        let unplaced = message("unplaced", "Please check the bounds.")
        let review = CodeReview(
            summary: message("review", " \n", state: "COMMENTED"),
            commit: scope.head,
            messages: [start, reply, other, unplaced],
        )
        let index = index(
            threads: [
                thread("done", [start, reply], resolved: true),
                thread("open", [other]),
            ],
            reviews: [review],
            conversation: [unplaced],
        )
        #expect(index.open.map(\.id) == ["open"])
        #expect(index.resolved.map(\.id) == ["done"])
        #expect(index.activity == [unplaced])
        let matches = index.filtered(by: "overflow")
        #expect(matches.open.isEmpty)
        #expect(matches.resolved.first?.thread.messages == [start, reply])
        #expect(matches.activity.isEmpty)
    }

    @Test func decisionsSummariesAndUnplacedCommentsSurviveInActivityOrder() {
        let states = ["PENDING", "APPROVED", "CHANGES_REQUESTED", "DISMISSED"]
        let decisions = states.map { message($0, "", state: $0) }
        let summary = message("summary", "Good start.", state: "COMMENTED")
        let unplaced = message("orphan", "One more thing.", day: 2)
        let comment = message("comment", "Ready for review.", day: 3)
        let index = index(
            reviews: (decisions + [summary]).map {
                CodeReview(summary: $0, commit: scope.head, messages: [])
            } + [
                CodeReview(
                    summary: message("wrapper", "", state: "COMMENTED"),
                    commit: scope.head,
                    messages: [unplaced],
                ),
            ],
            conversation: [comment],
        )
        #expect(index.activity == [comment, unplaced] + decisions + [summary])
        #expect(index.filtered(by: " good START ").activity == [summary])
    }

    @Test func newestActivityWinsAndTiesKeepThreadOrder() throws {
        let opening = message("first", "**Question**\nCan we preserve the draft?")
        let reply = message("answer", "Yes, including **edits**.", day: 3, replyTo: opening.id)
        let tied = message("other", "**Important** changes", day: 3)
        let index = index(threads: [
            thread("older", [message("old", "Earlier.", day: 2)]),
            thread("active", [opening, reply]),
            thread("tied", [tied]),
        ])
        #expect(index.open.map(\.id) == ["active", "tied", "older"])
        let row = try #require(index.open.first)
        #expect(row.title == "Question")
        #expect(row.latest == reply)
        #expect(row.excerpt == reply.body)
        let ordinary = try #require(index.open.first { $0.id == "tied" })
        #expect(ordinary.title == "Reader.swift")
        #expect(ordinary.excerpt == tied.body)
    }

    @Test func screenshotPreviewKeepsTheChangeAndSearchIncludesTheWholeConversation() throws {
        let note = message("note", """
        **Pairing** · Simulator fixtures at 7f80a36a0. The fields sit beside the cover.

        [<img alt="Wide pairing" src="https://example.org/wide.png">](https://example.org)

        > _Posted by an AI agent on the repository owner's behalf._
        """)
        let reply = message(
            "reply",
            "Larger text ![Dark preview](https://example.org/dark.png)",
            author: "Taylor",
            replyTo: note.id,
        )
        let preview = index(threads: [thread("first", [note])])
        let row = try #require(preview.open.first)
        #expect(row.title == "Pairing")
        #expect(row.excerpt == "The fields sit beside the cover.")
        #expect(row.imageCount == 1)
        #expect(row.thread.messages.first?.body == note.body)

        let middle = message("middle", "How about contrast?", replyTo: note.id)
        let index = index(threads: [thread("first", [note, middle, reply])])
        #expect(index.filtered(by: "contrast").open.first?.excerpt == "Larger text")
        for term in ["wide pairing", "DARK preview", "taylor", "fields", "Sources/", "larger"] {
            let match = try #require(index.filtered(by: term).open.first)
            #expect(match.latest == reply)
            #expect(match.imageCount == 2)
        }
        #expect(index.filtered(by: "missing").open.isEmpty)
    }

    private func index(
        threads: [CodeThread] = [],
        reviews: [CodeReview] = [],
        conversation: [CodeMessage] = [],
    ) -> CodeDiscussionIndex {
        CodeDiscussionIndex(CodeFeedback(
            scope: scope,
            threads: threads,
            reviews: reviews,
            conversation: conversation,
            refreshed: .distantPast,
        ))
    }

    private func message(
        _ id: CodeMessage.ID,
        _ body: String,
        state: String? = nil,
        day: Int = 1,
        author: String = "Sam",
        replyTo: CodeMessage.ID? = nil,
    ) -> CodeMessage {
        CodeMessage(
            id: id,
            author: author,
            mine: false,
            body: body,
            url: scope.id.url,
            updated: "2026-12-0\(day)T09:00:00Z",
            reviewID: nil,
            replyTo: replyTo,
            state: state,
        )
    }

    private func thread(
        _ id: CodeThread.ID,
        _ messages: [CodeMessage],
        resolved: Bool = false,
    ) -> CodeThread {
        CodeThread(
            id: id,
            path: "Sources/Reader.swift",
            side: nil,
            startSide: nil,
            lines: nil,
            originalLines: nil,
            originalCommit: scope.head,
            quote: "",
            resolved: resolved,
            outdated: false,
            canReply: true,
            canResolve: !resolved,
            canReopen: resolved,
            messages: messages,
        )
    }
}

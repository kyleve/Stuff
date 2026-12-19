import Foundation
import MrReviewAPI
@testable import MrReviewUI
import Testing

@MainActor
struct DiscussionIndexTests {
    @Test func overlappingNotesKeepTheirOwnIdentityAndNeverTrustAReusedBlockID() throws {
        let fixture = DiscussionFixture()
        let original = try #require(fixture.value.threads.first)
        let note = GuidanceNote(
            id: "note",
            events: [],
            anchor: original.anchor,
            placement: original.placement,
        )
        let value = ReviewDiscussion(threads: [original], guidance: [note])
        let index = DiscussionIndex(value, digest: fixture.content.digest)
        let matches = index.items(page: fixture.page.path, blocks: [original.anchor.blockID])
        #expect(matches == [.thread(original.id), .note(note.id)])
        #expect(DiscussionIndex.countLabel(matches) == "1 thread, 1 note")
        #expect(DiscussionIndex(value, digest: "different").items(page: fixture.page.path).isEmpty)
        let page = ReviewDestination(
            reviewID: "review",
            pageID: fixture.page.id,
            revision: "later",
            from: "earlier",
        )
        for item in matches {
            let target = try #require(ReviewDestination(url: item.link(from: page)))
            #expect(DiscussionItem(link: target) == item)
            #expect(target.revision == "later" && target.from == "earlier")
        }
    }

    @Test func temporaryRevealRestoresTheOriginalGapOnReturn() {
        let fixture = DiscussionFixture()
        let reader = fixture.reader()
        let page = fixture.page
        let second = ReviewDocument(
            id: "other",
            path: "other.md",
            title: "Other",
            blocks: page.blocks,
        )
        let content = ReviewContent(
            digest: fixture.content.digest,
            pages: [page, second],
            focus: [.init(
                id: "focus",
                reason: "Read this",
                pageID: second.id,
                blockIDs: ["save"],
            )],
            assets: [],
        )
        let state = ReaderState(content: content, page: second)
        reader.model.displayed = DisplayedReview(reader: state, revision: nil)
        state.top = "save"
        state.toggleFocus()
        let before = state.position
        reader.open(.thread("thread"), reveal: true)
        #expect(state.page.id == page.id)
        #expect(state.rows.first { $0.id == "save" }?.omitted.isEmpty == true)
        reader.returnToReading()
        #expect(state.position == before)
        state.show(.init(page: page.id, block: "title"))
        #expect(state.rows.contains { $0.omitted.contains("save") })
    }

    @Test func pageFilterIncludesInheritedGuidanceAndKeepsTheEffectiveScopeDuringAProposal() {
        func event(_ scope: GuidanceScope, id: String) -> DiscussionEvent {
            .init(
                id: id,
                actor: .agent("Planner"),
                timestamp: "today",
                action: .guide(
                    anchor: nil,
                    body: "Use the cache",
                    kind: .requirement,
                    scope: scope,
                ),
            )
        }
        let active = event(.page("first"), id: "one")
        let proposal = event(.page("second"), id: "two")
        let note = GuidanceNote(
            id: "note",
            events: [active, proposal],
            effective: active,
            proposal: proposal,
        )
        #expect(GuidanceFilter(page: "first", state: .active).matches(note))
        #expect(GuidanceFilter(page: "second", state: .proposed).matches(note))
        #expect(!GuidanceFilter(page: "other").matches(note))
        let inherited = event(.series, id: "series")
        #expect(GuidanceFilter(page: "other").matches(.init(
            id: "global",
            events: [inherited],
            effective: inherited,
        )))
    }
}

import Foundation
import MrReviewAPI
import Testing

@Test func existing0013InboxPagesHaveUnknownRefreshState() throws {
    let saved = Data("""
    {
        "revision": "one",
        "rows": [],
        "refreshed": 0,
        "issues": [],
        "emptySelection": false,
        "baselinePending": true,
        "pendingDiscussions": [{"repository": "owner/Repo", "number": 17}]
    }
    """.utf8)
    let page = try JSONDecoder().decode(InboxPage.self, from: saved)
    #expect(page.refreshing == nil)
    #expect(page.supportsOpenReceipts == nil)
    #expect(page.pendingDiscussions == [PullID(repository: "owner/Repo", number: 17)])
}

@Test func readingAPullResourceCannotAcknowledgeTheReview() throws {
    let pull = PullID(repository: "sample/Books", number: 715)
    let request = InboxRequest.opened(InboxOpen(pull: pull, registration: UUID()))
    #expect(ReadResource(.inbox(request)) == nil)
    #expect(ReadResource(.open(pull)) != nil)
    let retry = try JSONDecoder().decode(InboxRequest.self, from: JSONEncoder().encode(request))
    #expect(retry == request)
}

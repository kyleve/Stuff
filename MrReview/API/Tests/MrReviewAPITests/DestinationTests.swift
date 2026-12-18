import Foundation
import MrReviewAPI
import Testing

@Test func preservesPinnedAndDraftDestinations() {
    let pinned = ReviewDestination(
        reviewID: "r7",
        pageID: "p2",
        revision: "002",
        from: "001",
        thread: "t7",
    )
    #expect(pinned.url.absoluteString == "mrreview://plan/r7/p2?revision=002&from=001&thread=t7")
    let draft = ReviewDestination(
        reviewID: "r7",
        pageID: "p2",
        section: "Notes & 費用",
        digest: "abc",
    )
    let note = ReviewDestination(reviewID: "r7", pageID: "p2", note: "g4")
    #expect(note.url.absoluteString == "mrreview://plan/r7/p2?note=g4")
    for target in [draft, pinned, note] {
        #expect(ReviewDestination(url: target.url) == target)
    }
}

@Test(arguments: [
    "https://plan/r/p",
    "mrreview://user@plan/r/p",
    "mrreview://plan:99/r/p",
    "mrreview://plan/r/p?host=localhost",
    "mrreview://plan/r/p?from=a&from=b",
    "mrreview://plan/r/%2E%2E",
    "mrreview://plan/r/a%2Fb",
    "mrreview://plan/r//p",
    "mrreview://plan/r/p#anchor",
    "mrreview://plan/r/p?revision=a&digest=b",
    "mrreview://plan/r/p?command=record",
    "mrreview://plan/r/p?thread=",
    "mrreview://plan/r/p?note=n&thread=t",
    "mrreview://plan/r/p?note=n&note=m",
])
func rejectsAmbiguousOrPrivilegedLinks(_ raw: String) throws {
    let url = try #require(URL(string: raw))
    #expect(ReviewDestination(url: url) == nil)
}

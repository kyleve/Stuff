import Foundation
import MrReviewAPI
import Testing

@Test func pullLinksKeepTheirScopeAndRejectOtherAuthorities() throws {
    let id = PullID(repository: "owner/Repo", number: 17)
    #expect(PullID(url: id.url) == id)
    #expect(PullID(url: id.appURL) == id)
    #expect(PullID(url: id.url.appending(path: "files")) == id)
    let destination = PullDestination(
        id: id,
        registration: UUID(),
        comparison: "version",
        fileID: "file",
        side: .old,
        lines: 4 ... 8,
    )
    #expect(PullDestination(url: destination.url) == destination)
    #expect(PullID(url: destination.url) == nil)
    for text in [
        "https://github.com.example/owner/Repo/pull/17",
        "https://user@github.com/owner/Repo/pull/17",
        "mrreview://pr/owner/%2fRepo/17",
        "mrreview://pr/owner/Repo/0",
        "mrreview://pr/owner/Repo/17?extra=1",
        destination.url.absoluteString + "&file=duplicate",
        destination.url.absoluteString.replacingOccurrences(of: "4-8", with: "8-4"),
    ] {
        let route = try #require(URL(string: text))
        #expect(PullID(url: route) == nil)
        #expect(PullDestination(url: route) == nil)
    }
}

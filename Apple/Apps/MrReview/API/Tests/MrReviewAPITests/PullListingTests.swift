import Foundation
import MrReviewAPI
import Testing

@Test func listingDetailsPreserveOlderListingsAndPinnedSummaryBytes() throws {
    let saved = Data("""
    {
        "repository": {
            "id": "repo", "name": "owner/App", "account": "reviewer",
            "registration": "2B10F178-24F8-426D-871F-A85233A7C68E"
        },
        "pulls": [{
            "id": {"repository": "owner/App", "number": 17},
            "title": "Preview", "baseRef": "main", "headRef": "preview",
            "base": "a", "head": "b", "draft": false, "state": "OPEN", "bodyDigest": "d"
        }],
        "denied": false
    }
    """.utf8)
    let previous = try JSONDecoder().decode(PullListing.self, from: saved)
    #expect(previous.details == nil)
    let details = PullListDetails(
        changes: PullChangeCounts(
            categories: [],
            total: PullChangeCount(category: "Total", files: 3, additions: 10, deletions: 7),
        ),
        stack: [15, 17],
        focus: ["Retry after reconnect"],
        focusCount: 9,
    )
    let listing = PullListing(
        repository: previous.repository,
        pulls: previous.pulls,
        issue: nil,
        details: [17: details],
    )
    let bytes = try JSONEncoder().encode(listing)
    let decoded = try JSONDecoder().decode(PullListing.self, from: bytes)
    #expect(decoded.details?[17] == details)
    #expect(decoded.details?[17]?.changes?.total.binary == nil)

    // Pinned comparisons include the serialized summary. Old clients should
    // still read those same bytes without learning about listing details.
    struct LegacyListing: Decodable {
        let pulls: [PullSummary]
    }
    let legacy = try JSONDecoder().decode(LegacyListing.self, from: bytes)
    let fields = try #require(JSONSerialization.jsonObject(with: saved) as? [String: Any])
    let original = try #require(fields["pulls"])
    let expected = try JSONSerialization.data(withJSONObject: original, options: .sortedKeys)
    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    #expect(try encoder.encode(legacy.pulls) == expected)
}

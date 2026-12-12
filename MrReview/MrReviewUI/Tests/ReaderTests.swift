import Foundation
import MrReviewAPI
@testable import MrReviewUI
import Testing

@MainActor
struct ReaderTests {
    @Test func invalidLinkDoesNotReplaceSelection() throws {
        let navigation = ReviewNavigation()
        navigation.selection = .plan("first")
        try navigation.open(#require(URL(string: "mrreview://plan/other/page?host=untrusted")))
        #expect(navigation.selection == .plan("first"))
        #expect(navigation.message != nil)
    }
}

extension ReaderTests {
    @Test func pageWidthIncludesAllSectionsButEachHeadingRemainsReachable() throws {
        let pages = [
            ReviewDocument(id: "a", path: "a.md", title: "First", blocks: [
                .init(id: "start", kind: .heading, source: "aa", line: 1, endLine: 1, level: 1),
                .init(id: "next", kind: .heading, source: "bbbbbb", line: 2, endLine: 2, level: 2),
            ]),
            ReviewDocument(id: "b", path: "b.md", title: "Second", blocks: [
                .init(id: "last", kind: .paragraph, source: "cccccccc", line: 1, endLine: 1),
            ]),
        ]
        let map = PlanMap(pages).map
        #expect(map.groups == [0 ..< 2, 2 ..< 3])
        let x = map.location(1, fraction: 0.5)
        let i = try #require(map.index(x))
        #expect(map.stops[i].id == Passage(page: "a", block: "next"))
        #expect(map.position(i) == "Page 1/2 · Section 2/2")
        #expect(map.fraction(x, in: map.groups[map.groupIndex[i]]) == 0.625)
        #expect(map.localPosition(i, fraction: 0.5) == 0.625)
        #expect(map.sectionTicks(i) == [0.25])
        #expect(map.localPosition(2, fraction: 0) == 0)
        #expect(map.sectionTicks(2).isEmpty)
        #expect(map.fraction(x, in: i ..< i + 1) == 0.5)
        #expect(map.index(0.5) == 2)
        #expect(map.position(2) == "Page 2/2")
    }
}

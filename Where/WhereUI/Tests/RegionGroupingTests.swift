import RegionKit
import Testing
@testable import WhereUI

/// The shared partition behind both region-selection surfaces.
struct RegionGroupingTests {
    private func region(_ id: String) throws -> Region {
        try #require(Region(rawValue: id))
    }

    @Test func partitionsPrimaryUsedAndOther() throws {
        let texas = try region("us-TX")
        let florida = try region("us-FL")
        let grouping = RegionGrouping(
            available: [.california, .newYork, texas, florida, .other],
            primary: [.california, .newYork],
            suggested: [texas, .other],
        )
        // Primary keeps its given (pick) order; the rest follow `available`.
        #expect(grouping.primary == [.california, .newYork])
        // `.other` is excluded from used-this-year even when present.
        #expect(grouping.suggested == [texas])
        #expect(grouping.other == [florida, .other])
    }

    @Test func primaryTakesPrecedenceOverUsedThisYear() throws {
        let texas = try region("us-TX")
        let grouping = RegionGrouping(
            available: [.california, texas, .other],
            primary: [.california],
            suggested: [.california, texas],
        )
        #expect(grouping.primary == [.california])
        #expect(grouping.suggested == [texas])
        #expect(grouping.other == [.other])
    }

    @Test func primaryIsFilteredToAvailableAndKeepsOrder() throws {
        let texas = try region("us-TX")
        let grouping = RegionGrouping(
            available: [.california, .newYork, texas],
            // NY first, then a region not offered (dropped), then CA.
            primary: [.newYork, .ontario, .california],
            suggested: [],
        )
        #expect(grouping.primary == [.newYork, .california])
        #expect(grouping.other == [texas])
    }

    @Test func flagsWhenNothingPrecedesOther() {
        let empty = RegionGrouping(available: [.california], primary: [], suggested: [])
        #expect(empty.hasNoGroupsBeforeOther)

        let withPrimary = RegionGrouping(
            available: [.california],
            primary: [.california],
            suggested: [],
        )
        #expect(!withPrimary.hasNoGroupsBeforeOther)
    }
}

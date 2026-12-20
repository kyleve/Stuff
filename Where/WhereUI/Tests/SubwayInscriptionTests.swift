import Testing
@testable import WhereUI

struct SubwayInscriptionTests {
    @Test func regionNamesUseStationTypeSpacingAndCase() throws {
        let line = try #require(SubwayInscription("New York"))
        #expect(line.width == 106)
        #expect(line.letters.map(\.origin.x) == [0, 14, 26, 44, 51, 66, 80, 94])
        #expect(line.letters.first?.glyph.pieces == INDGlyph("N", seed: 7397)?.pieces)
    }

    @Test func longNamesBreakAtTheMostBalancedWordBoundary() throws {
        let name = try #require(SubwayInscription("Newfoundland and Labrador"))
        let pair = try #require(name.balanced())
        let first = pair.letters.filter { $0.origin.y == 0 }
        #expect(first.count == "Newfoundland".count)
        #expect(pair.letters.count == name.letters.count - 1)
        #expect(pair.width < name.width)
        #expect(pair.letters
            .allSatisfy { $0.origin.x >= 0 && $0.origin.x + $0.glyph.width <= pair.width })
        #expect(SubwayInscription("Massachusetts")?.balanced() == nil)
    }

    @Test func incompleteNamesRequireNativeText() {
        #expect(SubwayInscription("Côte d’Ivoire") == nil)
        #expect(SubwayInscription("New 東京") == nil)
        #expect(SubwayInscription("St. John’s") != nil)
    }
}

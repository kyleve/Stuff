import Foundation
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

    @Test func aTallerCardExtendsTheSameGridBelowTheName() throws {
        let name = try #require(SubwayInscription("California"))
        func grid(height: CGFloat) -> SubwayGrid {
            SubwayGrid(size: CGSize(width: 300, height: height), letterPitch: 3, inscription: name)
        }
        let short = grid(height: 170)
        let tall = grid(height: 255)
        #expect(short.pitch == 300 / name.tabletWidth)
        #expect(tall.origin == short.origin)
        #expect(tall.pitch == short.pitch)
        #expect(tall.columns == short.columns)
        #expect(tall.rows > short.rows)
        #expect(tall.origin.y + CGFloat(tall.rows) * tall.pitch >= 255)

        let track = tall.aligned(CGRect(x: 13, y: 219, width: 274, height: 9))
        for x in [track.minX, track.maxX] {
            let column = (x - tall.origin.x) / tall.pitch
            #expect(abs(column - column.rounded()) < 0.0001)
        }
        for y in [track.minY, track.maxY] {
            let row = (y - tall.origin.y) / tall.pitch
            #expect(abs(row - row.rounded()) < 0.0001)
        }
    }

    @Test func arabicIndicNumeralsRequireNativeText() {
        let latin = WhereFormat.dayNumber(148, locale: Locale(identifier: "en_US"))
        let arabic = WhereFormat.dayNumber(148, locale: Locale(identifier: "ar_EG@numbers=arab"))
        #expect(SubwayInscription(latin)?.letters.count == 3)
        #expect(arabic == "١٤٨")
        #expect(SubwayInscription(arabic) == nil)
    }
}

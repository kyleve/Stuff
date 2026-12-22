import CoreGraphics
import Testing
@testable import WhereUI

struct INDGlyphTests {
    @Test func stationTypeAlphabetProducesFiniteTiles() throws {
        for character in "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 .,'-&!/·" {
            let glyph = try #require(INDGlyph(character, seed: 1), "\(character)")
            #expect(glyph.width > 0)
            #expect(glyph.pieces.isEmpty == (character == " "))
            #expect(glyph.pieces.allSatisfy { polygon in
                polygon.count >= 3 && polygon.allSatisfy { $0.x.isFinite && $0.y.isFinite }
            })
        }
        #expect(INDGlyph("東", seed: 1) == nil)
    }

    @Test func curvedStrokesMatchStationTypeAndMeetAtSharedJoints() throws {
        // First letter of STATION in SubwayMosaic/src/lines.ts, in units of indPitch.
        let glyph = try #require(INDGlyph("S", seed: 7402))
        let tiles = glyph.pieces
        try #require(tiles.count == 87 && tiles.allSatisfy { $0.count == 4 })
        #expect(abs(tiles[0][1].x - 8.46562913668) < 1e-9)
        #expect(abs(tiles[0][1].y - 0.77979560133) < 1e-9)

        // The stroke is three tiles across. Each new course starts on the
        // previous course's trailing edge, including between the three bends.
        for (previous, next) in zip(tiles, tiles.dropFirst(3)) {
            #expect(previous[1] == next[0])
            #expect(previous[2] == next[3])
        }
    }
}

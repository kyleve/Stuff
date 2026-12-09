import SwiftUI
import Testing
@testable import WhereUI

struct RegionArtworkTransformTests {
    @Test func wideIslandGroupsFitInsideTheStandardCard() throws {
        let path = Path(CGRect(x: 0, y: 0, width: 300, height: 100))
        let style = try #require(WhereStylesheet.default.card.regular.regionShape?.watermark)
        let size = CGSize(width: 320, height: 180)
        let transform = try #require(RegionArtworkTransform(path: path, size: size, style: style))
        let bounds = path.boundingRect.offsetBy(
            dx: transform.translation.x,
            dy: transform.translation.y,
        )
        #expect(bounds.minX * transform.scale >= 0)
        #expect(bounds.maxX * transform.scale <= size.width)
    }

    @Test func fitsAndCentersProjectedGeometryUsingTheArtworkSpec() throws {
        let path = Path { $0.addRect(CGRect(x: 0, y: 0, width: 100, height: 50)) }
        let style = try #require(WhereStylesheet.default.card.regular.regionShape?.watermark)
        let transform = try #require(RegionArtworkTransform(
            path: path,
            size: CGSize(width: 320, height: 180),
            style: style,
        ))

        let expectedScale = min(320 * style.extent.width / 100, 180 * style.extent.height / 50)
            * style.scale
        #expect(abs(transform.scale - expectedScale) < 0.0001)
        #expect(abs(transform.translation.x - (320 * style.center.x / expectedScale - 50)) < 0.0001)
        #expect(abs(transform.translation.y - (180 * style.center.y / expectedScale - 25)) < 0.0001)
    }
}

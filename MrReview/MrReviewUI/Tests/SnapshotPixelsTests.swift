import Foundation
@testable import MrReviewUI
import Testing
import UIKit

struct SnapshotPixelsTests {
    @Test func comparesAlphaAtNativeSizeAndSeparatesMissingPixels() throws {
        let old = SnapshotPixels(
            width: 2,
            height: 1,
            rgba: Data([0, 0, 0, 0, 0, 0, 255, 255, 0, 0, 0, 0, 0, 0, 255, 255]),
        )
        let new = SnapshotPixels(
            width: 1,
            height: 2,
            rgba: Data([0, 0, 0, 0, 0, 0, 254, 255, 0, 0, 0, 0, 0, 0, 255, 255]),
        )
        let result = try new.difference(from: old)
        #expect(result.changed == 1)
        #expect(result.onlyBefore == 1)
        #expect(result.onlyAfter == 1)
        #expect(result.image.width == 2)
        #expect(result.image.height == 2)
        let equal = try new.difference(from: new)
        #expect(equal.changed == 0)
        #expect(equal.onlyAfter == 0)
    }

    @MainActor @Test func decodedPNGPreservesOrientation() throws {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let data = UIGraphicsImageRenderer(size: .init(width: 1, height: 2), format: format)
            .pngData { renderer in
                UIColor.red.setFill()
                renderer.fill(CGRect(x: 0, y: 0, width: 1, height: 1))
            }
        let decoded = try SnapshotPixels(data)
        #expect(decoded.rgba.first == 255)
        #expect(decoded.rgba.suffix(8).allSatisfy { $0 == 0 })
        let roundTrip = try SnapshotPixels(#require(UIImage(cgImage: decoded.image()).pngData()))
        #expect(roundTrip.rgba == decoded.rgba)
    }

    @Test func distinguishesLowAlphaOrReportsDecoderRoundingAndIgnoresInvisibleRGB() throws {
        /// Single-pixel sRGB PNGs with straight red 10 or 11, green and blue
        /// zero, and the same alpha within each pair.
        func png(_ encoded: String) throws -> SnapshotPixels {
            try SnapshotPixels(#require(Data(base64Encoded: encoded)))
        }
        let a =
            try png(
                "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAAAXNSR0IArs4c6QAAAA1JREFUeJxj4GJgYAQAAC4ADLw9820AAAAASUVORK5CYII=",
            )
        let b =
            try png(
                "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAAAXNSR0IArs4c6QAAAA1JREFUeJxj4GZgYAQAADIADYPqyOMAAAAASUVORK5CYII=",
            )
        let invisibleA =
            try png(
                "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAAAXNSR0IArs4c6QAAAA1JREFUeJxj4GJgYAAAAC0AC7uOmoEAAAAASUVORK5CYII=",
            )
        let invisibleB =
            try png(
                "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAAAXNSR0IArs4c6QAAAA1JREFUeJxj4GZgYAAAADEADG06BDoAAAAASUVORK5CYII=",
            )
        let visible = try a.difference(from: b)
        // ImageIO can deliver straight RGBA on macOS and rounded,
        // premultiplied channels for the same input on iOS.
        #expect(visible.changed == 1 || visible.matchingTranslucent)
        let invisible = try invisibleA.difference(from: invisibleB)
        #expect(invisible.changed == 0)
        #expect(!invisible.matchingTranslucent)
    }

    @Test func rejectsUnsupportedAndOversizedComparisons() {
        #expect(throws: SnapshotPixels.Failure.self) {
            try SnapshotPixels(Data("not an image".utf8))
        }
        #expect(throws: SnapshotPixels.Failure.self) { try SnapshotPixels.count(
            width: Int.max,
            height: Int.max,
        ) }
        #expect(throws: SnapshotPixels.Failure.self) { try SnapshotPixels.count(
            width: 8000,
            height: 8000,
        ) }
    }
}

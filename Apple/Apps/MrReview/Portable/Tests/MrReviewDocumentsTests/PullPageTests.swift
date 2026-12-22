import Foundation
import MrReviewDocuments
import Testing

struct PullPageTests {
    @Test func svgOnlyExposesItsOwnBytes() throws {
        let path = "illustrations/Flow Chart.SVG"
        let source = "<svg>\r\n<image href=\"other.svg\"/>\r\n</svg>\r\n"
        let page = try PullPage(path: path, bytes: Data(source.utf8))
        let document = page.document { _ in
            Issue.record("SVG must not resolve local links")
            return nil
        }
        #expect(document.source == source)
        #expect(document.page.path == path)
        #expect(document.page.title == "Flow Chart.SVG")
        #expect(document.page.blocks.map(\.kind) == [.figure])
        let figure = try #require(document.page.blocks.first)
        #expect(figure.text == "Flow Chart.SVG")
        #expect(figure.source == source)
        #expect(figure.line == 1 && figure.endLine == 3)
        let id = try #require(figure.assetID)
        #expect(document.assets == [id: path])
        let (bytes, metadata) = try page.asset(id: id) { _ in
            Issue.record("The pinned blob already supplies the figure")
            return Data()
        }
        #expect(bytes == Data(source.utf8))
        #expect(metadata.mediaType == "image/svg+xml")
        #expect(throws: DocumentError.self) {
            try page.asset(id: "unknown") { _ in Data() }
        }
    }

    @Test func svgRejectsBinaryOrOversizedSource() {
        for bytes in [Data([0xFF]), Data([0]), Data(repeating: 32, count: 2 * 1024 * 1024 + 1)] {
            #expect(throws: DocumentError.self) {
                try PullPage(path: "figure.svg", bytes: bytes)
            }
        }
    }
}

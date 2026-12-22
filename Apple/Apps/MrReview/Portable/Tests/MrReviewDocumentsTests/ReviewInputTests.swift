import Foundation
import MrReviewDocuments
import Testing

@Test func clearanceSourcesStayInsideTheCheckoutAndRespectFileLimits() throws {
    try withCheckout { fixture in
        let manager = FileManager.default
        let library = try PlanLibrary(root: fixture.root)
        let prefix = "Plans/\(fixture.name)/"
        #expect(try library.reviewSource(path: prefix + "README.md") == Data("# Sample\n".utf8))
        for path in [".git/HEAD", ".GIT/HEAD", "../outside", "/etc/hosts"] {
            #expect(throws: DocumentError.self) { try library.reviewSource(path: path) }
        }
        try manager.createSymbolicLink(
            at: fixture.root.appendingPathComponent("alias"),
            withDestinationURL: fixture.series,
        )
        try manager.createSymbolicLink(
            at: fixture.root.appendingPathComponent("link.md"),
            withDestinationURL: fixture.series.appendingPathComponent("README.md"),
        )
        for path in ["alias/README.md", "link.md"] {
            #expect(throws: DocumentError.self) { try library.reviewSource(path: path) }
        }
        try fixture.write("large", "")
        let large = try FileHandle(forWritingTo: fixture.series.appendingPathComponent("large"))
        try large.truncate(atOffset: 16 * 1024 * 1024 + 1)
        try large.close()
        #expect(throws: DocumentError.self) { try library.reviewSource(path: prefix + "large") }
    }
}

@Test func claimDiscoveryRejectsSymlinkedFoldersAndRecords() throws {
    try withCheckout { fixture in
        let manager = FileManager.default
        let library = try PlanLibrary(root: fixture.root)
        try library.inspectClaims(series: fixture.name) { _ in Issue.record("Invented a claim") }
        let checks = fixture.series.appendingPathComponent("review/checks")
        let elsewhere = fixture.root.appendingPathComponent("elsewhere")
        try manager.createDirectory(at: elsewhere, withIntermediateDirectories: true)
        try manager.createDirectory(
            at: checks.deletingLastPathComponent(),
            withIntermediateDirectories: true,
        )
        try manager.createSymbolicLink(at: checks, withDestinationURL: elsewhere)
        #expect(throws: DocumentError.self) { try library.inspectClaims(series: fixture.name) { _ in
        } }
        try manager.removeItem(at: checks)
        try manager.createDirectory(at: checks, withIntermediateDirectories: false)
        try manager.createSymbolicLink(
            at: checks.appendingPathComponent("claim.json"),
            withDestinationURL: fixture.series.appendingPathComponent("README.md"),
        )
        #expect(throws: DocumentError.self) { try library.inspectClaims(series: fixture.name) { _ in
        } }
    }
}

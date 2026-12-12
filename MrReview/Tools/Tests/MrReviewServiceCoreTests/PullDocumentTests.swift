import Foundation
import MrReviewAPI
import MrReviewDocuments
@testable import MrReviewServiceCore
import Testing

struct PullDocumentTests {
    @Test func exactSidesRespectPairingAndKeepTheCompletePage() async throws {
        let host = try await RuleFixture()
        let old = "# Deleted\n\nKeep this line.\n"
        try host.git.write("gone.markdown", old)
        let base = try host.git.commit("refs/heads/main")
        _ = try host.git.tree.git("rm", "gone.markdown")
        let text = "# Document\r\n\r\nA [link](sibling.md#detail)\r\n\r\n~~~mermaid\r\ngraph LR\r\n  A --> B\r\n~~~\r\n"
        try host.git.write("example.md", text)
        try host.git.write("sibling.md", "# Detail\n\n![Dot](dot.png)\n")
        let dot = try #require(Data(
            base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAAAAAA6fptVAAAACklEQVR4nGNgAAAAAgABSK+kcQAAAABJRU5ErkJggg==",
        ))
        try dot.write(to: host.git.tree.checkout.appending(path: "dot.png"))
        let head = try host.git.commit("refs/pull/2/head")
        host.snapshot.value.withLock {
            $0.head = head
            $0.base = base
        }
        let library = host.library
        let token = host.token
        let read = try await host.read("example.md")
        let deleted = try await host.read("gone.markdown")
        let removed = try await library.pullDocument(deleted, side: .old, token: token)
        #expect(removed.source == old)
        await #expect(throws: Access.missing) {
            try await library.pullDocument(deleted, side: .new, token: token)
        }
        let pinned = try await library.pullDocument(read, side: .new, token: token)
        #expect(pinned.source == text)
        #expect(pinned.page.title == "Document")
        #expect(pinned.page.blocks.map(\.line) == [1, 3, 5])
        #expect(pinned.page.blocks.last?.kind == .diagram)
        let diagram = try #require(pinned.page.blocks.last?.assetID)
        #expect(pinned.assets[diagram] == "example.md#mermaid-5")
        let sibling = try await host.read("sibling.md")
        #expect(pinned.links["sibling.md"] == sibling.fileID)
        let other = try await library.pullDocument(sibling, side: .new, token: token)
        let image = try #require(other.assets.keys.first)
        let preview = try await library.pullDocumentAsset(
            sibling,
            side: .new,
            assetID: image,
            token: token,
        )
        #expect(preview.mediaType == "image/png")
        #expect(preview.bytes == dot)
        let review = try await library.pullReview(id: read.id, token: token)
        #expect(review.archives == [])
        try host.git.write("example.md", "# New contents\n")
        let changed = try host.git.commit("refs/pull/2/head")
        host.snapshot.value.withLock { $0.head = changed }
        #expect(try await library.pullDocument(read, side: .new, token: token) == pinned)
        await #expect(throws: (any Error).self) {
            try await library.pullDocument(read, side: .new, token: "unpaired")
        }
        await #expect(throws: Access.missing) {
            try await library.pullDocumentAsset(sibling, side: .new, assetID: diagram, token: token)
        }
        let stale = PullRead(
            id: read.id,
            registration: UUID(),
            comparison: read.comparison,
            fileID: read.fileID,
        )
        await #expect(throws: Access.stale) {
            try await library.pullDocument(stale, side: .new, token: token)
        }
    }

    @Test func svgPreviewRendersOnlyTheSelectedSideAndKeepsThePatch() async throws {
        let host = try await RuleFixture()
        let path = "diagram.svg"
        let opening = "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 16 16\">\n"
        let before = opening + "<image href=\"other.svg\"/>\n</svg>"
        let after = opening + "<circle r=\"8\"/>\n</svg>"
        try host.git.write(path, before)
        let base = try host.git.commit("refs/heads/main")
        try host.git.write(path, after)
        let head = try host.git.commit("refs/pull/2/head")
        host.snapshot.value.withLock {
            $0.base = base
            $0.head = head
        }
        let read = try await host.read(path)
        let library = host.library
        let token = host.token
        let proposed = try await library.pullDocument(read, side: .new, token: token)
        #expect(proposed.source == after)
        let id = try #require(proposed.page.blocks.first?.assetID)
        let preview = try await library.pullDocumentAsset(
            read,
            side: .new,
            assetID: id,
            token: token,
        )
        #expect(preview.mediaType == "image/png")
        #expect(preview.bytes.starts(with: [137, 80, 78, 71]))
        let original = try await library.pullDocument(read, side: .old, token: token)
        #expect(original.source == before)
        let originalID = try #require(original.page.blocks.first?.assetID)
        await #expect(throws: (any Error).self) {
            try await library.pullDocumentAsset(read, side: .old, assetID: originalID, token: token)
        }
        let patch = try await library.pullPatch(read, context: 3, token: token)
        #expect(patch.lines.contains { $0.new == 2 && $0.text == "<circle r=\"8\"/>" })
    }

    @Test func namedPagesResolveOnlyTheirRecordedSourcesAndFigures() throws {
        let fixture = try GitFixture()
        try fixture.write("ordinary", "base\n")
        let base = try fixture.commit("refs/heads/main")
        let series = "2026-12-11-recording"
        let prefix = "Plans/" + series + "/"
        try FileManager.default.createDirectory(
            at: fixture.tree.checkout.appending(path: prefix),
            withIntermediateDirectories: true,
        )
        let library = try PlanLibrary(root: fixture.tree.checkout)
        func record(_ title: String) throws -> String {
            _ = try fixture.tree.git("add", "Plans")
            let request = try library.prepare(series: series)
            return try library.record(
                series: series,
                request: request,
                title: title,
                author: "Reviewer",
                explanation: "Use README.md to link 01-next.md and the recorded diagram.svg.",
            ).id
        }
        let figure = "<svg xmlns=\"http://www.w3.org/2000/svg\"></svg>"
        let links = "\n[Next](01-next.md)\n\n![Figure](diagram.svg)\n"
        try fixture.write(prefix + "README.md", "# First\n" + links)
        try fixture.write(prefix + "01-next.md", "# Next\n")
        try fixture.write(prefix + "diagram.svg", figure)
        let first = try record("First")
        let text = "# Second\n" + links
        try fixture.write(prefix + "README.md", text)
        let second = try record("Second")
        try fixture.write(prefix + "diagram.svg", "<svg/>")
        try fixture.write(prefix + "01-next.md", "# Changed in draft\n")
        let head = try fixture.commit("refs/pull/2/head")
        let git = fixture.store()
        let diff = try git.pin(number: 2, baseRef: "main", base: base, head: head)
        let groups = try git.archives(diff)
        #expect(groups.count == 2)
        let new = try #require(groups.first { $0.id == second })
        let prior = try #require(groups.first { $0.id == first })
        let pageID = try #require(new.pages[prefix + "README.md"])
        let snapshot = try PullDocumentSnapshot(git: git, diff: diff, fileID: pageID, side: .new)
        let page = snapshot.document(diff: diff, side: .new)
        #expect(page.source == text)
        #expect(page.page.path == prefix + "README.md")
        let next = try #require(prior.pages[prefix + "01-next.md"])
        #expect(page.links[prefix + "01-next.md"] == next)
        let id = try #require(page.page.blocks.first { $0.kind == .figure }?.assetID)
        #expect(try snapshot.asset(id).0 == Data(figure.utf8))

        let saved = try #require(diff.files.first {
            prior.fileIDs.contains($0.id) && $0.path.hasSuffix("/diagram.svg.source")
        })
        let archived = try PullDocumentSnapshot(git: git, diff: diff, fileID: saved.id, side: .new)
        let document = archived.document(diff: diff, side: .new)
        #expect(document.page.path == prefix + "diagram.svg")
        #expect(document.source == figure)
        let asset = try #require(document.page.blocks.first?.assetID)
        #expect(try archived.asset(asset).0 == Data(figure.utf8))

        let sibling = try #require(diff.files.first { $0.id == next })
        try fixture.write(sibling.path, "# Tampered sibling\n")
        try fixture.write(saved.path, "<svg/>")
        let drift = try fixture.commit("refs/pull/2/head")
        let drifted = try git.pin(number: 2, baseRef: "main", base: base, head: drift)
        let altered = try #require(drifted.files.first { $0.path == saved.path })
        #expect(throws: Access.invalid) {
            try PullDocumentSnapshot(git: git, diff: drifted, fileID: altered.id, side: .new)
        }
        let overview = try #require(drifted.files
            .first { $0.path.contains(second) && $0.path.hasSuffix("README.md.source") })
        let after = try PullDocumentSnapshot(
            git: git,
            diff: drifted,
            fileID: overview.id,
            side: .new,
        )
        #expect(after.document(diff: drifted, side: .new).links[prefix + "01-next.md"] == nil)
        try fixture.write(sibling.path, "# Next\n")
        try fixture.write(saved.path, figure)
        let sourceFile = try #require(diff.files.first { $0.id == pageID })
        try fixture.write(sourceFile.path, "# Changed archived copy\n")
        let tampered = try fixture.commit("refs/pull/2/head")
        let updated = try git.pin(number: 2, baseRef: "main", base: base, head: tampered)
        #expect(try git.archives(updated).map(\.id) == [first])
        let file = try #require(updated.files.first { $0.path == sourceFile.path })
        #expect(throws: Access.invalid) {
            try PullDocumentSnapshot(git: git, diff: updated, fileID: file.id, side: .new)
        }
    }

    /// Exercise the real #715 chat link against an owner-only bare Git fixture.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["MR_REVIEW_DEMO_OBJECTS"] != nil))
    func demoLinkOpensTheNamedOverviewAndItsOwnPhase() async throws {
        let root = try #require(ProcessInfo.processInfo.environment["MR_REVIEW_DEMO_OBJECTS"])
        let git = PullGit(root: URL(filePath: root), repository: "kyleve/Stuff")
        let base = "2f30c37f6e876a62aa9992fb63ba865a43b6d918"
        let diff = try git.manifest(
            id: "05d1c887cf5914aa7acea361a0652537f2f3d4348d812243e57d2d14b955bb9c",
            base: base,
            mergeBase: base,
            head: "c63ea385d05aaa25476a070e18b0f7fd1bff0a2e",
        )
        let groups = try git.archives(diff)
        #expect(groups.count == 3)
        #expect(groups.flatMap(\.fileIDs).count == 15)
        #expect(groups.flatMap { $0.pages.values }.count == 6)
        let id = "cefac66a3bf343986334580a1f71dc5adced565975d2f2f01979f30d24938479"
        let page = try PullDocumentSnapshot(git: git, diff: diff, fileID: id, side: .new)
            .document(diff: diff, side: .new)
        #expect(page.page.title == "A recording indicator you can trust")
        let archive = try #require(groups.first { $0.pages[page.page.path] == id })
        #expect(archive.title == "Follow the two recorded executions")
        let phase = "Plans/2026-12-11-recording-demo/01-recording-indicator.md"
        let phaseID = try #require(page.links[phase])
        #expect(archive.pages[phase] == phaseID)
        let detail = try PullDocumentSnapshot(git: git, diff: diff, fileID: phaseID, side: .new)
        let figure = try #require(detail.document(diff: diff, side: .new).assets.keys.first)
        let (bytes, metadata) = try detail.asset(figure)
        #expect(metadata.mediaType == "image/svg+xml")
        let readmeID = "62bda111746ab7099ec065ef145a93ceba1d7362aa1f8a3d10d02e955d640f4a"
        let patch = try git.patch(diff: diff, fileID: readmeID)
        for side in [PullSide.old, .new] {
            let source = try PullDocumentSnapshot(
                git: git,
                diff: diff,
                fileID: readmeID,
                side: side,
            )
            let tables = source.document(diff: diff, side: side).page.blocks
                .filter { $0.kind == .table }
            for header in [14, side == .old ? 63 : 66] {
                let table = try #require(tables.first { $0.line == header })
                let excerpt = patch.lines.compactMap { line -> Int? in
                    let number = side == .old ? line.old : line.new
                    guard let number,
                          (header ... table.endLine).contains(number) else { return nil }
                    return number
                }
                #expect(excerpt.first == (header == 14 ? header + 3 : header + 1))
            }
        }
        let svgID = "494f04357f19188f649610c614471650f4664003223a56dfd993c27da673554b"
        let standalone = try PullDocumentSnapshot(git: git, diff: diff, fileID: svgID, side: .new)
        let document = standalone.document(diff: diff, side: .new)
        #expect(document.page.title == "permission-reply.svg")
        #expect(document.page.blocks.map(\.kind) == [.figure])
        let direct = try #require(document.page.blocks.first?.assetID)
        #expect(try standalone.asset(direct).0 == bytes)
        let host = try await RuleFixture()
        let preview = try await host.library.preview(bytes, metadata: metadata)
        #expect(preview.mediaType == "image/png")
        #expect(preview.bytes.starts(with: [137, 80, 78, 71]))
    }
}

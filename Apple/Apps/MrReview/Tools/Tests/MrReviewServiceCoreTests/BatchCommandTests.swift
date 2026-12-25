import Foundation
import MrReviewAPI
import MrReviewDocuments
@testable import MrReviewServiceCore
import Testing

@Test func publicationChecksTheWholeStagedTreeAndPreservesThePublishedPrefix() throws {
    let root = FileManager.default.temporaryDirectory.resolvingSymlinksInPath()
        .appendingPathComponent(UUID().uuidString)
    defer {
        do { try FileManager.default.removeItem(at: root) }
        catch { Issue.record(error) }
    }
    let name = "2026-12-06-batch"
    let path = "Plans/" + name
    try FileManager.default.createDirectory(
        at: root.appendingPathComponent(path),
        withIntermediateDirectories: true,
    )
    try Data("# Review\n".utf8).write(to: root.appendingPathComponent(path + "/README.md"))
    let tree = ReviewTree(checkout: root, series: name)
    _ = try tree.git("init", "-q")
    _ = try tree.git("add", path)
    func commit() throws {
        _ = try tree.git(
            "-c",
            "core.hooksPath=/dev/null",
            "-c",
            "user.name=Reviewer",
            "-c",
            "user.email=review@example.invalid",
            "commit",
            "--no-gpg-sign",
            "-m",
            "Reviewed",
        )
    }
    try commit()
    let library = try PlanLibrary(root: root)
    let note = try library.apply(
        series: name,
        mutation: .init(action: .guide(
            anchor: nil,
            body: "Check offline use",
            kind: .hint,
            scope: .series,
        )),
        actor: .owner("Owner"),
    )
    func preview() throws -> String {
        let data = try BatchCommand.run(
            ["batch", "preview", path, "--publication-only"],
            checkout: root,
        )
        let inspection = try JSONDecoder().decode(BatchInspection.self, from: data)
        return inspection.batch.id
    }
    func verify(_ id: String) throws -> String {
        let data = try BatchCommand.run(
            ["batch", "publish-check", path, "--request", id],
            checkout: root,
        )
        let result = try JSONDecoder().decode([String: String].self, from: data)
        guard let staged = result["tree"] else { throw HostProblem("Missing reviewed tree.") }
        return staged
    }
    let batch = try preview()
    #expect(throws: HostProblem.self) { try verify(batch) }
    _ = try tree.git("add", path)
    #expect(try verify(batch) == tree.index())
    try commit()
    // Even an identical tree now has a different parent. A stale preview must
    // not authorize publishing an intervening commit.
    #expect(throws: HostProblem.self) { try verify(batch) }
    let renewed = try preview()
    #expect(try verify(renewed) == tree.index())
    try Data("unrelated".utf8).write(to: root.appendingPathComponent("other"))
    _ = try tree.git("add", "other")
    #expect(throws: HostProblem.self) { try verify(renewed) }
    _ = try tree.git("restore", "--staged", "other")
    _ = try library.apply(
        series: name,
        mutation: .init(action: .withdraw(
            noteID: note.recordID,
            expected: note.eventID,
            reason: "Already checked",
        )),
        actor: .owner("Owner"),
    )
    _ = try tree.git("add", path)
    #expect(throws: HostProblem.self) { try verify(renewed) }
    #expect(try verify(preview()) == tree.index())
    _ = try tree.git("rm", "-f", path + "/review/guidance/" + note.recordID + ".md")
    #expect(throws: HostProblem.self) { try verify(preview()) }
}

private func withStagedPlan(_ body: (ReviewTree, PlanLibrary, String) throws -> Void) throws {
    let root = FileManager.default.temporaryDirectory.resolvingSymlinksInPath()
        .appendingPathComponent(UUID().uuidString)
    defer {
        do { try FileManager.default.removeItem(at: root) }
        catch { Issue.record(error) }
    }
    let name = "2026-12-06-staged"
    let path = "Plans/" + name
    try FileManager.default.createDirectory(
        at: root.appendingPathComponent(path),
        withIntermediateDirectories: true,
    )
    try Data("# Review\n".utf8).write(to: root.appendingPathComponent(path + "/README.md"))
    let tree = ReviewTree(checkout: root, series: name)
    _ = try tree.git("init", "-q")
    try body(tree, PlanLibrary(root: root), path)
}

extension ReviewTree {
    fileprivate func commitFixture() throws {
        _ = try git(
            "-c",
            "core.hooksPath=/dev/null",
            "-c",
            "user.name=Reviewer",
            "-c",
            "user.email=review@example.invalid",
            "commit",
            "--no-gpg-sign",
            "-m",
            "Reviewed",
        )
    }
}

@Test func previewWorksBeforeTheFirstCommitAndPinsReviewedPageAndFigureRemovals() throws {
    try withStagedPlan { tree, library, path in
        let initial = try tree.previewBatch(library: library, requestIDs: [])
        #expect(initial.removedInputs.isEmpty)
        let page = tree.checkout.appendingPathComponent(path + "/01-old.md")
        let image = tree.checkout.appendingPathComponent(path + "/map.png")
        try Data("![Old](map.png)".utf8).write(to: page)
        try Data("figure".utf8).write(to: image)
        _ = try tree.git("add", path)
        try tree.commitFixture()
        try FileManager.default.removeItem(at: page)
        try FileManager.default.removeItem(at: image)
        let scope = try library.withReviewScope(series: tree.series) { $0 }
        let preview = try tree.previewBatch(library: library, requestIDs: [])
        #expect(Set(preview.removedInputs.keys) == ["01-old.md", "map.png"])
        // The missing numbered page is still in the index and would become
        // visible to another reader even though README never mentioned it.
        #expect(throws: HostProblem.self) {
            try tree.staged(scope, tree: tree.index(), sources: [:])
        }
        _ = try tree.git("add", path + "/01-old.md")
        // The now-unlinked image is still staged, despite its local deletion.
        #expect(throws: HostProblem.self) {
            try tree.staged(scope, tree: tree.index(), sources: [:])
        }
        _ = try tree.git("add", path)
        #expect(try tree.verifyBatch(scope, removed: preview.removedInputs) == tree.index())
        #expect(throws: HostProblem.self) { try tree.verifyBatch(scope, removed: [:]) }
        _ = try BatchCommand.run(
            ["batch", "publish-check", path, "--request", preview.id],
            checkout: tree.checkout,
        )
        try Data("restored".utf8).write(to: image)
        #expect(throws: HostProblem.self) { try tree.verifyBatch(
            scope,
            removed: preview.removedInputs,
        ) }
    }
}

@Test func clearanceRejectsAnExtraStagedPageAndRemovalOfAPublishedOpenThread() throws {
    try withStagedPlan { tree, library, path in
        let scope = try library.withReviewScope(series: tree.series) { $0 }
        let page = try #require(scope.draft.pages.first)
        let block = try #require(page.blocks.first)
        let anchor = DiscussionAnchor(
            page: page.path,
            blockID: block.id,
            digest: scope.draft.digest,
        )
        let operation = DiscussionMutation(action: .post(
            anchor: anchor,
            body: "Still open",
            handler: .batch,
            draftID: UUID().uuidString.lowercased(),
            versionID: UUID().uuidString.lowercased(),
        ))
        let post = try library.apply(
            series: tree.series,
            mutation: operation,
            actor: .owner("Owner"),
        )
        _ = try tree.git("add", path)
        try tree.commitFixture()
        let open = try library.withReviewScope(series: tree.series) { $0 }
        let extra = tree.checkout.appendingPathComponent(path + "/02-extra.md")
        try Data("# Unreviewed".utf8).write(to: extra)
        _ = try tree.git("add", path)
        try FileManager.default.removeItem(at: extra)
        #expect(throws: HostProblem.self) { try tree.staged(open, tree: tree.index(), sources: [:])
        }
        _ = try tree.git("add", path)
        try tree.staged(open, tree: tree.index(), sources: [:])
        _ = try tree.git("rm", path + "/review/threads/" + post.recordID + ".md")
        let missing = try library.withReviewScope(series: tree.series) { $0 }
        #expect(missing.discussion.threads.isEmpty)
        #expect(throws: HostProblem.self) { try tree.staged(
            missing,
            tree: tree.index(),
            sources: [:],
        ) }
    }
}

@Test func stagedAndPublishedClaimsMustRemainDiscoverableOnDisk() throws {
    try withStagedPlan { tree, library, path in
        _ = try tree.git("add", path)
        try tree.commitFixture()
        let scope = try library.withReviewScope(series: tree.series) { $0 }
        let initial = try tree.claimFingerprint()
        let time = "2026-12-06T09:30:00Z"
        let claim = ClearanceClaim(
            id: UUID().uuidString.lowercased(),
            series: tree.series,
            decision: "signOff",
            scope: "series",
            fingerprint: scope.fingerprint,
            latestEvents: scope.latestEvents,
            criteria: [.init(
                criterion: "Readable",
                guidanceIDs: [],
                source: "README.md",
                evidence: [],
            )],
            checkedAt: time,
            github: .init(
                checkedAt: time,
                status: "clear",
                evidence: ["Unlinked fixture"],
                blockers: [],
                unknowns: [],
                fingerprint: "verified",
            ),
        )
        let record = try library.installClaim(claim) { _ in }
        let url = tree.checkout.appendingPathComponent(path + "/" + record)
        let original = try Data(contentsOf: url)
        let expected = try tree.claimFingerprint()
        #expect(expected != initial)
        // A proposed decision can be awaiting its first git add.
        try tree.staged(scope, tree: tree.index(), sources: [:])
        _ = try tree.git("add", path)
        let staged = try tree.index()
        let edited = String(decoding: original, as: UTF8.self).replacingOccurrences(
            of: "Readable",
            with: "Modified",
        )
        #expect(edited.utf8.count == original.count)
        try Data(edited.utf8).write(to: url)
        #expect(try tree.index() == staged)
        #expect(try tree.claimFingerprint() != expected)
        #expect(throws: HostProblem.self) { try tree.staged(scope, tree: staged, sources: [:]) }
        try original.write(to: url)
        try tree.commitFixture()
        #expect(try tree.hasClaim(for: scope.fingerprint))
        try FileManager.default.removeItem(at: url)
        #expect(try tree.index() == staged)
        #expect(try tree.claimFingerprint() == initial)
        #expect(try !tree.hasClaim(for: scope.fingerprint))
        #expect(throws: HostProblem.self) { try tree.staged(scope, tree: staged, sources: [:]) }
        try original.write(to: url)
        #expect(try tree.claimFingerprint() == expected)
        try tree.staged(scope, tree: staged, sources: [:])
    }
}

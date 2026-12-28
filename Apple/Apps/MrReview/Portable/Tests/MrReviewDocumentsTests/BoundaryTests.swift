import Foundation
@testable import MrReviewDocuments
import Testing

@Test func excludesIgnoredUntrackedFilesButKeepsTrackedOnes() throws {
    try withCheckout { fixture in
        try fixture.write("01-tracked.md", "keep")
        try fixture.git("add", ".")
        try fixture.write(".gitignore", "*.md\n")
        try fixture.write("02-secret.md", "secret")
        #expect(try fixture.read().inputs.keys.sorted() == ["01-tracked.md", "README.md"])
    }
}

@Test func blocksEscapesAndUnsafeReplacements() throws {
    try withCheckout { fixture in
        try fixture.write("README.md", """
        ![Link](figure.svg)
        ![Parent](%2e%2e/secret.png)
        ![Absolute](/outside.png)
        ![Archive](review/old.png)
        ![Remote](https://example.org/picture.png)
        """)
        try fixture.write("../secret.png", "private")
        try fixture.write("review/old.png", "private")
        let file = fixture.series.appendingPathComponent("figure.svg")
        try FileManager.default.createSymbolicLink(
            atPath: file.path,
            withDestinationPath: "../secret.png",
        )
        let snapshot = try fixture.read()
        #expect(snapshot.assets.isEmpty)
        #expect(snapshot.inputs.count == 1)
        #expect(!snapshot.content.issues.isEmpty)
        try FileManager.default.removeItem(at: file)
        try FileManager.default.linkItem(
            at: fixture.series.appendingPathComponent("../secret.png"),
            to: file,
        )
        #expect(try fixture.read().assets.isEmpty)
        try FileManager.default.removeItem(at: file)
        try fixture.write("figure.svg", "<svg/>")
        #expect(try fixture.read().assets.count == 1)
    }
}

@Test func neverInvokesCheckoutHelpersEvenWithAnActiveMonitor() throws {
    try withCheckout { fixture in
        try fixture.git("add", ".")
        let marker = fixture.root.appendingPathComponent("marker")
        let helper = fixture.root.appendingPathComponent("helper")
        try Data("#!/bin/sh\necho called > marker\n".utf8).write(to: helper)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: helper.path)
        try fixture.git("config", "core.fsmonitor", "./helper")
        try fixture.git("config", "diff.test.textconv", "./helper")
        try fixture.git("config", "filter.test.clean", "./helper")
        try fixture.write(".gitattributes", "*.md diff=test filter=test")
        _ = try fixture.read()
        #expect(!FileManager.default.fileExists(atPath: marker.path))
        try fixture.git("status", "--porcelain")
        #expect(FileManager.default.fileExists(atPath: marker.path))
    }
}

@Test func supportsLinkedWorktrees() throws {
    try withCheckout { fixture in
        try fixture.git("add", ".")
        try fixture.git(
            "-c",
            "user.email=test@example.org",
            "-c",
            "user.name=Test",
            "commit",
            "-qm",
            "fixture",
        )
        try fixture.git("worktree", "add", "-q", "-b", "linked", "other")
        let other = try PlanLibrary(root: fixture.root.appendingPathComponent("other"))
        #expect(try other.discover() == [fixture.name])
        #expect(try other.read(series: fixture.name).content.digest == fixture.read().content
            .digest)
        #expect(try other.checkoutIdentity != PlanLibrary(root: fixture.root).checkoutIdentity)
    }
}

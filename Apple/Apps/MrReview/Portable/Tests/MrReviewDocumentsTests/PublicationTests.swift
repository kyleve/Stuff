import Foundation
import MrReviewAPI
@testable import MrReviewDocuments
import Testing

private final class TestLocation: NSObject {}

private func validateExport(_ root: URL) throws -> Int32 {
    #if os(macOS)
        let tests = Bundle(for: TestLocation.self).bundleURL
    #else
        let tests = URL(fileURLWithPath: CommandLine.arguments[0])
    #endif
    let task = Process()
    task.executableURL = tests.deletingLastPathComponent().appendingPathComponent("mr-review-check")
    task.arguments = ["check-all", root.path]
    task.standardOutput = FileHandle.nullDevice
    task.standardError = FileHandle.nullDevice
    try task.run()
    task.waitUntilExit()
    return task.terminationStatus
}

@Test func executableChecksExportedArchivesWithoutGitOrLooseSources() throws {
    try withCheckout { fixture in
        let export = fixture.root.appendingPathComponent("export")
        try FileManager.default.createDirectory(at: export, withIntermediateDirectories: true)
        #expect(try validateExport(export) == 0)
        let first = try fixture.publish("Initial")
        let copy = Fixture(root: export)
        try fixture.transfer(first, to: copy)
        #expect(try validateExport(export) != 0)
        try copy.write("README.md", "# A different draft")
        #expect(try validateExport(export) == 0)
        let file = copy.folder(first).appendingPathComponent("files/README.md.source")
        try FileManager.default.removeItem(at: file)
        #expect(try validateExport(export) != 0)
    }
}

@Test func recoversBothVersionsFromAnIndependentSingleCommitClone() throws {
    let clone = FileManager.default.temporaryDirectory.resolvingSymlinksInPath()
        .appendingPathComponent("mr-review-clone-\(UUID())")
    defer {
        do {
            if FileManager.default
                .fileExists(atPath: clone.path)
            {
                try FileManager.default.removeItem(at: clone)
            }
        } catch { Issue.record(error) }
    }
    let expected = try buildSingleCommitClone(at: clone)
    // Source checkout, its Git objects, request files and loose draft are gone.
    let library = try PlanLibrary(root: clone)
    let name = Fixture(root: clone).name
    #expect(try library.check(series: name) == expected.map(\.revision))
    for (revision, snapshot) in expected {
        let recovered = try library.read(series: name, revision: revision.id)
        #expect(recovered.content == snapshot.content)
        #expect(recovered.inputs == snapshot.inputs)
        #expect(recovered.assets == snapshot.assets)
    }
}

private func buildSingleCommitClone(at clone: URL) throws -> [(
    revision: ReviewRevision,
    snapshot: SeriesSnapshot
)] {
    var expected: [(ReviewRevision, SeriesSnapshot)] = []
    try withCheckout { fixture in
        let library = try PlanLibrary(root: fixture.root)
        try fixture.write("README.md", """
        # Guide

        ![Route](route.png)

        ## Review focus

        - [Figure](route.png) Check the old route.
        - [Timing](02-depart.md#when)
        """)
        try fixture.write("route.png", "before")
        try fixture.write("01-stable.md", "Keep me")
        try fixture.write("02-depart.md", "# When\nTomorrow")
        try fixture.write("private.md", "Do not archive")
        let first = try fixture.publish("Starting scope")
        let before = try fixture.read()
        #expect(before.content.focus.count == 2)
        #expect(before.content.focus.allSatisfy { $0.issue == nil })
        #expect(before.inputs["private.md"] == nil)
        expected.append((first, before))
        try fixture.write("README.md", """
        # Guide

        ![Route](route.png)

        ## Review focus

        - [Figure](route.png) Check the new route.
        """)
        try fixture.write("route.png", "after")
        try FileManager.default
            .removeItem(at: fixture.series.appendingPathComponent("02-depart.md"))
        let request = try library.prepare(series: fixture.name)
        #expect(Set(request.changes.map(\.path)) == ["README.md", "route.png", "02-depart.md"])
        #expect(request.changes.contains { $0.path == "02-depart.md" && $0.after == nil })
        let second = try fixture.publish("Safer route", request: request)
        try expected.append((second, fixture.read()))
        let path = try library.archivedPath(
            series: fixture.name,
            revision: second.id,
            path: "01-stable.md",
        )
        #expect(path.contains(first.id))
        #expect(!FileManager.default
            .fileExists(atPath: fixture.folder(second)
                .appendingPathComponent("files/01-stable.md.source").path))
        #expect(throws: DocumentError.self) { try library.archivedPath(
            series: fixture.name,
            revision: second.id,
            path: "02-depart.md",
        ) }
        try fixture.write("README.md", "# Later draft")
        try fixture.git("add", "Plans")
        try fixture.git(
            "-c",
            "user.name=Test",
            "-c",
            "user.email=test@example.invalid",
            "commit",
            "-qm",
            "Squashed review",
        )
        try fixture.git("clone", "-q", "--no-local", "--depth=1", fixture.root.path, clone.path)
    }
    return expected
}

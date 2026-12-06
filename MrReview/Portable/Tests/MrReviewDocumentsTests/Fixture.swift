import Foundation
import MrReviewDocuments
import Testing

struct Fixture {
    let root: URL
    let name = "2026-12-06-test"
    var series: URL {
        root.appendingPathComponent("Plans/\(name)")
    }

    func git(_ arguments: String...) throws {
        let command = Process()
        command.executableURL = URL(fileURLWithPath: "/usr/bin/git")
        command.arguments = arguments
        command.currentDirectoryURL = root
        command.environment = [
            "PATH": "/usr/bin:/bin",
            "HOME": root.path,
            "GIT_CONFIG_NOSYSTEM": "1",
        ]
        command.standardOutput = FileHandle.nullDevice
        try command.run()
        command.waitUntilExit()
        guard command.terminationStatus == 0
        else { throw DocumentError.invalid("Fixture git command failed.") }
    }

    func write(_ path: String, _ text: String) throws {
        let file = series.appendingPathComponent(path)
        try FileManager.default.createDirectory(
            at: file.deletingLastPathComponent(),
            withIntermediateDirectories: true,
        )
        try Data(text.utf8).write(to: file)
    }

    func read() throws -> SeriesSnapshot {
        try PlanLibrary(root: root).read(series: name)
    }
}

func withCheckout(_ body: (Fixture) throws -> Void) throws {
    let root = FileManager.default.temporaryDirectory.resolvingSymlinksInPath()
        .appendingPathComponent("mr review \(UUID())")
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    defer {
        do { try FileManager.default.removeItem(at: root) }
        catch { Issue.record(error) }
    }
    let fixture = Fixture(root: root)
    try fixture.git("init", "-q")
    try fixture.write("README.md", "# Sample\n")
    try body(fixture)
}

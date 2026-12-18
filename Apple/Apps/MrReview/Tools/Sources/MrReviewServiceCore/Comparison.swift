import Foundation
import MrReviewDocuments

/// Preserve the exact changed inputs privately beside the request. A reviewer
/// can inspect binary figures even after the live working copy moves on.
enum Comparison {
    static func show(
        _ request: PreparedRevision,
        documents: PlanLibrary,
        series: String,
        directory: URL,
    ) throws {
        let current = try documents.read(series: series)
        guard current.content.digest == request.digest else { throw Access.stale }
        let root = directory.appending(path: request.id)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
        for parent in Set(request.changes.map(\.parent)).sorted(by: { ($0 ?? "") < ($1 ?? "") }) {
            let previous = try parent.map { try documents.read(series: series, revision: $0) }
            for (index, change) in request.changes.enumerated() where change.parent == parent {
                let old = previous?.inputs[change.path]
                let new = current.inputs[change.path]
                guard old.map(digest) == change.before,
                      new.map(digest) == change.after else { throw Access.stale }
                // Numeric directories keep untrusted logical names out of OS
                // arguments. A .source suffix avoids launching active content.
                let pair = root.appending(path: String(index + 1))
                try FileManager.default.createDirectory(
                    at: pair,
                    withIntermediateDirectories: false,
                )
                try old?.write(to: pair.appending(path: "before.source"))
                try new?.write(to: pair.appending(path: "after.source"))
                display(
                    "\n\(request.id)/\(index + 1)   \(change.path)   \(parent ?? "first capture") → draft\n",
                )
                try difference(in: pair, before: old != nil, after: new != nil)
            }
        }
    }

    private static func display(_ value: String) {
        FileHandle.standardError.write(Data(CheckoutCommand.printable(value).utf8))
    }

    private static func difference(in directory: URL, before: Bool, after: Bool) throws {
        let diff = Process()
        diff.executableURL = URL(fileURLWithPath: "/usr/bin/diff")
        diff.environment = ["PATH": "/usr/bin:/bin", "LC_ALL": "C"]
        diff.currentDirectoryURL = directory
        diff.arguments = [
            "-u",
            before ? "before.source" : "/dev/null",
            after ? "after.source" : "/dev/null",
        ]
        diff.standardInput = FileHandle.nullDevice
        diff.standardError = FileHandle.nullDevice
        let output = Pipe()
        diff.standardOutput = output
        try diff.run()
        // Each side has already passed the document reader's per-file bound.
        let data = output.fileHandleForReading.readDataToEndOfFile()
        diff.waitUntilExit()
        guard diff.terminationReason == .exit, [0, 1].contains(diff.terminationStatus) else {
            throw HostProblem("Cannot compare the captured inputs. Prepare a fresh request.")
        }
        display(String(decoding: data, as: UTF8.self))
    }
}

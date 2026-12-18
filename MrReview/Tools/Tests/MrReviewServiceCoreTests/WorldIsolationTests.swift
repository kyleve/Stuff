import Darwin
import Foundation
import Synchronization
import Testing

struct ReviewTestWorldTestsIsolation {
    private enum Fault: Error {
        case setup
        case removal
        case timeout
    }

    @Test func cleanupRetainsBothFailuresAndRecovers() async throws {
        try await WorldDirectory.run { fixture in
            let parent = fixture.url
            var retained: WorldDirectory?
            do {
                try await WorldDirectory.run(parent: parent, observe: {
                    if case .beforeRemoval = $0 {
                        throw Fault.removal
                    }
                }) { world in
                    retained = world
                    try Data("partial".utf8).write(to: world.url.appending(path: "store"))
                    throw Fault.setup
                }
                Issue.record("Both failures were lost")
            } catch let WorldDirectory.Failure.cleanup(original, removal) {
                #expect(original as? Fault == .setup)
                #expect(removal as? Fault == .removal)
            }
            #expect(try names(parent).count == 2)
            try await WorldDirectory.run(parent: parent) { _ async throws in
                #expect(try names(parent).count == 2)
            }
            #expect(try names(parent).isEmpty)
            let previous = try #require(retained)
            #expect(!FileManager.default.fileExists(atPath: previous.url.path))
        }
    }

    @Test func stalledHelperExitsBeforeRemoval() async throws {
        try await WorldDirectory.run { world in
            let helper = Process()
            helper.executableURL = URL(filePath: "/bin/sleep")
            helper.arguments = ["60"]
            helper.environment = [:]
            helper.currentDirectoryURL = world.url
            do {
                try world.runHelper(helper, timeout: .seconds(0))
                Issue.record("A stalled helper completed without a timeout")
            } catch WorldDirectory.Failure.helperTimedOut {
                #expect(!helper.isRunning)
                #expect(helper.terminationReason == .uncaughtSignal)
            }
        }
    }

    @Test func crashWhileWritingDoesNotAffectAnotherRun() async throws {
        try await WorldDirectory.run { fixture in
            let parent = fixture.url
            try await WorldDirectory.run(parent: parent) { active in
                let draft = active.url.appending(path: "draft")
                try Data("live".utf8).write(to: draft)
                let expected = try names(parent)
                try await #require(processExitsWith: .signal(SIGKILL)) { [parent = parent as URL] in
                    try await WorldDirectory.run(parent: parent) { child in
                        try Data("abandoned".utf8).write(to: child.url.appending(path: "draft"))
                        Self.interruptChild()
                    }
                }
                #expect(try names(parent).count == 4)
                try await WorldDirectory.run(parent: parent) { third async throws in
                    #expect(try names(parent).count == 4)
                    #expect(try names(third.url).isEmpty)
                }
                #expect(try names(parent) == expected)
                #expect(try Data(contentsOf: draft) == Data("live".utf8))
            }
            #expect(try names(parent).isEmpty)
        }
    }

    @Test(arguments: [true, false])
    func interruptionWhileOnlyTheMarkerExists(duringSetup: Bool) async throws {
        try await WorldDirectory.run { fixture in
            let parent = fixture.url
            try await #require(processExitsWith: .signal(SIGKILL)) { [
                parent = parent as URL,
                duringSetup = duringSetup as Bool,
            ] in
                try await WorldDirectory.run(parent: parent, observe: { stage in
                    if stage == (duringSetup ? .marked : .removed) {
                        Self.interruptChild()
                    }
                }) { _ in }
            }
            let entries = try names(parent)
            #expect(entries.count == 1)
            try await WorldDirectory.run(parent: parent) { _ in }
            #expect(try names(parent).isEmpty)
        }
    }

    @Test func crashWithSurvivingWriter() async throws {
        try await WorldDirectory.run { fixture in
            let parent = fixture.url.appending(path: "runs")
            let gate = fixture.url.appending(path: "release")
            try #require(mkfifo(gate.path, 0o600) == 0)
            let fd = open(gate.path, O_RDWR | O_NONBLOCK | O_CLOEXEC)
            try #require(fd >= 0)
            defer { close(fd) }

            // FD 0 holds the lease. The writer gets permission for a second write
            // through FD 3, only after another sweep has skipped its directory.
            try await #require(processExitsWith: .signal(SIGKILL)) {
                [parent = parent as URL, gate = gate as URL] in
                try await WorldDirectory.run(parent: parent) { world in
                    let writer = Process()
                    writer.executableURL = URL(filePath: "/bin/bash")
                    writer.arguments = [
                        "-c",
                        """
                        exec 3< "$1" || exit 2
                        printf ready > ready
                        read -r -t 20 -u 3 || exit 3
                        printf finished > finished
                        """,
                        "writer",
                        gate.path,
                    ]
                    writer.currentDirectoryURL = world.url
                    writer.environment = [:]
                    writer.standardOutput = FileHandle.nullDevice
                    writer.standardError = FileHandle.nullDevice
                    try world.runHelper(writer, launched: Self.interruptChild)
                }
            }

            let files = try names(parent)
            let name = try #require(files.first { !$0.hasSuffix(".lock") })
            let run = parent.appending(path: name)
            let world = try run.appending(path: #require(try names(run).first))
            try await waitUntil { try names(world).contains("ready") }
            try await WorldDirectory.run(parent: parent) { _ in }
            #expect(try names(parent) == files)
            try #require(write(fd, "\n", 1) == 1)

            // Acquire the abandoned file only once its last writer has exited.
            let marker = open(run.appendingPathExtension("lock").path, O_RDONLY | O_CLOEXEC)
            try #require(marker >= 0)
            defer { close(marker) }
            try await waitUntil { flock(marker, LOCK_EX | LOCK_NB) == 0 }
            #expect(try names(world).contains("finished"))
            try #require(flock(marker, LOCK_UN) == 0)
            try await WorldDirectory.run(parent: parent) { _ in }
            #expect(try names(parent).isEmpty)
        }
    }

    @Test func refuseUnknownEntriesAndLinks() async throws {
        try await WorldDirectory.run { fixture in
            let manager = FileManager.default
            let target = fixture.url.appending(path: "keep")
            let parent = fixture.url.appending(path: "runs")
            try manager.createDirectory(
                at: parent,
                withIntermediateDirectories: false,
                attributes: [.posixPermissions: 0o700],
            )
            try Data("outside".utf8).write(to: target)
            do {
                try await WorldDirectory.run(parent: parent, observe: { stage in
                    if stage == .beforeRemoval {
                        throw Fault.removal
                    }
                }) { _ in }
                Issue.record("A removal failure went unreported")
            } catch let WorldDirectory.Failure.removal(failure) {
                #expect(failure as? Fault == .removal)
            }
            let link = parent.appending(path: "run-" + UUID().uuidString + ".lock")
            try manager.createSymbolicLink(at: link, withDestinationURL: target)
            await #expect(throws: (any Error).self) {
                try await WorldDirectory
                    .run(parent: parent) { _ in Issue.record("Followed a link") }
            }
            #expect(try names(parent) == [link.lastPathComponent])
            #expect(try manager.destinationOfSymbolicLink(atPath: link.path) == target.path)
            #expect(try Data(contentsOf: target) == Data("outside".utf8))
            try manager.removeItem(at: link)
            let unknown = parent.appending(path: "unknown")
            try Data("other".utf8).write(to: unknown)
            await #expect(throws: (any Error).self) {
                try await WorldDirectory
                    .run(parent: parent) { _ in Issue.record("Ignored an unknown entry") }
            }
            #expect(try Data(contentsOf: unknown) == Data("other".utf8))
            try manager.removeItem(at: unknown)
            try #require(chmod(parent.path, 0o755) == 0)
            await #expect(throws: WorldDirectory.Failure.self) {
                try await WorldDirectory
                    .run(parent: parent) { _ in Issue.record("Used a shared parent") }
            }
        }
    }

    @Test func refuseReplacedDirectory() async throws {
        try await WorldDirectory.run { fixture in
            let manager = FileManager.default
            let parent = fixture.url.appending(path: "runs")
            var claimed: URL?
            await #expect(throws: WorldDirectory.Failure.self) {
                try await WorldDirectory.run(parent: parent, observe: { stage in
                    guard stage == .beforeRemoval, let claimed else { return }
                    try manager.moveItem(at: claimed, to: fixture.url.appending(path: "original"))
                    try manager.createDirectory(
                        at: claimed,
                        withIntermediateDirectories: false,
                        attributes: [.posixPermissions: 0o700],
                    )
                }) { world in
                    claimed = world.url.deletingLastPathComponent()
                }
            }
            let replacement = try #require(claimed)
            #expect(manager.fileExists(atPath: replacement.path))
            #expect(try names(parent).count == 2)
        }
    }

    @Test func temporaryFilesReturnToBaseline() async throws {
        try await WorldDirectory.run { fixture in
            let parent = fixture.url
            let baseline = try WorldDirectory.Footprint(in: parent)
            #expect(baseline.entries == 0)
            #expect(baseline.allocatedBytes == 0)
            let payload = Data(repeating: 65, count: 16384)
            for _ in 0 ..< 200 {
                try await WorldDirectory.run(parent: parent) { world in
                    try payload.write(to: world.url.appending(path: "scratch"))
                }
            }
            #expect(try WorldDirectory.Footprint(in: parent) == baseline)

            // Measure while every writer is still alive. A failure trips the timeout
            // rather than leaving another task waiting forever.
            let parallel = 8
            let ready = Mutex(0)
            try await withThrowingTaskGroup(of: Void.self) { group in
                for _ in 0 ..< parallel {
                    group.addTask {
                        try await WorldDirectory.run(parent: parent) { world in
                            try payload.write(to: world.url.appending(path: "scratch"))
                            try ready.withLock { count in
                                count += 1
                                if count == parallel {
                                    let peak = try WorldDirectory.Footprint(in: parent)
                                    #expect(peak.entries == parallel * 4)
                                    #expect(peak.allocatedBytes > 0)
                                }
                            }
                            try await waitUntil { ready.withLock { $0 == parallel } }
                        }
                    }
                }
                try await group.waitForAll()
            }
            #expect(try WorldDirectory.Footprint(in: parent) == baseline)
        }
    }

    private func waitUntil(_ ready: () throws -> Bool) async throws {
        let deadline = ContinuousClock.now.advanced(by: .seconds(10))
        while try !ready() {
            try Task.checkCancellation()
            guard ContinuousClock.now < deadline else { throw Fault.timeout }
            await Task.yield()
        }
    }

    private static func interruptChild() {
        precondition(ExitTest.current != nil)
        precondition(kill(getpid(), SIGKILL) == 0)
        while true {
            pause()
        }
    }

    private func names(_ url: URL) throws -> Set<String> {
        try Set(FileManager.default.contentsOfDirectory(atPath: url.path))
    }
}

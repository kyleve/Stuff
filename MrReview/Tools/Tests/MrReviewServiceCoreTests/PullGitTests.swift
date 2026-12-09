import Foundation
import MrReviewAPI
@testable import MrReviewServiceCore
import Testing

/// Only fixtures use file transport. Keep the production helper's protocol
/// allowlist intact and exercise real fetch, rename detection and blob reads.
struct FixtureTransfer: PullGitTransfer {
    let source: URL
    let media: Data
    var afterFetch: @Sendable (PullGitFetch) throws -> Void = { _ in }

    func fetch(root: URL, repository _: String, request: PullGitFetch) throws {
        let process = Process()
        process.executableURL = URL(filePath: "/usr/bin/git")
        process.environment = [
            "PATH": "/usr/bin:/bin",
            "GIT_ALLOW_PROTOCOL": "file",
            "GIT_CONFIG_GLOBAL": "/dev/null",
            "GIT_CONFIG_NOSYSTEM": "1",
        ]
        process.arguments = [
            "-C",
            root.path,
            "-c",
            "core.hooksPath=/dev/null",
        ] + request.arguments(origin: source.path)
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { throw Access.invalid }
        try afterFetch(request)
    }

    func image(root _: URL, repository _: String, pointer _: Data) -> Data {
        media
    }
}

final class GitFixture {
    let directory: URL
    let tree: ReviewTree

    init() throws {
        directory = FileManager.default.temporaryDirectory.resolvingSymlinksInPath()
            .appending(path: UUID().uuidString)
        tree = ReviewTree(checkout: directory.appending(path: "working"), series: "example")
        try FileManager.default.createDirectory(
            at: tree.checkout,
            withIntermediateDirectories: true,
        )
        _ = try tree.git("init", "-q", "-b", "topic")
    }

    deinit {
        do { try FileManager.default.removeItem(at: directory) }
        catch { Issue.record(error) }
    }

    func write(_ path: String, _ text: String) throws {
        try Data(text.utf8).write(to: tree.checkout.appending(path: path))
    }

    func commit(_ ref: String) throws -> String {
        _ = try tree.git("add", "-A")
        _ = try tree.git(
            "-c",
            "user.name=GitFixture",
            "-c",
            "user.email=fixture@example.invalid",
            "commit",
            "-qm",
            "GitFixture",
        )
        let oid = try tree.reference("HEAD")
        _ = try tree.git("update-ref", ref, oid)
        return oid
    }

    func store(media: Data = Data()) -> PullGit {
        PullGit(
            root: directory.appending(path: "private"),
            repository: "example/project",
            transfer: FixtureTransfer(source: tree.checkout, media: media),
        )
    }
}

struct PullGitTests {
    @Test func pinsMergeBaseAndKeepsOriginalCoordinatesAfterForcePush() throws {
        let fixture = try GitFixture()
        try fixture.write("a", "first\nsecond\nthird\nfourth\n")
        try fixture.write("old", "rename\n")
        let common = try fixture.commit("refs/heads/common")
        try fixture.write("baseOnly", "settings\n")
        let base = try fixture.commit("refs/heads/main")
        _ = try fixture.tree.git("checkout", "-q", "-b", "review", common)
        try fixture.write("a", "first\nreplacement\nextra\nthird\nfourth")
        let name = "new\tname\n--"
        _ = try fixture.tree.git("mv", "old", name)
        let head = try fixture.commit("refs/pull/7/head")
        let git = fixture.store()
        let diff = try git.pin(number: 7, baseRef: "main", base: base, head: head)
        #expect(diff.mergeBase == common)
        #expect(diff.files.count == 2)
        let rename = try #require(diff.files.first { $0.path == name })
        #expect(rename.status == "R")
        #expect(rename.old?.path == "old")
        #expect(rename.new?.rawPath == Data(name.utf8))
        let file = try #require(diff.files.first { $0.path == "a" })
        #expect(file.additions == 3)
        #expect(file.deletions == 2)
        let short = try git.patch(diff: diff, fileID: file.id, context: 0)
        let long = try git.patch(diff: diff, fileID: file.id)
        #expect(short.lines.filter { $0.kind == .addition }.compactMap(\.new) == [2, 3, 5])
        #expect(short.lines.filter { $0.kind == .deletion }.compactMap(\.old) == [2, 4])
        #expect(short.lines.last?.kind == .note)
        #expect(long.lines.contains(PullLine(kind: .context, old: 3, new: 4, text: "third")))
        #expect(long.lines.filter { $0.kind == .addition } == short.lines
            .filter { $0.kind == .addition })
        #expect(try git.blob(commit: head, path: name) == Data("rename\n".utf8))

        try fixture.write("a", "changed again")
        let next = try fixture.commit("refs/pull/7/head")
        // A fresh summary can still select an available immutable pair. A
        // missing head requires a transfer, whose PR ref must match exactly.
        #expect(try git.pin(number: 7, baseRef: "main", base: base, head: head) == diff)
        let cold = PullGit(
            root: fixture.directory.appending(path: "cold"),
            repository: git.repository,
            transfer: git.transfer,
        )
        #expect(throws: HostProblem.self) {
            try cold.pin(number: 7, baseRef: "main", base: base, head: head)
        }
        #expect(try cold.git(["for-each-ref", "refs/incoming"]).isEmpty)
        let updated = try git.pin(number: 7, baseRef: "main", base: base, head: next)
        #expect(updated.id != diff.id)
        #expect(throws: (any Error).self) { try git.patch(diff: updated, fileID: file.id) }
        #expect(try fixture.store().load(number: 7, baseRef: "main", id: diff.id) == diff)
        #expect(throws: (any Error).self) { try git.load(number: 8, baseRef: "main", id: diff.id) }
        #expect(throws: (any Error).self) { try git.load(number: 7, baseRef: "other", id: diff.id) }
        #expect(try fixture.tree.reference("HEAD") == next)
        #expect(try fixture.tree.git("status", "--porcelain").isEmpty)
    }

    @Test func resumesAnInterruptedBareStoreInitialization() throws {
        let fixture = try GitFixture()
        try fixture.write("a", "base")
        let base = try fixture.commit("refs/heads/main")
        try fixture.write("a", "head")
        let head = try fixture.commit("refs/pull/7/head")
        let git = fixture.store()
        try Installation.secureDirectory(git.root)
        try Data("ref: refs/heads/unused\n".utf8).write(to: git.root.appending(path: "HEAD"))
        #expect(try git.pin(number: 7, baseRef: "main", base: base, head: head).head == head)
    }

    @Test func aStackNeighborCanUseExactCommitsWithoutASecondFetch() throws {
        let fixture = try GitFixture()
        try fixture.write("a", "base")
        let base = try fixture.commit("refs/heads/main")
        try fixture.write("a", "middle")
        let middle = try fixture.commit("refs/pull/7/head")
        try fixture.write("a", "top")
        let head = try fixture.commit("refs/pull/8/head")
        let git = fixture.store()
        _ = try git.pin(number: 8, baseRef: "topic", base: middle, head: head)

        // Make a second transfer impossible. The middle commit came from #8.
        _ = try fixture.tree.git("update-ref", "-d", "refs/pull/7/head")
        let neighbor = try git.pin(number: 7, baseRef: "main", base: base, head: middle)
        #expect(neighbor.mergeBase == base)
        #expect(neighbor.head == middle)
        #expect(try git.load(number: 7, baseRef: "main", id: neighbor.id) == neighbor)
        #expect(throws: HostProblem.self) {
            try git.pin(number: 7, baseRef: "main", base: base, head: middle, mergeBase: middle)
        }
    }

    @Test func repairsAnIncompleteLocalComparisonBeforePublishingIt() throws {
        let fixture = try GitFixture()
        try fixture.write("a", "before")
        let base = try fixture.commit("refs/heads/main")
        try fixture.write("a", "after")
        let head = try fixture.commit("refs/pull/7/head")
        let git = fixture.store()
        let diff = try git.pin(number: 7, baseRef: "main", base: base, head: head)
        let oid = try #require(diff.files.first?.new?.oid)
        let object = git.root.appending(path: "objects/\(oid.prefix(2))/\(oid.dropFirst(2))")
        try FileManager.default.removeItem(at: object)
        #expect(try git.pin(number: 7, baseRef: "main", base: base, head: head) == diff)
        #expect(try git.blob(commit: head, path: "a") == Data("after".utf8))
    }

    @Test(.timeLimit(.minutes(1)))
    func overlappingCapturesKeepSeparateRefsAndCleanUpAfterCancellation() async throws {
        let fixture = try GitFixture()
        try fixture.write("a", "base")
        let base = try fixture.commit("refs/heads/main")
        try fixture.write("a", "first")
        let first = try fixture.commit("refs/pull/7/head")
        try fixture.write("a", "second")
        let second = try fixture.commit("refs/pull/8/head")
        let git = fixture.store()
        let (began, signal) = AsyncStream<Void>.makeStream()
        let release = DispatchSemaphore(value: 0)
        defer { release.signal() }
        let transfer = FixtureTransfer(source: fixture.tree.checkout, media: Data()) { _ in
            signal.finish()
            guard release.wait(timeout: .now() + 20) == .success else { throw Access.unavailable }
        }
        let background = PullGit(root: git.root, repository: git.repository, transfer: transfer)
        let pending = Task.detached {
            defer { signal.finish() }
            return try background.pin(number: 7, baseRef: "main", base: base, head: first)
        }
        for await _ in began {}
        let foreground = try git.pin(number: 8, baseRef: "main", base: base, head: second)
        #expect(foreground.head == second)
        let refs = try git.git(["for-each-ref", "--format=%(objectname)", "refs/incoming"])
        #expect(String(decoding: refs, as: UTF8.self).contains(first))
        pending.cancel()
        release.signal()
        await #expect(throws: CancellationError.self) { try await pending.value }
        #expect(try git.git(["for-each-ref", "refs/incoming"]).isEmpty)
    }

    @Test func untrustedObjectsStayDataAndUnsupportedContentRemainsDiscoverable() throws {
        let fixture = try GitFixture()
        try fixture.write("gone", "removed\n\n")
        try fixture.write("script", "unchanged")
        let base = try fixture.commit("refs/heads/main")
        _ = try fixture.tree.git("rm", "gone")
        try fixture.write("added", "+marker\r\n@@ -1 +1 @@")
        try fixture.write("binary", "a\0b")
        try fixture.write("long", String(repeating: "\n", count: 25001))
        try fixture.write(".gitattributes", "* diff=attacker filter=attacker\n")
        try FileManager.default.createSymbolicLink(
            atPath: fixture.tree.checkout.appending(path: "link.png").path,
            withDestinationPath: "/etc/passwd",
        )
        try FileManager.default.setAttributes(
            [.posixPermissions: 0o755],
            ofItemAtPath: fixture.tree.checkout.appending(path: "script").path,
        )
        let head = try fixture.commit("refs/pull/7/head")
        let git = fixture.store()
        let diff = try git.pin(number: 7, baseRef: "main", base: base, head: head)
        func file(_ name: String) throws
            -> PullFile
        {
            try #require(diff.files.first { $0.path == name })
        }
        func patch(_ name: String) throws -> PullPatch {
            try git.patch(
                diff: diff,
                fileID: file(name).id,
            )
        }
        #expect(try file("script").new?.mode == "100755")
        #expect(try patch("script").lines.isEmpty)
        #expect(try patch("gone").lines.compactMap(\.old) == [1, 2])
        #expect(try patch("added").lines.filter { $0.kind == .addition }.map(\.text) == [
            "+marker\r",
            "@@ -1 +1 @@",
        ])
        #expect(try patch("binary").issue != nil)
        #expect(try patch("long").issue != nil)
        #expect(try !file("link.png").isImage)
        #expect(throws: (any Error).self) { try git.blob(commit: head, path: "link.png") }
        #expect(throws: (any Error).self) { try git.blob(commit: head, path: "../config") }
        #expect(throws: (any Error).self) { try git.image(
            diff: diff,
            fileID: file("link.png").id,
            side: .new,
        ) }
        #expect(throws: (any Error).self) { try git.pin(
            number: 7,
            baseRef: "main:refs/evil",
            base: base,
            head: head,
        ) }
    }

    @Test func snapshotRequiresTheNamedLFSBytesBeforeDecoding() throws {
        let png =
            try #require(
                Data(
                    base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=",
                ),
            )
        let fixture = try GitFixture()
        try fixture.write(
            "image.png",
            "version https://git-lfs.github.com/spec/v1\noid sha256:\(digest(png))\nsize \(png.count)\n",
        )
        let base = try fixture.commit("refs/heads/main")
        try png.write(to: fixture.tree.checkout.appending(path: "image.png"))
        try fixture.write(
            "bad.png",
            "version https://git-lfs.github.com/spec/v1\noid sha256:bad\nsize 1\n",
        )
        let head = try fixture.commit("refs/pull/7/head")
        let git = fixture.store(media: png)
        let diff = try git.pin(number: 7, baseRef: "main", base: base, head: head)
        let file = try #require(diff.files.first { $0.path == "image.png" })
        #expect(file.isImage)
        #expect(file.additions == nil)
        #expect(try git.image(diff: diff, fileID: file.id, side: .old) == png)
        #expect(try git.image(diff: diff, fileID: file.id, side: .new) == png)
        let bad = try #require(diff.files.first { $0.path == "bad.png" })
        #expect(throws: HostProblem.self) { try git.image(diff: diff, fileID: bad.id, side: .new) }
        let mismatched = fixture.store(media: Data(repeating: 0, count: png.count))
        #expect(throws: HostProblem.self) { try mismatched.image(
            diff: diff,
            fileID: file.id,
            side: .old,
        ) }
    }

    @Test func reachesTheLastDeletionInAClosedPullAfterItsBaseBranchAdvances() throws {
        let fixture = try GitFixture()
        try fixture.write("z-last", "removed\n")
        let base = try fixture.commit("refs/heads/main")
        _ = try fixture.tree.git("rm", "z-last")
        for index in 0 ..< 3000 {
            try fixture.write("file-\(index)", "new\n")
        }
        let head = try fixture.commit("refs/pull/7/head")
        try fixture.write("later", "unrelated\n")
        _ = try fixture.commit("refs/heads/main")

        let git = fixture.store()
        let diff = try git.pin(number: 7, baseRef: "main", base: base, head: head)
        #expect(diff.files.count == 3001)
        let last = try #require(diff.files.last)
        #expect(last.path == "z-last")
        #expect(last.status == "D")
        let patch = try git.patch(diff: diff, fileID: last.id)
        #expect(patch.lines.last == PullLine(kind: .deletion, old: 1, new: nil, text: "removed"))
    }

    @Test func rawNamesStayDistinctAndIncompleteManifestsFail() throws {
        let zero = String(repeating: "0", count: 40)
        let hash = String(repeating: "a", count: 40)
        let record = Data(":000000 100644 \(zero) \(hash) A\0".utf8)
        var raw = Data()
        var counts = Data()
        for path in [Data("é".utf8), Data("e\u{301}".utf8), Data([255])] {
            raw += record + path + Data([0])
            counts += Data("1\t0\t".utf8) + path + Data([0])
        }
        let files = try PullManifest.decode(raw + counts, comparison: "fixture")
        #expect(Set(files.map(\.id)).count == 3)
        #expect(files.last?.new?.rawPath.last == 255)
        #expect(throws: (any Error).self) {
            try PullManifest.decode((raw + counts).dropLast(), comparison: "fixture")
        }
        #expect(throws: (any Error).self) {
            try PullManifest.decode(raw, comparison: "fixture")
        }
    }
}

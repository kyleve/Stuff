import Foundation
import MrReviewAPI
@testable import MrReviewServiceCore
import Synchronization
import Testing

/// Only the scripted provider can advance this repository. Git transfers stay
/// local even if a future scenario requests a comparison explicitly.
final class WorldRepository: PullGitTransfer, Sendable {
    struct Revision {
        let base: String
        let head: String
        var number = Fixture.id.number
        var shape: WorldReviewShape?
        var titleJSON: String?

        func pull(extra: String) -> String {
            let original = #""PR \#(number)""#
            return Fixture.pull(number, extra: extra)
                .replacingOccurrences(of: original, with: titleJSON ?? original)
                .replacingOccurrences(of: String(repeating: "a", count: 40), with: base)
                .replacingOccurrences(of: String(repeating: "b", count: 40), with: head)
        }
    }

    let github: WorldGitHub
    let checkout: URL
    private let source: URL
    let directory: WorldDirectory
    private let trace: WorldRecording
    private let revisions = Mutex<[Int: Revision]>([:])
    private let allowsPeer = Mutex(false)

    init(directory: WorldDirectory, trace: WorldRecording) throws {
        self.directory = directory
        self.trace = trace
        github = WorldGitHub(trace: trace)
        checkout = directory.url.appending(path: "checkout")
        source = directory.url.appending(path: "upstream")
        let page = checkout.appending(path: "Plans/" + Fixture.series + "/README.md")
        try FileManager.default.createDirectory(
            at: page.deletingLastPathComponent(),
            withIntermediateDirectories: true,
        )
        try Data("# Review\n\nCapture a recording.\n".utf8).write(to: page)
        try git(checkout, ["init", "-q"])
    }

    private func git(_ root: URL, _ arguments: [String]) throws {
        let git = Process()
        git.executableURL = URL(filePath: "/usr/bin/git")
        git.environment = [
            "PATH": "/usr/bin:/bin",
            "HOME": directory.url.path,
            "GIT_CONFIG_GLOBAL": "/dev/null",
            "GIT_CONFIG_NOSYSTEM": "1",
            "GIT_ALLOW_PROTOCOL": "file",
        ]
        git.arguments = [
            "-C",
            root.path,
            "-c",
            "core.hooksPath=/dev/null",
            "-c",
            "user.name=Fixture",
            "-c",
            "user.email=fixture@example.invalid",
        ] + arguments
        try directory.runHelper(git)
        guard git.terminationStatus == 0 else { throw WorldActivity.Failure.unexpectedWork }
    }

    private func commit(_ content: String) throws -> String {
        try Data(content.utf8).write(to: source.appending(path: "Example.md"))
        try git(source, ["add", "Example.md"])
        try git(source, ["commit", "-qm", "Sample \(UUID())"])
        return try String(
            contentsOf: source.appending(path: ".git/refs/heads/main"),
            encoding: .utf8,
        )
        .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func prepareSource() throws -> String {
        try FileManager.default.createDirectory(at: source, withIntermediateDirectories: false)
        try git(source, ["init", "-q", "-b", "main"])
        return try commit("Base\n")
    }

    func createPull() throws {
        _ = try push(base: prepareSource())
    }

    func createPull(_ shape: WorldReviewShape) throws {
        var base = try prepareSource()
        let title = try String(decoding: JSONEncoder().encode(shape.title), as: UTF8.self)
        let numbers = shape.stack.isEmpty ? [Fixture.id.number] : shape.stack
        for number in numbers {
            try shape.materialize(in: source, pull: number)
            try git(source, ["add", "Sources"])
            let head = try commit("Base\n")
            try git(source, ["update-ref", "refs/pull/\(number)/head", head])
            let revision = Revision(
                base: base,
                head: head,
                number: number,
                shape: shape,
                titleJSON: number == Fixture.id.number ? title : nil,
            )
            revisions.withLock { $0[number] = revision }
            base = head
        }
    }

    func push(base: String? = nil) throws -> String {
        if base == nil, let middle = revisions.withLock({ $0[Fixture.id.number] }),
           middle.shape?.name == .stack
        {
            // Creation leaves this disposable checkout on the final PR. Branch
            // from the middle commit so its diff never absorbs its successor.
            try git(source, ["switch", "-q", "-C", "main", middle.head])
            let path = WorldReviewShape.path(0)
            let file = source.appending(path: path)
            let original = try String(contentsOf: file, encoding: .utf8)
            try Data((original + "let extra = 1\n").utf8).write(to: file)
            try git(source, ["add", path])
            return try updatePull(base: nil, content: "Base\n")
        }
        return try updatePull(base: base, content: base == nil ? "Pushed\n" : "Initial\n")
    }

    @discardableResult
    func commitMedia(modelValue: Int) throws -> String {
        let picture = try #require(Data(
            base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAAAAAA6fptVAAAACklEQVR4nGNgAAAAAgABSK+kcQAAAABJRU5ErkJggg==",
        ))
        try picture.write(to: source.appending(path: "picture.png"))
        let folder = "Where/Specifications/Example"
        try FileManager.default.createDirectory(
            at: source.appending(path: folder),
            withIntermediateDirectories: true,
        )
        let path = folder + "/Example.tla"
        let model = "---- MODULE Example ----\nInit == \(modelValue)\n====\n"
        try Data(model.utf8).write(to: source.appending(path: path))
        try git(source, ["add", "picture.png", path])
        return try updatePull(base: nil, content: "# Reader\n\n![Example](picture.png)\n")
    }

    private func updatePull(base: String?, content: String) throws -> String {
        let previous = revisions.withLock { $0[Fixture.id.number] }
        let parent = try #require(base ?? previous?.base)
        let head = try commit(content)
        try git(source, ["update-ref", "refs/pull/2/head", head])
        revisions.withLock {
            $0[Fixture.id.number] = Revision(
                base: parent,
                head: head,
                shape: previous?.shape,
                titleJSON: previous?.titleJSON,
            )
        }
        return head
    }

    func fetch(root: URL, repository: String, request: PullGitFetch) throws {
        guard repository == Fixture.repository else { throw unexpectedCall() }
        _ = try current(request.number)
        try git(root, request.arguments(origin: source.path))
    }

    func image(root _: URL, repository _: String, pointer _: Data) throws -> Data {
        throw unexpectedCall()
    }

    private func unexpectedCall() -> WorldActivity.Failure {
        Issue.record("Unexpected upstream request in a scripted review")
        return .unexpectedWork
    }

    private func current(_ number: Int = Fixture.id.number) throws -> Revision {
        guard let value = revisions.withLock({ $0[number] }) else { throw unexpectedCall() }
        return value
    }

    /// An empty second repository for the same viewer distinguishes denial
    /// of one repository from loss of the whole GitHub account.
    func enablePeer(on mini: MrReviewServiceCore.Library) async throws -> PullRepository {
        allowsPeer.withLock { $0 = true }
        let response = try await mini.perform(.catalog(.enable("Example/Second")))
        return try JSONDecoder().decode(PullRepository.self, from: response)
    }

    func query(_ arguments: [String]) throws -> Data {
        if arguments.contains(where: { $0.contains("mutation") }) {
            trace.event(.github, .write, operation: .catalog)
            throw unexpectedCall()
        }
        guard arguments.prefix(5) == ["gh", "api", "--hostname", "github.com", "graphql"],
              arguments.contains("owner=Example")
        else { throw unexpectedCall() }
        trace.event(.github, .read, operation: .catalog)
        if arguments.contains("name=Second"), allowsPeer.withLock({ $0 }) {
            let empty = Fixture.page("", more: false, total: 0)
            let response = Fixture.response(",\"pullRequests\":" + empty, repo: "second")
            let original = String(decoding: response, as: UTF8.self)
            return Data(original
                .replacingOccurrences(of: Fixture.repository, with: "Example/Second").utf8)
        }
        guard arguments.contains("name=Reader") else { throw unexpectedCall() }
        let selected = try current()
        // A listing without a lifetime expires the open PR's viewer override.
        let lifetime = #","timelineItems":{"nodes":[]}"#
        if arguments.contains(where: { $0.contains("pullRequests(") }) {
            if let shape = selected.shape {
                return try shape.response(number: nil, revisions: revisions.withLock { $0 })
            }
            let page = Fixture.page(selected.pull(extra: lifetime), more: false, total: 1)
            return Fixture.response(",\"pullRequests\":" + page)
        }
        if let shape = selected.shape {
            for number in revisions.withLock({ Array($0.keys) }) {
                if arguments.contains(where: { $0.contains("pullRequest(number:\(number))") }) {
                    return try shape.response(number: number, revisions: revisions.withLock { $0 })
                }
            }
        }
        if arguments.contains(where: { $0.contains("pullRequest(number:2)") }) {
            return try Fixture.response(",\"pullRequest\":" + current().pull(extra: lifetime))
        }
        guard arguments.contains(where: {
            $0.split(whereSeparator: { $0.isWhitespace }).suffix(4) == [
                "id",
                "nameWithOwner",
                "}",
                "}",
            ]
        })
        else {
            throw unexpectedCall()
        }
        return Fixture.response()
    }

    var discussion: GitHubDiscussion {
        GitHubDiscussion(
            graph: { [self] in try github.graph($0, revision: current) },
            rest: { [self] in try github.rest($0, revision: current()) },
            writesEnabled: true,
        )
    }
}

import Foundation
import MrReviewAPI
import MrReviewDocuments

/// Only the local operator can associate a checkout with a Codex conversation.
/// Rotate the opaque consent ID even when relinking the same conversation.
struct AgentRoute: Codable, Equatable, Sendable {
    let id: String
    let registration: String
    let thread: String?

    var publicAgent: ReviewAgent {
        ReviewAgent(id: id, forksConversation: thread != nil)
    }
}

struct AgentBindings: Sendable {
    let directory: URL

    init(_ installation: Installation) {
        directory = installation.home.appending(path: "agents")
    }

    private func file(_ series: String) -> URL {
        directory.appending(path: digest(Data(series.utf8)) + ".json")
    }

    func read(_ series: String, identity: String) throws -> AgentRoute? {
        let path = file(series)
        guard FileManager.default.fileExists(atPath: path.path) else { return nil }
        try Installation.secureDirectory(directory)
        let route = try JSONDecoder().decode(AgentRoute.self, from: Data(contentsOf: path))
        guard route.registration == identity else { return nil }
        return route
    }

    func bind(_ series: String, identity: String, thread: String?) throws -> AgentRoute {
        if let thread, UUID(uuidString: thread) == nil {
            throw Access.invalid
        }
        try Installation.secureDirectory(directory.deletingLastPathComponent())
        try Installation.secureDirectory(directory)
        let route = AgentRoute(
            id: UUID().uuidString.lowercased(),
            registration: identity,
            thread: thread,
        )
        try reviewJSON(route).write(to: file(series), options: .atomic)
        return route
    }

    func unbind(_ series: String) throws {
        try FileManager.default.removeItem(at: file(series))
    }

    func reset() throws {
        if FileManager.default.fileExists(atPath: directory.path) {
            try FileManager.default.removeItem(at: directory)
        }
    }
}

enum AgentCommand {
    static func run(
        _ args: [String],
        installation: Installation,
        environment: [String: String] = ProcessInfo.processInfo.environment,
    ) async throws -> Data {
        do {
            return try await execute(args, installation: installation, environment: environment)
        } catch let error as DiscussionError {
            throw HostProblem(CheckoutCommand.printable(error.localizedDescription))
        } catch let error as DocumentError {
            throw HostProblem(CheckoutCommand.printable(error.localizedDescription))
        }
    }

    private static func execute(
        _ args: [String],
        installation: Installation,
        environment: [String: String],
    ) async throws -> Data {
        guard args.count >= 3 else { throw Access.invalid }
        let path = args[2].components(separatedBy: "/")
        guard path.count == 2, path[0] == "Plans", !["", ".", ".."].contains(path[1]) else {
            throw Access.invalid
        }
        let series = path[1]
        let library = try PlanLibrary(root: installation.checkout)
        let identity = try library.seriesIdentity(series: series)
        let bindings = AgentBindings(installation)
        let flags = args.dropFirst(3)
        switch args[1] {
            case "bind":
                let thread: String?
                if Array(flags) == ["--fresh"] {
                    thread = nil
                } else if Array(flags) == ["--current"] {
                    guard let current = environment["CODEX_THREAD_ID"],
                          UUID(uuidString: current) != nil
                    else {
                        throw HostProblem(
                            "Run --current from the originating Codex conversation or supply its ID with --thread.",
                        )
                    }
                    thread = current
                } else {
                    thread = try Options(flags, allowed: ["--thread"]).require("--thread")
                }
                return try reviewJSON(bindings.bind(series, identity: identity, thread: thread))
            case "unbind" where flags.isEmpty:
                try bindings.unbind(series)
                return Data("Removed the private Codex connection.".utf8)
            case "show" where flags.isEmpty:
                return try reviewJSON(bindings.read(series, identity: identity))
            case "batch":
                let options = try Options(flags, allowed: ["--request", "--acp"])
                let request = try options.require("--request")
                guard let route = try bindings.read(series, identity: identity),
                      let thread = route.thread
                else {
                    throw HostProblem(
                        "Link the originating conversation first or copy this request into an authorized agent chat.",
                    )
                }
                let agent = try CodexAgent(
                    installation: installation,
                    adapter: options.require("--acp"),
                    environment: environment,
                )
                let preview = try checkBatch(
                    installation.checkout,
                    series: series,
                    request: request,
                    reserve: false,
                )
                guard let prompt = preview.handoff(series: series) else { throw Access.stale }
                let result = try await agent.run(prompt, origin: thread, batch: true) {
                    guard try bindings.read(series, identity: identity) == route, try checkBatch(
                        installation.checkout,
                        series: series,
                        request: request,
                        reserve: true,
                    ) == preview else { throw Access.stale }
                }
                return try reviewJSON(["agentResponse": result, "request": request])
            default: throw Access.invalid
        }
    }

    private static func checkBatch(
        _ checkout: URL,
        series: String,
        request: String,
        reserve: Bool,
    ) throws -> ReviewBatch {
        let tree = ReviewTree(checkout: checkout, series: series)
        let raw = try tree.git("rev-parse", "--revs-only", "HEAD")
        let head = String(decoding: raw, as: UTF8.self).trimmingCharacters(in: .newlines)
        let parent = head.isEmpty ? nil : head
        let library = try PlanLibrary(root: checkout)
        return try library.validateBatchDispatch(
            series: series,
            requestID: request,
            head: parent,
            reserve: reserve,
        )
    }
}

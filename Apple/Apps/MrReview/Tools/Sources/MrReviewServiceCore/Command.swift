import Darwin
import Foundation
import Logging
import MrReviewAPI
import ServiceLifecycle

public enum HostCommand {
    public static func run(arguments: [String]) async -> Int32 {
        do {
            guard arguments.count >= 2, arguments[0].hasPrefix("/") else { throw Access.invalid }
            umask(0o077)
            let checkout = URL(filePath: arguments[0])
            let home = ProcessInfo.processInfo.environment["MR_REVIEW_HOME"]
                .map { URL(filePath: $0) }
                ?? URL.applicationSupportDirectory.appending(path: "Mr Review")
            let installation = Installation(checkout: checkout, parent: home)
            let output = try await execute(Array(arguments.dropFirst()), installation: installation)
            if let output {
                FileHandle.standardOutput.write(output)
                FileHandle.standardOutput.write(Data([10]))
            }
            return 0
        } catch {
            FileHandle.standardError.write(Data("mr-review: \(explanation(error))\n".utf8))
            return 1
        }
    }

    static func execute(_ args: [String], installation: Installation) async throws -> Data? {
        let command: LocalCommand
        switch args.first {
            case "admin":
                // The Server app only talks to the live owner. Never fall through
                // to the CLI's offline path, even if the service just stopped.
                return try administer(Array(args.dropFirst()), socket: installation.socket)
            case "worktree": command = try .worktree(WorktreeCommand(args))
            case "repository", "plan", "pull": command = try .catalog(PullCatalogCommand(args))
            case "code-recover":
                guard args
                    .count == 3 ||
                    (args
                        .count == 5 && args[3] == "--discarded" && UUID(uuidString: args[4]) !=
                        nil),
                    PullID.validRepository(args[1]), let number = Int(args[2]),
                    number > 0 else { throw Access.invalid }
                command = .catalog(.recover(
                    PullID(repository: args[1], number: number),
                    args.count == 5 ? UUID(uuidString: args[4]) : nil,
                ))
            case "code-origin":
                guard args.count == 4, PullID.validRepository(args[1]), let number = Int(args[2]),
                      number > 0 else { throw Access.invalid }
                command = .catalog(.origin(
                    PullID(repository: args[1], number: number),
                    args[3] == "remove" ? nil : args[3],
                ))
            case "evidence": command = try .catalog(.evidence(PullEvidenceCommand(args)))
            case "rules": command = try .catalog(.rules(PullRuleCommand(args)))
            case "maintenance", "read":
                var local = args
                let worktree: UUID?
                if args.dropLast().last == "--worktree" {
                    guard let id = UUID(uuidString: args.last ?? "") else { throw Access.invalid }
                    local.removeLast(2)
                    worktree = id
                } else {
                    worktree = nil
                }
                if args.first == "maintenance" {
                    command = try .maintenance(MaintenanceCommand(local), worktree: worktree)
                } else {
                    guard local.count == 2 else { throw Access.invalid }
                    command = .read(local[1], worktree: worktree)
                }
            case "agent": return try await AgentCommand.run(args, installation: installation)
            case "clearance": return try ClearanceCommand.run(args, installation: installation)
            case "batch": return try BatchCommand.run(args, checkout: installation.checkout)
            case "serve":
                let options = try Options(
                    args.dropFirst(),
                    allowed: ["--port", "--acp", "--tailscale", "--socket"],
                )
                guard let port = Int(options["--port"] ?? "8787"),
                      (1024 ... 65535).contains(port),
                      (options["--tailscale"] == nil) == (options["--socket"] == nil)
                else { throw Access.invalid }
                let agent = try options["--acp"].map { try CodexAgent(
                    installation: installation,
                    adapter: $0,
                ) }
                guard let lock = try installation.lock()
                else {
                    throw HostProblem("A process already owns this registration. Check status.")
                }
                defer { withExtendedLifetime(lock) {} }
                let proxy: ServeSocket? = if let host = options["--tailscale"],
                                             let path = options["--socket"]
                {
                    try ServeSocket(host: host, path: path, installation: installation)
                } else {
                    nil
                }
                try await serve(
                    proxy: proxy,
                    installation: installation,
                    lock: lock,
                    port: port,
                    agent: agent,
                )
                return nil
            case "audit-0011" where args.count == 1:
                return try installation.auditPreviousRelease()
            case "export-drafts" where args.count == 1:
                guard let lock = try installation.lock() else {
                    throw HostProblem("Stop the service before exporting private drafts.")
                }
                defer { withExtendedLifetime(lock) {} }
                _ = try installation.open(holding: lock, register: false)
                let drafts = try Checkpoints.pending(at: installation.store, holding: lock)
                return try JSONEncoder().encode(drafts)
            case "upgrade-api":
                guard args.count == 4, args[1] == "--from", !args[2].isEmpty,
                      args[3] == "--confirm" else { throw Access.invalid }
                guard let lock = try installation.lock() else {
                    throw HostProblem("Stop the service before advancing its API.")
                }
                defer { withExtendedLifetime(lock) {} }
                try installation.upgrade(from: args[2], holding: lock)
                return Data("Registration now uses API \(ReviewBuild.id).".utf8)
            case "reset":
                let confirm = args == ["reset", "--confirm"]
                guard confirm || args == ["reset", "--preview"] else {
                    throw HostProblem(
                        "Inspect reset --preview before clearing review progress and preferences. Pairing and private work stay registered.",
                    )
                }
                guard let lock = try installation.lock()
                else { throw HostProblem("Stop the active owner before resetting.") }
                defer { withExtendedLifetime(lock) {} }
                let identity = try installation.open(holding: lock, register: false)
                let report = try Checkpoints.reset(
                    at: installation.store,
                    checkout: installation.checkoutIdentity(identity),
                    confirm: confirm,
                    holding: lock,
                )
                return Data(report.utf8)
            case "status" where args.count == 1: command = .status
            case "list" where args.count == 1: command = .list
            case "devices" where args.count == 1: command = .devices
            case "revoke" where args.count == 2: command = .revoke(args[1])
            case "pair" where args == ["pair"] || args == ["pair", "--local"]:
                FileHandle.standardError.write(Data(
                    "Enter this address and code only in Mr Review. This grants full owner access to every plan. The code replaces any previous code and expires in five minutes.\n"
                        .utf8,
                ))
                command = .pair(local: args.count == 2)
            case "link":
                guard args.count >= 2 else { throw Access.invalid }
                let options = try Options(
                    args.dropFirst(2),
                    allowed: [
                        "--section",
                        "--revision",
                        "--from",
                        "--thread",
                        "--note",
                        "--worktree",
                    ],
                )
                let worktree = try options["--worktree"].map { raw in
                    guard let id = UUID(uuidString: raw) else { throw Access.invalid }
                    return id
                }
                command = .link(
                    args[1],
                    section: options["--section"],
                    revision: options["--revision"],
                    from: options["--from"],
                    thread: options["--thread"],
                    note: options["--note"],
                    worktree: worktree,
                )
            case "discussion", "guidance":
                return try DiscussionCommand.run(args, checkout: installation.checkout)
            case "prepare", "record", "check", "history", "source":
                return try CheckoutCommand.run(args, checkout: installation.checkout)
            default: throw Access.invalid
        }

        guard let lock = try installation.lock() else {
            return try Control.forward(command, to: installation.socket)
        }
        defer { withExtendedLifetime(lock) {} }
        let identity = try installation.open(holding: lock, register: false)
        let library = try Library(installation: installation, identity: identity, initialPort: nil)
        return try await library.perform(command)
    }

    private static func administer(_ args: [String], socket: URL) throws -> Data {
        let command: LocalCommand
        switch args {
            case ["status"]: command = .adminStatus
            case ["storage"]: command = .storage
            case let request where request.count == 2 && request[0] == "cleanup":
                guard PullGit.isHex(request[1], length: 64) else { throw Access.invalid }
                command = .cleanup(previewID: request[1])
            case ["devices"]: command = .devices
            case ["pair"]: command = .pair(local: false)
            case ["pair", "--local"]: command = .pair(local: true)
            case let request where request.count == 2 && request[0] == "revoke":
                guard let id = UUID(uuidString: request[1]) else { throw Access.invalid }
                command = .revoke(id.uuidString)
            default: throw Access.invalid
        }
        let reply = try Control.forward(command, to: socket)
        if case .revoke = command {
            return try JSONEncoder().encode(["revoked": true])
        }
        return reply
    }

    private static func serve(
        proxy: ServeSocket?,
        installation: Installation,
        lock: Ownership,
        port: Int,
        agent: CodexAgent?,
    ) async throws {
        // Framework diagnostics may contain request paths or credentials.
        // Emit only fixed, operation-level events through the service logger.
        let logger = Logging.Logger(label: "mr-review") { _ in SwiftLogNoOpLogHandler() }
        let host = ClosureService {
            let identity = try installation.open(holding: lock, register: true)
            let library = try Library(
                installation: installation,
                identity: identity,
                initialPort: port,
                remote: proxy?.server,
                model: agent,
            )
            try await library.refresh()
            let control = try Control(path: installation.socket)
            let (bindings, bound) = AsyncStream<Void>.makeStream()
            let ready = ClosureService {
                try await cancelWhenGracefulShutdown {
                    var iterator = bindings.makeAsyncIterator()
                    guard await iterator.next() != nil else { return }
                    if let proxy {
                        guard await iterator.next() != nil else { return }
                        try proxy.recordBoundSocket()
                    }
                    try await library.start(port: port)
                    FileHandle.standardError.write(Data(
                        "Mr Review is ready. Use ./mr-review pair to connect. Stop with Ctrl-C.\n"
                            .utf8,
                    ))
                }
                // Only the binding wait needs cancellation. Wrapping gracefulShutdown()
                // too can cancel its waiter before it receives the same shutdown signal.
                try await gracefulShutdown()
            }
            var listeners: [any Service] = try [
                Listener(library: library, route: .local(port, identity)).application(
                    logger: logger,
                    bound: bound,
                ),
            ]
            if let proxy {
                try listeners.append(Listener(library: library, route: .serve(proxy)).application(
                    logger: logger,
                    bound: bound,
                ))
            }
            let observation = CheckoutObservation(library: library, checkout: installation.checkout)
            let local = ClosureService {
                do {
                    try await cancelWhenGracefulShutdown { try await control.run(library: library) }
                } catch is CancellationError {}
            }
            let clearance = ClosureService {
                do {
                    try await cancelWhenGracefulShutdown {
                        try await ClearanceReports.monitor(
                            checkout: installation.checkout,
                            home: installation.home,
                        )
                    }
                } catch is CancellationError {}
            }
            let pulls = ClosureService {
                do {
                    try await cancelWhenGracefulShutdown {
                        while !Task.isCancelled {
                            await library.observePulls()
                            try await Task.sleep(for: .seconds(10))
                        }
                    }
                } catch is CancellationError {}
            }
            let group = ServiceGroup(
                services: listeners + [local, observation, pulls, clearance, ready],
                logger: logger,
            )
            do {
                try await group.run()
                await library.shutdown()
            } catch {
                library.diagnostics.record(.startupFailed, .zero)
                await library.shutdown()
                throw HostProblem(
                    "Service failed to start or stopped unexpectedly. Check the loopback port, Serve socket, checkout and private registration.",
                )
            }
        }
        var configuration = ServiceGroupConfiguration(
            services: [.init(service: host)],
            gracefulShutdownSignals: [.sigint, .sigterm],
            logger: logger,
        )
        configuration.maximumGracefulShutdownDuration = .seconds(30)
        configuration.maximumCancellationDuration = .seconds(10)
        try await ServiceGroup(configuration: configuration).run()
    }
}

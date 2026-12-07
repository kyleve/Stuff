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
            case "agent": return try await AgentCommand.run(args, installation: installation)
            case "clearance": return try ClearanceCommand.run(args, installation: installation)
            case "batch": return try BatchCommand.run(args, checkout: installation.checkout)
            case "serve":
                let options = try Options(args.dropFirst(), allowed: ["--port", "--acp"])
                guard let port = Int(options["--port"] ?? "8787"),
                      (1024 ... 65535).contains(port) else { throw Access.invalid }
                let agent = try options["--acp"].map { try CodexAgent(
                    installation: installation,
                    adapter: $0,
                ) }
                guard let lock = try installation.lock()
                else {
                    throw HostProblem("A process already owns this registration. Check status.")
                }
                defer { withExtendedLifetime(lock) {} }
                try await serve(
                    installation: installation,
                    lock: lock,
                    port: port,
                    agent: agent,
                )
                return nil
            case "export-drafts" where args.count == 1:
                guard let lock = try installation.lock() else {
                    throw HostProblem("Stop the service before exporting private drafts.")
                }
                defer { withExtendedLifetime(lock) {} }
                let drafts = try Checkpoints.pending(at: installation.store, holding: lock)
                return try JSONEncoder().encode(drafts)
            case "reset":
                let discard = args == ["reset", "--confirm", "--discard-drafts"]
                guard discard || args == ["reset", "--confirm"] else {
                    throw HostProblem(
                        "Reset discards grants, identity, cache and any private work. Stop the service and use reset --confirm to accept that loss.",
                    )
                }
                guard let lock = try installation.lock()
                else { throw HostProblem("Stop the active owner before resetting.") }
                defer { withExtendedLifetime(lock) {} }
                if !discard {
                    let drafts: [String: [ReviewDraft]]
                    do { drafts = try Checkpoints.pending(at: installation.store, holding: lock) }
                    catch {
                        throw HostProblem(
                            "Cannot verify private drafts. Preserve the registration and use its matching build to export them, or explicitly reset --confirm --discard-drafts.",
                        )
                    }
                    let count = drafts.values.reduce(0) { $0 + $1.count }
                    guard count == 0 else {
                        throw HostProblem(
                            "\(count) private draft versions remain. Save a private copy with export-drafts before using reset --confirm --discard-drafts.",
                        )
                    }
                }
                try installation.reset(holding: lock)
                return Data("Private registration cleared. Restart and pair again.".utf8)
            case "status" where args.count == 1: command = .status
            case "list" where args.count == 1: command = .list
            case "grants" where args.count == 1: command = .grants
            case "read" where args.count == 2: command = .read(args[1])
            case "revoke" where args.count == 2: command = .revoke(args[1])
            case "pair":
                let write = args.last == "--write"
                let options = try Options(
                    args.dropFirst().dropLast(write ? 1 : 0),
                    allowed: ["--plan"],
                )
                FileHandle.standardError
                    .write(
                        Data(
                            "Secret pairing credential. Paste only into Mr Review. Never post or log it.\n"
                                .utf8,
                        ),
                    )
                command = .pair(options["--plan"], write: write)
            case "link":
                guard args.count >= 2 else { throw Access.invalid }
                let options = try Options(
                    args.dropFirst(2),
                    allowed: ["--section", "--revision", "--from", "--thread", "--note"],
                )
                command = .link(
                    args[1],
                    section: options["--section"],
                    revision: options["--revision"],
                    from: options["--from"],
                    thread: options["--thread"],
                    note: options["--note"],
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

    private static func serve(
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
                model: agent,
            )
            try await library.refresh()
            let control = try Control(path: installation.socket)
            let app = try Listener(library: library, port: port).application(
                identity: identity,
                logger: logger,
            )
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
            let group = ServiceGroup(services: [app, local, observation, clearance], logger: logger)
            do {
                try await group.run()
                await library.shutdown()
            } catch {
                await library.shutdown()
                throw HostProblem(
                    "Service failed to start or stopped unexpectedly. Check the loopback port, checkout and private registration.",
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

import Foundation

/// Only an operator-supplied adapter in the trusted installation can run.
/// The app sends an opaque destination ID. Neither Git nor the listener can
/// select a process, command, mode, provider or source conversation.
struct CodexAgent: AnswerModel {
    let installation: Installation
    let adapter: URL
    let codex: URL
    let wrapper: URL

    init(
        installation: Installation,
        adapter: String,
        environment: [String: String] = ProcessInfo.processInfo.environment,
    ) throws {
        self.installation = installation
        self.adapter = try Self.executable(adapter)
        codex = try Self.executable(environment["MR_REVIEW_CODEX"] ?? "")
        wrapper = try Self.executable(environment["MR_REVIEW_CODEX_WRAPPER"] ?? "")
    }

    private static func executable(_ path: String) throws -> URL {
        guard path.hasPrefix("/"), FileManager.default.isExecutableFile(atPath: path) else {
            throw HostProblem(
                "Use ./mr-review with an absolute codex-acp executable and Codex on PATH. Check the trusted installation.",
            )
        }
        return URL(filePath: path).resolvingSymlinksInPath()
    }

    func route(series: String, identity: String) -> AgentRoute? {
        guard let saved = try? AgentBindings(installation).read(series, identity: identity)
        else { return nil }
        // A queued confirmation must not follow an operator switching executables.
        guard let policy = try? Data(contentsOf: wrapper.deletingLastPathComponent()
            .appending(path: "policy.json")) else { return nil }
        let home = ProcessInfo.processInfo.environment["CODEX_HOME"] ?? NSHomeDirectory()
        let key = [
            saved.id,
            saved.thread ?? "",
            adapter.path,
            codex.path,
            wrapper.path,
            digest(policy),
            home,
        ].joined(separator: "\0")
        return AgentRoute(id: digest(Data(key.utf8)), registration: identity, thread: saved.thread)
    }

    func answer(
        _ prompt: String,
        route: AgentRoute,
        authorize: @escaping @Sendable () async throws -> Void,
    ) async throws -> String {
        try await run(prompt, origin: route.thread, batch: false, authorize: authorize)
    }

    func codeAnswer(
        _ prompt: String,
        route: AgentRoute,
        authorize: @escaping @Sendable () async throws -> Void,
    ) async throws -> String {
        try await run(
            prompt,
            origin: route.thread,
            batch: false,
            excerptOnly: true,
            authorize: authorize,
        )
    }

    func run(
        _ prompt: String,
        origin: String?,
        batch: Bool,
        excerptOnly: Bool = false,
        authorize: @escaping @Sendable () async throws -> Void,
    ) async throws -> String {
        let inherited = ProcessInfo.processInfo.environment
        var environment = inherited.filter { [
            "HOME",
            "USER",
            "LOGNAME",
            "PATH",
            "TMPDIR",
            "LANG",
            "LC_ALL",
            "SHELL",
            "CODEX_HOME",
        ].contains($0.key) }
        // A resumed Codex goal can start work before the batch has even
        // passed its final check. Disable goals at startup and for the thread.
        let batchWrapper = wrapper.deletingLastPathComponent().appending(path: "batch-codex")
        environment["CODEX_PATH"] = batch ? batchWrapper.path : wrapper.path
        environment["MR_REVIEW_CODEX"] = codex.path
        if excerptOnly {
            environment["MR_REVIEW_EXCERPT_ONLY"] = "1"
        } else {
            environment["MR_REVIEW_CHECKOUT"] = installation.checkout.path
        }
        environment["INITIAL_AGENT_MODE"] = batch ? "workspace-write" : "permission-profile:mr-review"
        // Codex discovers project tools and instructions from its working directory.
        // Only the restricted file reader needs the actual checkout for a question.
        let directory: URL
        if batch {
            directory = installation.checkout
            environment["CODEX_CONFIG"] = #"{"features":{"goals":false}}"#
        } else {
            directory = FileManager.default.temporaryDirectory.resolvingSymlinksInPath()
                .appending(
                    path: "mr-review-question-" + UUID().uuidString,
                    directoryHint: .isDirectory,
                )
            try FileManager.default.createDirectory(
                at: directory,
                withIntermediateDirectories: false,
                attributes: [.posixPermissions: 0o700],
            )
            environment["MR_REVIEW_AGENT_CWD"] = directory.path
        }
        defer {
            if !batch {
                try? FileManager.default.removeItem(at: directory)
            }
        }
        if !batch {
            let policy = wrapper.deletingLastPathComponent().appending(path: "policy.json")
            environment["CODEX_CONFIG"] = try String(contentsOf: policy, encoding: .utf8)
        }
        environment["NO_BROWSER"] = "1"
        return try await ACPConnection().turn(
            executable: adapter,
            environment: environment,
            directory: directory,
            origin: origin,
            batch: batch,
            prompt: prompt,
            authorize: authorize,
        )
    }
}

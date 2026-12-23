import Dispatch
import Foundation
import MrReviewAPI

/// A closed PR can retain its original base SHA after the branch advances.
/// Fetch that precise commit and the approved repository's PR ref, even for
/// forks. Each capture keeps its own refs until it publishes or fails.
struct PullGitFetch: Sendable {
    let base: String
    let number: Int
    let refetch: Bool
    private let prefix = "refs/incoming/" + UUID().uuidString

    var baseRef: String {
        prefix + "/base"
    }

    var headRef: String {
        prefix + "/head"
    }

    var cleanup: [String] {
        ["delete " + baseRef, "delete " + headRef]
    }

    func arguments(origin: String) -> [String] {
        [
            "fetch",
            "--atomic",
            "--quiet",
            "--no-tags",
            "--no-write-fetch-head",
            "--no-auto-maintenance",
            "--no-recurse-submodules",
        ]
            + (refetch ? ["--refetch"] : [])
            + [origin, "+\(base):\(baseRef)", "+refs/pull/\(number)/head:\(headRef)"]
    }
}

/// Only fixtures allow file transport.
protocol PullGitTransfer: Sendable {
    func fetch(root: URL, repository: String, request: PullGitFetch) throws
    func image(root: URL, repository: String, pointer: Data) throws -> Data
}

struct GitHubTransfer: PullGitTransfer {
    func fetch(root: URL, repository: String, request: PullGitFetch) throws {
        _ = try PullGitProcess.remote(
            root,
            repository: repository,
            arguments: request.arguments(origin: "origin"),
            input: nil,
        )
    }

    func image(root: URL, repository: String, pointer: Data) throws -> Data {
        // HEAD remains unborn in this dedicated bare store. git-lfs cannot
        // discover a PR's .lfsconfig via a working directory, index or HEAD.
        try PullGitProcess.remote(root, repository: repository, arguments: [
            "lfs",
            "smudge",
        ], input: pointer)
    }
}

enum PullGitProcess {
    private static func localArguments(_ root: URL) throws -> [String] {
        try Installation.secureDirectory(root)
        return [
            "git",
            "--no-replace-objects",
            "--git-dir=" + root.path,
            "-C",
            root.path,
        ]
    }

    static func local(_ root: URL, _ arguments: [String]) throws -> Data {
        try ReviewProcess.run(localArguments(root) + arguments)
    }

    static func compact(_ root: URL) throws {
        try ReviewProcess.compact(localArguments(root))
    }

    static func readBlobs(_ root: URL, oids: [String]) throws -> Data {
        try ReviewProcess.readBlobs(localArguments(root), oids: oids)
    }

    static func updateRefs(_ root: URL, commands: [String]) throws {
        try ReviewProcess.updateRefs(localArguments(root), commands: commands)
    }

    /// Local object reads always disable network access. Only explicit fetch
    /// and single-pointer image requests need the trusted installation's gh.
    static func remote(
        _ root: URL,
        repository: String,
        arguments: [String],
        input: Data?,
    ) throws -> Data {
        guard PullID.validRepository(repository) else { throw Access.invalid }
        try Task.checkCancellation()
        let origin = "https://github.com/\(repository).git"
        let process = Process()
        process.currentDirectoryURL = root
        process.executableURL = URL(filePath: "/usr/bin/git")
        process.arguments = [
            "--no-replace-objects",
            "--git-dir=" + root.path,
            "-c",
            "core.hooksPath=/dev/null",
            "-c",
            "core.fsmonitor=false",
            "-c",
            "http.followRedirects=false",
            "-c",
            "credential.interactive=false",
            "-c",
            "credential.helper=",
            "-c",
            "credential.https://github.com.helper=!gh auth git-credential",
            "-c",
            "remote.origin.url=" + origin,
            "-c",
            "lfs.url=" + origin + "/info/lfs",
            "-c",
            "lfs.basictransfersonly=true",
            "-c",
            "fetch.fsckObjects=true",
        ] + arguments
        let inherited = ProcessInfo.processInfo.environment
        var environment = [
            "GIT_CONFIG_NOSYSTEM": "1",
            "GIT_CONFIG_GLOBAL": "/dev/null",
            "GIT_NO_LAZY_FETCH": "1",
            "GIT_ALLOW_PROTOCOL": "https",
            "GIT_TERMINAL_PROMPT": "0",
            "GH_PROMPT_DISABLED": "1",
            "LC_ALL": "C",
        ]
        for key in [
            "HOME",
            "GH_CONFIG_DIR",
            "GH_TOKEN",
            "GITHUB_TOKEN",
            "XDG_CONFIG_HOME",
            "TMPDIR",
        ] {
            environment[key] = inherited[key]
        }
        // Run helpers in the private store, never from a relative PATH element.
        let paths = (inherited["PATH"] ?? "").split(separator: ":").filter { $0.hasPrefix("/") }
        environment["PATH"] = (["/usr/bin", "/bin"] + paths.map(String.init)).joined(separator: ":")
        process.environment = environment
        if let input {
            // Only canonical, tiny LFS pointers are fed to the helper. Write
            // before launch so an absent helper cannot break a writer pipe.
            guard input.count <= 1024 else { throw Access.invalid }
            let pipe = Pipe()
            try pipe.fileHandleForWriting.write(contentsOf: input)
            try pipe.fileHandleForWriting.close()
            process.standardInput = pipe.fileHandleForReading
        } else {
            process.standardInput = FileHandle.nullDevice
        }
        let output = Pipe()
        process.standardOutput = output
        // Errors can include a signed download address or credential details.
        process.standardError = FileHandle.nullDevice
        try process.run()
        let deadline = DispatchWorkItem {
            if process.isRunning {
                process.terminate()
            }
        }
        // The first comparison can require a full Git history download.
        DispatchQueue.global().asyncAfter(deadline: .now() + 300, execute: deadline)
        defer {
            deadline.cancel()
            if process.isRunning {
                process.terminate()
            }
            try? output.fileHandleForReading.close()
            process.waitUntilExit()
        }
        var data = Data()
        while let bytes = try output.fileHandleForReading.read(upToCount: 65536), !bytes.isEmpty {
            try Task.checkCancellation()
            guard data.count + bytes.count <= PullGit.maxImageBytes else { throw Access.invalid }
            data.append(bytes)
        }
        process.waitUntilExit()
        guard process.terminationReason == .exit, process.terminationStatus == 0 else {
            throw HostProblem(input == nil
                ? "Could not fetch the selected GitHub comparison. Check access and refresh."
                :
                "Could not download this snapshot. Check git-lfs and repository access, then retry.")
        }
        return data
    }
}

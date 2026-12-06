import Foundation

/// Only use Git to enumerate tracked and nonignored working files. No checkout,
/// attribute expansion, external diff, text conversion, object fetch, or shell.
struct Checkout: Sendable {
    let root: URL
    let directory: FileTree
    let git: URL
    let identity: String

    init(root: URL) throws {
        let root = root.standardizedFileURL
        let directory = try FileTree(root: root)
        let metadata = root.appendingPathComponent(".git")
        let git: URL
        if try directory.isRegular(".git") {
            let pointer = try Self.line(directory.read(".git", limit: 8192))
            guard pointer.hasPrefix("gitdir: ")
            else { throw DocumentError.invalid("Invalid worktree.") }
            git = URL(fileURLWithPath: String(pointer.dropFirst(8)), relativeTo: root)
                .standardizedFileURL
            // Only accept a linked worktree whose administration directory points back.
            let back = try Self.line(FileTree(root: git).read("gitdir", limit: 8192))
            guard URL(fileURLWithPath: back, relativeTo: git).standardizedFileURL.path == metadata
                .path
            else {
                throw DocumentError
                    .invalid("The worktree registration no longer matches this checkout.")
            }
        } else {
            git = metadata
        }
        let admin = try FileTree(root: git)
        let head = try Self.line(admin.read("HEAD", limit: 8192))
        self.root = root
        self.directory = directory
        self.git = git
        identity = try Identity.key([root.path, directory.identity(), admin.identity(), head])
    }

    private static func line(_ data: Data) throws -> String {
        guard let value = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .newlines),
              !value.isEmpty,
              !value.unicodeScalars.contains(where: CharacterSet.controlCharacters.contains)
        else { throw DocumentError.invalid("Malformed checkout metadata.") }
        return value
    }

    func verify() throws {
        guard try Checkout(root: root).identity == identity else {
            throw DocumentError.invalid("Checkout or branch changed. Register it again.")
        }
    }

    func paths() throws -> [String: Set<String>] {
        try verify()
        let command = Process()
        command.executableURL = URL(fileURLWithPath: "/usr/bin/git")
        command.arguments = [
            "--no-pager",
            "--no-optional-locks",
            "--literal-pathspecs",
            "--git-dir=\(git.path)",
            "--work-tree=\(root.path)",
            "-c",
            "core.fsmonitor=false",
            "-c",
            "core.hooksPath=/dev/null",
            "-c",
            "core.untrackedCache=false",
            "-c",
            "core.sparseCheckout=false",
            "ls-files",
            "-z",
            "--cached",
            "--others",
            "--exclude-standard",
            "--",
            "Plans/",
        ]
        command.currentDirectoryURL = root
        command.environment = [
            "PATH": "/usr/bin:/bin",
            "HOME": "/dev/null",
            "GIT_CONFIG_NOSYSTEM": "1",
            "GIT_CONFIG_GLOBAL": "/dev/null",
            "GIT_TERMINAL_PROMPT": "0",
            "GIT_NO_LAZY_FETCH": "1",
            "GIT_ALLOW_PROTOCOL": "",
            "LC_ALL": "C",
        ]
        command.standardInput = FileHandle.nullDevice
        command.standardError = FileHandle.nullDevice
        let pipe = Pipe()
        command.standardOutput = pipe
        try command.run()
        let deadline = DispatchWorkItem {
            if command.isRunning {
                command.terminate()
            }
        }
        DispatchQueue.global().asyncAfter(deadline: .now() + 10, execute: deadline)
        defer {
            deadline.cancel()
            if command.isRunning {
                command.terminate()
            }
            command.waitUntilExit()
        }
        var data = Data()
        while let part = try pipe.fileHandleForReading.read(upToCount: 65536), !part.isEmpty {
            data.append(part)
            guard data.count <= 16 * 1024 * 1024
            else { throw DocumentError.invalid("Plan inventory too large.") }
        }
        command.waitUntilExit()
        guard command.terminationStatus == 0
        else { throw DocumentError.invalid("Could not enumerate checkout.") }
        var bySeries: [String: Set<String>] = [:]
        for bytes in data.split(separator: 0) {
            guard let path = String(bytes: bytes, encoding: .utf8) else {
                throw DocumentError.invalid("Plan filenames must be UTF-8.")
            }
            let parts = path.split(separator: "/", maxSplits: 2).map(String.init)
            guard parts.count == 3, parts[0] == "Plans", Self.isSeries(parts[1]) else { continue }
            if let index = bySeries.index(forKey: parts[1]),
               !bySeries[index].key.utf8.elementsEqual(parts[1].utf8)
            {
                throw DocumentError.invalid("Two series names normalize to the same name.")
            }
            let entry = bySeries[parts[1], default: []].insert(parts[2])
            guard entry.memberAfterInsert.utf8.elementsEqual(parts[2].utf8) else {
                throw DocumentError.invalid("Two source paths normalize to the same name.")
            }
        }
        return bySeries
    }

    static func isSeries(_ name: String) -> Bool {
        FileTree.component(name) && name.range(
            of: #"^[0-9]{4}-[0-9]{2}-[0-9]{2}-.+$"#,
            options: .regularExpression,
        ) != nil
    }
}

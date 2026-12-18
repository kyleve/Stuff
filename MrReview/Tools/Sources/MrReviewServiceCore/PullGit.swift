import Foundation
import MrReviewAPI
import Synchronization

/// Each enabled repository has its own private bare store. Fetches can overlap.
/// The service rechecks the registration before returning the result.
struct PullGit: Sendable {
    let root: URL
    let repository: String
    let transfer: any PullGitTransfer

    init(root: URL, repository: String) {
        self.init(root: root, repository: repository, transfer: GitHubTransfer())
    }

    init(root: URL, repository: String, transfer: any PullGitTransfer) {
        self.root = root
        self.repository = repository
        self.transfer = transfer
    }

    static func isHex(_ value: String, length: Int) -> Bool {
        value.utf8.count == length && value.utf8.allSatisfy {
            (48 ... 57).contains($0) || (97 ... 102).contains($0)
        }
    }

    func git(_ arguments: [String]) throws -> Data {
        try PullGitProcess.local(root, arguments)
    }

    private func lines(_ arguments: [String]) throws -> [String] {
        let data = try git(arguments)
        guard let text = String(data: data, encoding: .utf8) else { throw Access.invalid }
        return text.split(separator: "\n").map(String.init)
    }

    private func commit(_ name: String) throws -> String {
        let result = try lines(["rev-parse", "--verify", name + "^{commit}"])
        guard result.count == 1, Self.isHex(result[0], length: 40) else { throw Access.invalid }
        return result[0]
    }

    private func identity(
        number: Int,
        baseRef: String,
        base: String,
        mergeBase: String,
        head: String,
    ) -> String {
        digest(Data([repository.lowercased(), String(number), baseRef, base, mergeBase, head]
                .joined(separator: "\0").utf8))
    }

    /// The owner lock excludes other processes. Inside the service only bootstrap
    /// and publication can write the same files. Never wait for a fetch here.
    private static let writes = Mutex(())

    private func initialize() throws {
        try Self.writes.withLock { _ in
            try Installation.secureDirectory(root)
            // An interrupted init can leave HEAD without an object store.
            let initialized = ["HEAD", "config", "objects", "refs"].allSatisfy {
                FileManager.default.fileExists(atPath: root.appending(path: $0).path)
            }
            if initialized {
                return
            }
            _ = try git([
                "init",
                "--bare",
                "--quiet",
                "--template=",
                "--initial-branch=unused",
                ".",
            ])
        }
    }

    /// The authorized GitHub summary selects immutable commits. A different
    /// PR in the stack may already have brought both into this private store.
    func pin(
        number: Int,
        baseRef: String,
        base: String,
        head: String,
        mergeBase: String? = nil,
    ) throws -> PullDiff {
        guard PullID.validRepository(repository), number > 0,
              !baseRef.utf8.contains(0), Self.isHex(base, length: 40), Self.isHex(head, length: 40)
        else { throw Access.invalid }
        try initialize()
        _ = try git(["check-ref-format", "refs/heads/" + baseRef])

        func compare() throws -> PullDiff {
            let common = try lines(["merge-base", "--all", base, head])
            guard let selected = mergeBase ?? (common.count == 1 ? common.first : nil),
                  common.contains(selected), Self.isHex(selected, length: 40)
            else {
                throw HostProblem("Could not establish a unique comparison base for this PR.")
            }
            let id = identity(
                number: number,
                baseRef: baseRef,
                base: base,
                mergeBase: selected,
                head: head,
            )
            return try manifest(id: id, base: base, mergeBase: selected, head: head)
        }

        let commits = try lines([
            "rev-parse",
            "--revs-only",
            base + "^{commit}",
            head + "^{commit}",
        ])
        let present = commits == [base, head]
        if present {
            let comparison: PullDiff?
            do {
                comparison = try compare()
            } catch let error as HostProblem {
                // Only check connectivity on failure. An intact graph means
                // that another transfer cannot fix the comparison error.
                let missing = try git([
                    "rev-list",
                    "--objects",
                    "--quiet",
                    "--missing=print",
                    base,
                    head,
                    "--",
                ])
                guard missing.starts(with: "?".utf8) else { throw error }
                comparison = nil
            }
            if let comparison {
                return try publish(comparison, removing: [])
            }
        }

        // If both tips survived the loss of a tree or blob, ordinary negotiation
        // tells GitHub that we already have those objects. Repair just this case.
        let request = PullGitFetch(base: base, number: number, refetch: present)
        do {
            try transfer.fetch(root: root, repository: repository, request: request)
            guard try commit(request.baseRef) == base, try commit(request.headRef) == head else {
                throw HostProblem(
                    "The PR moved while its history was loading. Refresh the comparison.",
                )
            }
            return try publish(compare(), removing: request.cleanup)
        } catch {
            try PullGitProcess.updateRefs(root, commands: request.cleanup)
            throw error
        }
    }

    private func publish(_ diff: PullDiff, removing cleanup: [String]) throws -> PullDiff {
        let prefix = "refs/comparisons/\(diff.id)"
        try Self.writes.withLock { _ in
            try Task.checkCancellation()
            try PullGitProcess.updateRefs(root, commands: [
                "update \(prefix)/base \(diff.base)",
                "update \(prefix)/merge \(diff.mergeBase)",
                "update \(prefix)/head \(diff.head)",
            ] + cleanup)
        }
        return diff
    }

    func load(number: Int, baseRef: String, id: String) throws -> PullDiff {
        guard Self.isHex(id, length: 64) else { throw Access.invalid }
        let prefix = "refs/comparisons/\(id)/"
        let base = try commit(prefix + "base")
        let common = try commit(prefix + "merge")
        let head = try commit(prefix + "head")
        guard id == identity(
            number: number,
            baseRef: baseRef,
            base: base,
            mergeBase: common,
            head: head,
        )
        else { throw Access.invalid }
        return try manifest(id: id, base: base, mergeBase: common, head: head)
    }

    /// Only trusted, validated commit IDs from the pinned comparison reach
    /// this lookup. Check the returned path bytes and mode even for literal
    /// pathspecs, which can also select a directory.
    func blob(commit: String, path: String) throws -> Data {
        guard let bytes = try optionalBlob(commit: commit, path: path, limit: Self.maxTextBytes)
        else { throw HostProblem("The requested file is missing from this revision.") }
        return bytes
    }

    func optionalBlob(commit: String, path: String, limit: Int) throws -> Data? {
        let components = path.split(separator: "/", omittingEmptySubsequences: false)
        guard Self.isHex(commit, length: 40), !path.isEmpty, path.utf8.count <= 4096,
              !path.utf8.contains(0), components.count <= 128,
              !components.contains(where: { $0.isEmpty || $0 == "." || $0 == ".." })
        else { throw Access.invalid }
        let record = try git(["ls-tree", "-z", commit, "--", ":(literal)" + path])
        if record.isEmpty {
            return nil
        }
        guard let tab = record.firstIndex(of: 9),
              record.dropFirst(tab + 1) == Data(path.utf8) + Data([0])
        else {
            throw HostProblem("The requested file is missing from this revision.")
        }
        let fields = String(decoding: record[..<tab], as: UTF8.self).split(separator: " ")
        guard fields.count == 3, ["100644", "100755"].contains(fields[0]),
              fields[1] == "blob"
        else {
            throw HostProblem("Only regular files can supply review settings or plan evidence.")
        }
        return try bytes(String(fields[2]), limit: limit)
    }

    static let maxTextBytes = 2 * 1024 * 1024
    static let maxImageBytes = 16 * 1024 * 1024

    func bytes(_ oid: String, limit: Int) throws -> Data {
        guard Self.isHex(oid, length: 40) else { throw Access.invalid }
        let sizes = try lines(["cat-file", "-s", oid])
        guard sizes.count == 1, let size = Int(sizes[0]), (0 ... limit).contains(size) else {
            throw HostProblem("This file exceeds the reader's size limit. Inspect it in Git.")
        }
        let data = try git(["cat-file", "blob", oid])
        guard data.count == size else { throw Access.invalid }
        return data
    }
}

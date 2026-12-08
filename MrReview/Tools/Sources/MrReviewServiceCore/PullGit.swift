import Foundation
import MrReviewAPI

/// Each enabled repository has its own private bare store. The service serializes
/// operations there and rechecks the registration before returning the result.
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

    /// Fetch only the approved repository's refs, including the server's PR ref
    /// for forks. Never trust a fork URL or use a paired checkout as a worktree.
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
        try Installation.secureDirectory(root)
        _ = try git(["init", "--bare", "--quiet", "--template=", "--initial-branch=unused", "."])
        _ = try git(["check-ref-format", "refs/heads/" + baseRef])
        // A closed PR can retain its original base SHA after the branch advances.
        // Fetch that precise commit and the approved repository's PR ref.
        try transfer.fetch(root: root, repository: repository, base: base, number: number)
        guard try commit("refs/incoming/base") == base,
              try commit("refs/incoming/head") == head
        else {
            throw HostProblem("The PR moved while its history was loading. Refresh the comparison.")
        }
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
        // The ID includes all three commits. An interrupted pin cannot expose
        // mixed generations. load requires all three refs and rechecks the ID.
        for (name, oid) in [("base", base), ("merge", selected), ("head", head)] {
            _ = try git(["update-ref", "refs/comparisons/\(id)/\(name)", oid])
        }
        return try manifest(id: id, base: base, mergeBase: selected, head: head)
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
        guard Self.isHex(commit, length: 40), !path.isEmpty, !path.hasPrefix("/"),
              !path.utf8.contains(0), !path.split(separator: "/").contains("..")
        else { throw Access.invalid }
        let record = try git(["ls-tree", "-z", commit, "--", ":(literal)" + path])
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
        return try bytes(String(fields[2]), limit: Self.maxTextBytes)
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

import Foundation
import MrReviewDocuments

/// Read blobs directly. A clean status can hide smudge filters, ignored
/// changes or skip-worktree files. Compare the bytes the reviewer will get.
struct ReviewTree {
    let checkout: URL
    let series: String

    func git(_ args: String...) throws -> Data {
        try ReviewProcess.run([
            "git",
            "--no-replace-objects",
            "-c",
            "core.fsmonitor=false",
            "-C",
            checkout.path,
        ] + args)
    }

    func reference(_ name: String) throws -> String {
        let data = try git("rev-parse", "--verify", name)
        return String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func claimFingerprint() throws -> String {
        try PlanLibrary(root: checkout).claimFingerprint(series: series)
    }

    func indexFingerprint() throws -> String {
        try digest(git("ls-files", "--stage", "-z"))
    }

    func index() throws -> String {
        try String(decoding: git("write-tree"), as: UTF8.self)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func blob(_ path: String, tree: String) throws -> Data {
        guard !path.hasPrefix("/"),
              !path.split(separator: "/").contains("..") else { throw Access.invalid }
        let entry = try git("ls-tree", "-z", tree, "--", ":(literal)" + path)
        guard entry.starts(with: Data("100644 blob ".utf8)) || entry
            .starts(with: Data("100755 blob ".utf8))
        else {
            throw HostProblem("Expected a regular staged file at \(path).")
        }
        return try git("cat-file", "blob", "\(tree):\(path)")
    }

    @discardableResult
    func staged(
        _ snapshot: ReviewScope,
        tree: String,
        sources: [String: String],
    ) throws -> [String: String] {
        let head = try reference("HEAD")
        guard snapshot.series == series, let plan = try planMap(tree: tree) else {
            throw HostProblem("The staged tree has no matching plan overview.")
        }
        do { try plan.requireMatch(snapshot) }
        catch { throw HostProblem(error.localizedDescription) }
        try preserveReviewHistory(head: head, proposed: tree)
        for (path, hash) in snapshot.files where path.hasPrefix("review/") {
            guard try digest(blob("Plans/\(series)/" + path, tree: tree)) == hash else {
                throw HostProblem("Stage the reviewed bytes for \(path) and check again.")
            }
        }
        let documents = try PlanLibrary(root: checkout)
        let claims = try documents.claimInventory(series: series)
        let stagedPaths = try paths(tree: tree)
        let publishedInputs = try planMap(tree: head)?.files ?? [:]
        let removed = try documents.deletedInputs(
            series: series,
            published: publishedInputs,
            current: snapshot,
        )
        guard stagedPaths.isDisjoint(with: removed.keys) else {
            throw HostProblem("Stage the reviewed page and figure deletions before publication.")
        }
        for path in stagedPaths where path.hasPrefix("review/") {
            if path.hasPrefix("review/checks/") {
                // Published claims must already survive unchanged in the index.
                // Every indexed claim must also be visible to live link discovery.
                // A newly proposed claim can still be waiting for its first add.
                guard try claims[path] == digest(blob("Plans/\(series)/" + path, tree: tree)) else {
                    throw HostProblem(
                        "Restore the exact staged check at \(path) before relying on review history.",
                    )
                }
            } else if snapshot.files[path] == nil {
                throw HostProblem("Reconcile extra staged review material in \(path).")
            }
        }
        for (path, hash) in sources {
            guard try digest(blob(path, tree: tree)) == hash
            else { throw HostProblem("Recheck the staged source \(path).") }
        }
        guard try documents.claimInventory(series: series) == claims else {
            throw HostProblem("Review checks changed during verification. Check again.")
        }
        guard try reference("HEAD") == head,
              try index() == tree
        else { throw HostProblem("The branch or index changed. Check again.") }
        return removed
    }

    func source(_ path: String) throws -> Data {
        try PlanLibrary(root: checkout).reviewSource(path: path)
    }

    func hasClaim(for fingerprint: String) throws -> Bool {
        var found = false
        try PlanLibrary(root: checkout).inspectClaims(series: series) { claim in
            if claim.fingerprint == fingerprint {
                found = true
            }
        }
        return found
    }

    func linked(in snapshot: ReviewScope) throws -> Set<String> {
        let expression =
            try NSRegularExpression(
                pattern: #"https://github\.com/[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+/pull/[0-9]+"#,
            )
        var urls = Set<String>()
        func collect(_ text: String) {
            for match in expression.matches(in: text, range: NSRange(
                text.startIndex...,
                in: text,
            )) {
                if let range = Range(match.range, in: text) {
                    urls.insert(String(text[range]))
                }
            }
        }
        let documents = try PlanLibrary(root: checkout)
        try documents.inspectClaims(series: series) { claim in
            for text in claim.github.evidence {
                collect(text)
            }
        }
        for (path, hash) in snapshot.files
            where path.hasSuffix(".md") || path.hasSuffix(".md.source")
        {
            let bytes = try documents.reviewSource(path: "Plans/\(series)/" + path)
            guard digest(bytes) == hash
            else { throw HostProblem("The plan changed during link discovery.") }
            collect(String(decoding: bytes, as: UTF8.self))
        }
        return urls
    }
}

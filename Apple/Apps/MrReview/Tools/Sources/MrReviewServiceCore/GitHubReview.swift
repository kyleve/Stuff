import Dispatch
import Foundation
import MrReviewDocuments

/// Only the local operator supplies repositories and dispositions. A link in
/// untrusted Markdown can require reconciliation, but cannot trigger a request.
struct LinkedReview: Codable, Sendable {
    let url: String
    let comparison: String?
    let dispositions: [String: FeedbackDecision]
}

struct FeedbackDecision: Codable, Sendable {
    let fingerprint: String
    let disposition: String
    let reason: String
}

struct RemoteEvidence: Codable, Equatable, Sendable {
    let url: String
    let base: String
    let head: String
    let comparison: String
    let feedback: [Feedback]

    struct Feedback: Codable, Equatable, Sendable {
        let url: String
        let fingerprint: String
        let unresolved: Bool
        let body: String
    }

    func assess(
        _ link: LinkedReview,
        evidence: inout [String],
        blockers: inout [String],
        unknowns: inout [String],
    ) {
        evidence.append("\(url) base \(base) head \(head) compared trees \(comparison)")
        for item in feedback {
            guard let decision = link.dispositions[item.url],
                  decision.fingerprint == item.fingerprint,
                  !decision.reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  ["addressed", "excluded", "outstanding"].contains(decision.disposition)
            else {
                if item
                    .unresolved
                {
                    blockers.append("Resolve or explain exclusion of \(item.url)")
                } else {
                    unknowns.append("Review feedback and record its disposition at \(item.url)")
                }
                continue
            }
            evidence
                .append(
                    "\(item.url) \(item.fingerprint) \(decision.disposition) — \(decision.reason)",
                )
            if decision
                .disposition == "outstanding" ||
                (item.unresolved && decision.disposition != "excluded")
            {
                blockers.append("Outstanding GitHub feedback at \(item.url)")
            }
        }
        let missing = Set(link.dispositions.keys).subtracting(feedback.map(\.url))
        unknowns += missing.sorted()
            .map { "Previously reviewed feedback disappeared. Reconcile \($0)." }
    }
}

/// Keep process execution in the trusted installation. Do not run a shell or
/// pass a checkout-provided URL, executable, Git alias or gh extension.
enum ReviewProcess {
    static func run(_ arguments: [String]) throws -> Data {
        try run(arguments, checkPullAccess: false)
    }

    /// Repacking can take longer than a read. Keep Git's default two-week
    /// prune grace and leave time for the owner command to refresh its report.
    static func compact(_ git: [String]) throws {
        _ = try run(
            git + ["gc", "--quiet", "--prune=2.weeks.ago"],
            checkPullAccess: false,
            timeout: 240,
        )
    }

    static func pullRequest(_ arguments: [String]) throws -> Data {
        try run(arguments, checkPullAccess: true)
    }

    /// Batch the inventory, log and sources for an added plan revision. As
    /// with ref transactions, finish writing a small pipe before launching Git.
    static func readBlobs(_ git: [String], oids: [String]) throws -> Data {
        let data = Data((oids.joined(separator: "\n") + "\n").utf8)
        guard data.count <= 1024, oids.allSatisfy({ PullGit.isHex($0, length: 40) })
        else { throw Access.invalid }
        let pipe = Pipe()
        try pipe.fileHandleForWriting.write(contentsOf: data)
        try pipe.fileHandleForWriting.close()
        return try run(
            git + ["cat-file", "--batch"],
            checkPullAccess: false,
            input: pipe.fileHandleForReading,
        )
    }

    /// Finish the small ref transaction even when a capture was cancelled.
    /// Otherwise a cancelled fetch could leave its incoming refs behind.
    static func updateRefs(_ git: [String], commands: [String]) throws {
        let data = Data((commands.joined(separator: "\n") + "\n").utf8)
        guard data.count <= 1024 else { throw Access.invalid }
        let pipe = Pipe()
        try pipe.fileHandleForWriting.write(contentsOf: data)
        try pipe.fileHandleForWriting.close()
        _ = try run(
            git + ["update-ref", "--stdin"],
            checkPullAccess: false,
            input: pipe.fileHandleForReading,
            cancellable: false,
        )
    }

    /// Pass review text through stdin. A private, unlinked file avoids both
    /// argv disclosure and a pipe deadlock on a large body or early gh exit.
    static func discussion(_ payload: Data) throws -> Data {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try Installation.secureDirectory(directory)
        let file = directory.appending(path: "input")
        try payload.write(to: file, options: .withoutOverwriting)
        let handle = try FileHandle(forReadingFrom: file)
        defer { handle.closeFile() }
        try FileManager.default.removeItem(at: directory)
        return try run(
            ["gh", "api", "--hostname", "github.com", "graphql", "--input", "-"],
            checkPullAccess: true,
            input: handle,
        )
    }

    private static func run(
        _ arguments: [String],
        checkPullAccess: Bool,
        input: FileHandle? = nil,
        cancellable: Bool = true,
        timeout: TimeInterval = 30,
    ) throws -> Data {
        let process = Process()
        if cancellable {
            try Task.checkCancellation()
        }
        if arguments.first == "git" {
            process.executableURL = URL(filePath: "/usr/bin/git")
            process.arguments = [
                "--no-pager",
                "--no-optional-locks",
                "-c",
                "core.hooksPath=/dev/null",
                "-c",
                "core.fsmonitor=false",
                "-c",
                "core.untrackedCache=false",
            ] + arguments.dropFirst()
            process.environment = [
                "PATH": "/usr/bin:/bin",
                "HOME": "/dev/null",
                "GIT_CONFIG_NOSYSTEM": "1",
                "GIT_CONFIG_GLOBAL": "/dev/null",
                "GIT_NO_LAZY_FETCH": "1",
                "GIT_ALLOW_PROTOCOL": "",
                "GIT_TERMINAL_PROMPT": "0",
                "LC_ALL": "C",
            ]
        } else {
            guard arguments.first == "gh" else { throw Access.invalid }
            process.executableURL = URL(filePath: "/usr/bin/env")
            process.arguments = arguments
            var environment = ProcessInfo.processInfo.environment
            environment["GH_PROMPT_DISABLED"] = "1"
            process.environment = environment
        }
        let output = Pipe()
        process.standardInput = input ?? FileHandle.nullDevice
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        try process.run()
        let deadline = DispatchWorkItem {
            if process.isRunning {
                process.terminate()
            }
        }
        DispatchQueue.global().asyncAfter(deadline: .now() + timeout, execute: deadline)
        defer {
            deadline.cancel()
            if process.isRunning {
                process.terminate()
            }
            process.waitUntilExit()
        }
        var data = Data()
        while let bytes = try output.fileHandleForReading.read(upToCount: 65536), !bytes.isEmpty {
            if cancellable {
                try Task.checkCancellation()
            }
            guard data.count + bytes.count <= 32 * 1024 * 1024 else { throw Access.invalid }
            data.append(bytes)
        }
        process.waitUntilExit()
        guard process.terminationReason == .exit, process.terminationStatus == 0,
              data.count <= 32 * 1024 * 1024
        else {
            // gh exits nonzero on GraphQL errors. Keep the envelope so the
            // caller can check the viewer even when a repository is missing.
            // Mutation decoders still reject every GraphQL error.
            if checkPullAccess, arguments.contains("graphql"), process.terminationReason == .exit,
               let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let errors = object["errors"] as? [[String: Any]], !errors.isEmpty
            {
                return data
            }
            if checkPullAccess, GitHubPulls.denied(data) {
                throw Access.denied
            }
            throw HostProblem(
                "Could not verify \(arguments.first ?? "review") data. Check access and retry.",
            )
        }
        return data
    }
}

struct GitHubReview {
    typealias Object = [String: Any]
    let url: String
    let repository: String
    let number: Int
    let invoke: ([String]) throws -> Data

    init(url: String, invoke: @escaping ([String]) throws -> Data = ReviewProcess.run) throws {
        let parts = url.split(separator: "/")
        guard parts.count == 6, let number = Int(parts[5]), number > 0,
              [parts[2], parts[3]].allSatisfy({ $0.range(
                  of: "^[A-Za-z0-9_][A-Za-z0-9_.-]*$",
                  options: .regularExpression,
              ) != nil }),
              url == "https://github.com/\(parts[2])/\(parts[3])/pull/\(number)"
        else { throw HostProblem("Use the canonical github.com pull request URL.") }
        self.url = url
        repository = "\(parts[2])/\(parts[3])"
        self.number = number
        self.invoke = invoke
    }

    private var incomplete: HostProblem {
        HostProblem("Incomplete or changing GitHub data for \(url). Check again.")
    }

    private func request(_ args: [String]) throws -> Object {
        let bytes = try invoke(["gh", "api", "--hostname", "github.com"] + args)
        guard let result = try JSONSerialization.jsonObject(with: bytes) as? Object,
              result["errors"] == nil else { throw incomplete }
        return result
    }

    private func text(_ item: Object, _ key: String) throws -> String {
        guard let value = item[key] as? String, !value.isEmpty else { throw incomplete }
        return value
    }

    private func sha(_ item: Object, _ key: String) throws -> String {
        let value = try text(item, key)
        guard value.range(of: "^[a-f0-9]{40}$", options: .regularExpression) != nil
        else { throw incomplete }
        return value
    }

    private func heads() throws -> (base: String, head: String) {
        let pr = try request(["repos/\(repository)/pulls/\(number)"])
        guard let base = pr["base"] as? Object, let head = pr["head"] as? Object,
              (pr["html_url"] as? String)?.lowercased() == url.lowercased()
        else { throw incomplete }
        return try (sha(base, "sha"), sha(head, "sha"))
    }

    private func tree(_ commit: String) throws -> String {
        let object = try request(["repos/\(repository)/git/commits/\(commit)"])
        guard try sha(object, "sha") == commit,
              let tree = object["tree"] as? Object else { throw incomplete }
        return try sha(tree, "sha")
    }

    private func pages(
        _ field: String,
        selection: String,
        thread: String? = nil,
    ) throws -> [Object] {
        let connection = "\(field)(first:100,after:$after){totalCount pageInfo{hasNextPage endCursor} nodes{id \(selection)}}"
        let query = if thread != nil {
            "query($id:ID!,$after:String){node(id:$id){... on PullRequestReviewThread{\(connection)}}}"
        } else {
            "query($idURL:URI!,$after:String){resource(url:$idURL){... on PullRequest{\(connection)}}}"
        }
        var cursor: String?
        var seen = Set<String>()
        var ids = Set<String>()
        var total: Int?
        var result: [Object] = []
        repeat {
            var args = [
                "graphql",
                "-f",
                "query=\(query)",
                "-f",
                thread.map { "id=\($0)" } ?? "idURL=\(url)",
            ]
            if let cursor {
                args += ["-f", "after=\(cursor)"]
            }
            let response = try request(args)
            guard let data = response["data"] as? Object,
                  let root = data[thread == nil ? "resource" : "node"] as? Object,
                  let page = root[field] as? Object, let count = page["totalCount"] as? Int,
                  total == nil || total == count, let nodes = page["nodes"] as? [Object],
                  let info = page["pageInfo"] as? Object,
                  let more = info["hasNextPage"] as? Bool else { throw incomplete }
            total = count
            for node in nodes {
                guard try ids.insert(text(node, "id")).inserted else { throw incomplete }
                result.append(node)
            }
            cursor = more ? try text(info, "endCursor") : nil
            if let cursor, !seen.insert(cursor).inserted {
                throw incomplete
            }
        } while cursor != nil
        guard result.count == total else {
            throw incomplete
        }
        return result
    }

    private func collect() throws -> [RemoteEvidence.Feedback] {
        var result: [RemoteEvidence.Feedback] = []
        func append(_ items: [Object], unresolved: Bool, metadata: String = "") throws {
            guard let first = items.first, let link = first["url"] as? String,
                  link.hasPrefix(url + "#") else { throw incomplete }
            let bytes = try JSONSerialization.data(withJSONObject: items, options: [.sortedKeys])
            let version = digest(Data("\(metadata)\n".utf8) + bytes)
            let bodies = try items.map { item in
                guard let body = item["body"] as? String else { throw incomplete }
                let author = (item[
                    "author",
                ] as? Object)?["login"] as? String ?? "Unavailable author"
                var parts = try ["\(author) \(text(item, "url"))"]
                if let hunk = item["diffHunk"] as? String, !hunk.isEmpty {
                    parts.append(hunk)
                }
                parts.append(body)
                return parts.joined(separator: "\n")
            }
            result.append(.init(
                url: link,
                fingerprint: version,
                unresolved: unresolved,
                body: ([metadata] + bodies).filter { !$0.isEmpty }.joined(separator: "\n\n"),
            ))
        }
        let fields = "url body updatedAt author{login}"
        for comment in try pages("comments", selection: fields) {
            try append(
                [comment],
                unresolved: false,
            )
        }
        for review in try pages("reviews", selection: fields + " state submittedAt") {
            let state = try text(review, "state")
            guard state != "PENDING" else { throw incomplete }
            if state == "CHANGES_REQUESTED" || !(review["body"] as? String ?? "").isEmpty {
                try append([review], unresolved: false, metadata: state)
            }
        }
        for thread in try pages("reviewThreads", selection: "isResolved isOutdated path") {
            guard let resolved = thread["isResolved"] as? Bool,
                  let outdated = thread["isOutdated"] as? Bool else { throw incomplete }
            let id = try text(thread, "id")
            let comments = try pages(
                "comments",
                selection: fields + " path originalLine diffHunk",
                thread: id,
            )
            let path = try text(thread, "path")
            let line = (comments.first?["originalLine"] as? Int).map { ":\($0)" } ?? ""
            let context = "\(path)\(line) · \(outdated ? "outdated" : "current") · \(resolved ? "resolved" : "open") · \(id)"
            try append(comments, unresolved: !resolved, metadata: context)
        }
        guard Set(result.map(\.url)).count == result.count else { throw incomplete }
        return result.sorted { $0.url < $1.url }
    }

    func inspect() throws -> RemoteEvidence {
        let before = try heads()
        let compare =
            try request(["repos/\(repository)/compare/\(before.base)...\(before.head)?per_page=1"])
        guard let common = compare["merge_base_commit"] as? Object else { throw incomplete }
        let comparison = try [tree(sha(common, "sha")), tree(before.head)].joined(separator: "..")
        let feedback = try collect()
        guard try collect() == feedback, try heads() == before else { throw incomplete }
        return RemoteEvidence(
            url: url,
            base: before.base,
            head: before.head,
            comparison: comparison,
            feedback: feedback,
        )
    }

    func confirm(base: String, head: String) throws {
        guard try heads() == (base, head) else { throw incomplete }
    }

    func contains(_ commit: String, at head: String) throws -> Bool {
        if commit == head {
            return true
        }
        let compare = try request(["repos/\(repository)/compare/\(commit)...\(head)?per_page=1"])
        guard let common = compare["merge_base_commit"] as? Object else { throw incomplete }
        return try sha(common, "sha") == commit
    }
}

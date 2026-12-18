import Foundation
import MrReviewAPI
import MrReviewDocuments

enum BatchCommand {
    static func run(_ args: [String], checkout: URL) throws -> Data {
        guard args.count >= 3, args[0] == "batch" else { throw Access.invalid }
        let parts = args[2].components(separatedBy: "/")
        guard parts.count == 2, parts[0] == "Plans" else { throw Access.invalid }
        let series = parts[1]
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        do {
            let library = try PlanLibrary(root: checkout)
            let flags = args.dropFirst(3)
            switch args[1] {
                case "preview":
                    let selection: [String]?
                    if Array(flags) == ["--publication-only"] {
                        selection = []
                    } else {
                        let options = try Options(flags, allowed: ["--items"])
                        selection = options["--items"]?.components(separatedBy: ",")
                    }
                    let tree = ReviewTree(checkout: checkout, series: series)
                    let preview = try tree.previewBatch(library: library, requestIDs: selection)
                    return try encoder.encode(library.inspectBatch(
                        series: series,
                        requestID: preview.id,
                    ))
                case "show", "publish-check":
                    let options = try Options(flags, allowed: ["--request"])
                    let id = try options.require("--request")
                    if args[1] == "show" {
                        return try encoder.encode(library.inspectBatch(
                            series: series,
                            requestID: id,
                        ))
                    }
                    let tree = ReviewTree(checkout: checkout, series: series)
                    let parent = try tree.reference("HEAD")
                    return try library
                        .withBatchForPublication(
                            series: series,
                            requestID: id,
                            head: parent,
                        ) { current, batch in
                            let reviewed = try tree.verifyBatch(
                                current,
                                removed: batch.removedInputs,
                            )
                            guard try tree.reference("HEAD") == parent else {
                                throw HostProblem(
                                    "The branch changed during verification. Review again.",
                                )
                            }
                            return try encoder.encode([
                                "parent": parent,
                                "tree": reviewed,
                                "fingerprint": current.fingerprint,
                            ])
                        }
                case "start-edit", "reply":
                    let options = try Options(flags, allowed: ["--request", "--agent"])
                    let input = try CheckoutCommand.boundedRead(
                        .standardInput,
                        limit: DiscussionCommand.limit,
                    )
                    let mutation = try JSONDecoder().decode(DiscussionMutation.self, from: input)
                    switch (args[1], mutation.action) {
                        case ("start-edit", .startEdit), ("reply", .reply),
                             ("reply", .evidence): break
                        default: throw Access.invalid
                    }
                    return try encoder.encode(library.applyBatch(
                        series: series,
                        requestID: options.require("--request"),
                        mutation: mutation,
                        agent: options.require("--agent"),
                    ))
                default: throw Access.invalid
            }
        } catch let error as DiscussionError {
            throw HostProblem(CheckoutCommand.printable(error.localizedDescription))
        } catch let error as DocumentError {
            throw HostProblem(CheckoutCommand.printable(error.localizedDescription))
        } catch is DecodingError {
            throw HostProblem("Check the private batch request and typed operation input.")
        }
    }
}

extension ReviewTree {
    /// A batch can carry the reviewed series alone. A later arrival in the
    /// same file cannot be removed by selectively staging around that event.
    func verifyBatch(_ current: ReviewScope, removed: [String: String]) throws -> String {
        let head = try reference("HEAD")
        let tree = try index()
        let prefix = "Plans/\(series)/"
        guard try staged(current, tree: tree, sources: [:]) == removed else {
            throw HostProblem("Review and stage the exact plan removals before publication.")
        }
        let changed = try git(
            "diff-tree",
            "--no-commit-id",
            "--no-renames",
            "--no-ext-diff",
            "--no-textconv",
            "--name-only",
            "-r",
            "-z",
            head,
            tree,
        )
        for bytes in changed.split(separator: 0) {
            guard let path = String(bytes: bytes, encoding: .utf8), path.hasPrefix(prefix),
                  current
                      .files[String(path.dropFirst(prefix.count))] != nil ||
                      removed[String(path.dropFirst(prefix.count))] != nil
            else {
                throw HostProblem(
                    "The staged tree contains changes outside this batch. Separate them before publication.",
                )
            }
        }
        guard try reference("HEAD") == head, try index() == tree else {
            throw HostProblem("The branch or index changed during review.")
        }
        return tree
    }
}

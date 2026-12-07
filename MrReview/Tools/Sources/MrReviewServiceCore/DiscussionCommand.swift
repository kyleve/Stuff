import Foundation
import MrReviewAPI
import MrReviewDocuments

/// Standalone local actions cannot start model work or bypass a batch
/// handoff. The portable writer checks actor and event versions under lock.
enum DiscussionCommand {
    static let limit = 2 * 1024 * 1024
    static let owner = DiscussionActor.owner("Owner")

    private static func check(_ action: DiscussionAction) throws {
        switch action {
            case let .post(_, _, handler, _, _, _, _), let .transfer(_, _, _, _, handler):
                guard handler == .batch else {
                    throw DiscussionError
                        .invalid(
                            "Use an authenticated owner device to request an immediate answer.",
                        )
                }
            case .reply, .startEdit, .evidence(_, _, _, .some):
                throw DiscussionError
                    .forbidden("Use the authorized batch request to handle this assignment.")
            case .cancel, .reconcile, .resolve, .reopen, .reattach, .guide,
                 .adopt, .decline, .withdraw, .queueEdit, .evidence(_, _, _, nil):
                break
        }
    }

    private static func accepts(_ action: DiscussionAction, guidance: Bool) -> Bool {
        switch action {
            case .post, .reply, .transfer, .resolve, .reopen: !guidance
            case .guide, .adopt, .decline, .withdraw, .queueEdit, .evidence: guidance
            case .cancel, .startEdit, .reconcile, .reattach: true
        }
    }

    static func run(_ args: [String], checkout: URL) throws -> Data {
        guard args.count >= 3 else { throw Access.invalid }
        let parts = args[2].components(separatedBy: "/")
        guard parts.count == 2, parts[0] == "Plans" else { throw Access.invalid }
        let series = parts[1]
        let guidance = args[0] == "guidance"
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        do {
            let documents = try PlanLibrary(root: checkout)
            let identity = try documents.seriesIdentity(series: series)
            func verify() throws {
                guard try documents.seriesIdentity(series: series) == identity else {
                    throw DiscussionError.conflict("The checkout, branch or series changed.")
                }
            }
            switch args[1] {
                case "list":
                    let options = try Options(args.dropFirst(3), allowed: ["--revision"])
                    let snapshot = try documents.discussion(
                        series: series,
                        revision: options["--revision"],
                    )
                    try verify()
                    if guidance {
                        return try encoder.encode(GuidanceList(
                            seriesIdentity: identity,
                            guidance: snapshot.guidance,
                            earlierGuidance: snapshot.earlierGuidance,
                            issues: snapshot.issues,
                            digest: snapshot.guidanceDigest,
                        ))
                    }
                    return try encoder.encode(ThreadList(
                        seriesIdentity: identity,
                        threads: snapshot.threads,
                        issues: snapshot.issues,
                        digest: snapshot.digest,
                    ))
                case "apply":
                    let isOwner = args.dropFirst(3).first == "--owner"
                    let options = try Options(
                        args.dropFirst(isOwner ? 4 : 3),
                        allowed: isOwner ? ["--series-identity"] : ["--agent", "--series-identity"],
                    )
                    if let expected = options["--series-identity"], expected != identity {
                        throw DiscussionError
                            .conflict(
                                "Wrong checkout, branch or series. Reopen the original batch.",
                            )
                    }
                    let actor = try isOwner ? owner : .agent(options.require("--agent"))
                    let input = try CheckoutCommand.boundedRead(.standardInput, limit: limit)
                    let mutation = try JSONDecoder().decode(DiscussionMutation.self, from: input)
                    guard accepts(mutation.action, guidance: guidance) else { throw Access.invalid }
                    try check(mutation.action)
                    return try encoder.encode(documents.apply(
                        series: series,
                        mutation: mutation,
                        actor: actor,
                        authorize: verify,
                    ))
                default: throw Access.invalid
            }
        } catch let error as DiscussionError {
            throw HostProblem(CheckoutCommand.printable(error.localizedDescription))
        } catch let error as DocumentError {
            throw HostProblem(CheckoutCommand.printable(error.localizedDescription))
        } catch is DecodingError {
            throw HostProblem("Expected one DiscussionMutation JSON object on standard input.")
        }
    }
}

private struct ThreadList: Encodable {
    let seriesIdentity: String
    let threads: [ReviewThread]
    let issues: [String]
    let digest: String
}

private struct GuidanceList: Encodable {
    let seriesIdentity: String
    let guidance: [GuidanceNote]
    let earlierGuidance: [GuidanceNote]?
    let issues: [String]
    let digest: String
}

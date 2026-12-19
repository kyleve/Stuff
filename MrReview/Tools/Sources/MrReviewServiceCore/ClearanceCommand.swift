import Foundation
import MrReviewAPI
import MrReviewDocuments

func reviewJSON(_ value: some Encodable) throws -> Data {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes, .prettyPrinted]
    return try encoder.encode(value)
}

/// The operator confirms which checkout holds unpublished work and supplies
/// the complete PR list. Discover links again on every pass. Missing access
/// and undecided relevance are both reasons to withhold a clear result.
struct ReviewRequest: Codable, Sendable {
    let registration: String
    let checkoutEvidence: String
    let fingerprint: String
    let scope: String
    let criteria: [ReviewCriterion]
    let sources: [String: String]
    let links: [LinkedReview]
    let exclusions: [String: String]
    let unlinkedReason: String?
    let publicationPR: String?
    var observedDigest: String?

    /// A new comment needs a new disposition. Keep the original publication
    /// proof usable while the owner assesses that feedback against the same work.
    func decisionID() throws -> String {
        try digest(reviewJSON([
            registration,
            fingerprint,
            scope,
            publicationPR ?? "",
            digest(reviewJSON(criteria)),
            digest(reviewJSON(sources)),
        ]))
    }
}

struct ReviewWitness: Codable {
    let claim: String
    let hash: String
    let request: String
    let parent: String
    let treeBeforeClaim: String
    let comparisons: [RemoteEvidence]
    var successor: String?
    var tree: String?
    var confirmedAt: String?

    func verifyCommit(_ treeReader: ReviewTree, commit: String) throws {
        let parents = try String(
            decoding: treeReader.git("rev-list", "--parents", "-1", commit),
            as: UTF8.self,
        ).split(separator: " ").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        let path = "Plans/\(treeReader.series)/\(claim)"
        guard parents == [commit, parent],
              try treeReader.git(
                  "diff-tree",
                  "--no-ext-diff",
                  "--no-textconv",
                  "--no-renames",
                  "--no-commit-id",
                  "--name-only",
                  "-r",
                  "-z",
                  treeBeforeClaim,
                  commit,
              ) == Data((path + "\0").utf8),
              try digest(treeReader.blob(path, tree: commit)) == hash
        else {
            throw HostProblem(
                "Publication unverified. Compare the exact parent, checked tree and claim.",
            )
        }
    }
}

struct CheckedReview: Codable {
    let report: ReviewClearance
    let registration: String
    let fingerprint: String
    let remote: [RemoteEvidence]
}

struct ClearanceCommand {
    let library: PlanLibrary
    let tree: ReviewTree
    let files: ClearanceFiles

    let githubClient: (String) throws -> GitHubReview

    init(
        checkout: URL,
        home: URL,
        series: String,
        githubClient: @escaping (String) throws -> GitHubReview = { try GitHubReview(url: $0) },
    ) throws {
        self.githubClient = githubClient
        library = try PlanLibrary(root: checkout)
        tree = ReviewTree(checkout: checkout, series: series)
        files = ClearanceFiles(home: home, series: series)
    }

    static func run(_ args: [String], installation: Installation) throws -> Data {
        do {
            return try perform(args, installation: installation)
        } catch let error as DiscussionError {
            throw HostProblem(CheckoutCommand.printable(error.localizedDescription))
        } catch let error as DocumentError {
            throw HostProblem(CheckoutCommand.printable(error.localizedDescription))
        } catch is DecodingError {
            throw HostProblem(
                "Could not read review data. Check the request JSON, local events, decision records and private receipts.",
            )
        }
    }

    private static func perform(_ args: [String], installation: Installation) throws -> Data {
        guard args.count == 3 else { throw Access.invalid }
        let parts = args[2].components(separatedBy: "/")
        guard parts.count == 2, parts[0] == "Plans",
              !["", ".", ".."].contains(parts[1]) else { throw Access.invalid }
        let command = try Self(
            checkout: installation.checkout,
            home: installation.home,
            series: parts[1],
        )
        let mode = args[1]
        if mode == "inputs" {
            return try command.files.exclusive {
                let observed = try command.files.observations()
                return try command.library.withReviewScope(series: parts[1]) {
                    try reviewJSON(ClearanceInputs(scope: $0, observed: observed))
                }
            }
        }
        if mode == "stop" {
            try command.files.exclusive { try command.files.stop() }
            return Data("Stopped automatic checks.".utf8)
        }
        guard ["check", "watch", "sign-off", "complete", "prepare-push", "verify"].contains(mode)
        else { throw Access.invalid }
        let input = try CheckoutCommand.boundedRead(.standardInput, limit: DiscussionCommand.limit)
        let request = try JSONDecoder().decode(ReviewRequest.self, from: input)
        return try command.files.exclusive {
            let watching = FileManager.default.fileExists(atPath: command.files.url("watch").path)
            try command.files.invalidate("checking")
            do {
                let result = try command.check(request, mode: mode)
                if mode == "watch" || watching {
                    try command.files.watch(request)
                }
                return result
            } catch {
                if watching {
                    try? command.files.stop()
                }
                try? command.files.invalidate("unknown")
                throw error
            }
        }
    }

    func check(_ request: ReviewRequest, mode: String) throws -> Data {
        let initial = try library.withReviewScope(series: tree.series) { $0 }
        guard initial.registration == request.registration
        else {
            throw HostProblem("Reconcile the designated checkout and branch before checking.")
        }
        let stamp = ISO8601DateFormatter()
        let requestHash = try request.decisionID()
        var witness = try files.witness()
        let publishing = mode == "prepare-push" || mode == "verify"
        if publishing {
            guard var saved = witness,
                  saved.request == requestHash
            else {
                throw HostProblem(
                    "Publication unverified. The checked request or private receipt is missing.",
                )
            }
            guard try digest(tree.source("Plans/\(tree.series)/" + saved.claim)) == saved.hash
            else { throw Access.stale }
            if mode == "prepare-push" {
                let commit = try tree.reference("HEAD")
                try saved.verifyCommit(tree, commit: commit)
                saved.successor = commit
                saved.tree = try tree.reference("HEAD^{tree}")
                saved.confirmedAt = nil
            }
            guard let successor = saved.successor,
                  try tree.reference(successor + "^{tree}") == saved.tree
            else {
                throw HostProblem(
                    "Publication unverified. Pin the exact successor before pushing.",
                )
            }
            try saved.verifyCommit(tree, commit: successor)
            witness = saved
        }
        var evidence: [String] = []
        var blockers: [String] = []
        var unknowns: [String] = []
        if request.checkoutEvidence.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            unknowns
                .append(
                    "Confirm the designated checkout, or document the owner’s transfer of unpublished work.",
                )
        } else {
            evidence.append("Checkout designation — " + request.checkoutEvidence)
        }
        if initial.fingerprint != request
            .fingerprint
        {
            unknowns.append("Review changed plan inputs and refresh the request.")
        }
        let urls = Set(request.links.map(\.url))
        guard urls.isEmpty == (request.publicationPR == nil),
              urls.count == request.links.count,
              urls.isDisjoint(with: request.exclusions.keys) else { throw Access.invalid }
        var claims = try library.claimInventory(series: tree.series)
        let previousLinks = Set(witness?.comparisons.map(\.url) ?? [])
        let observed = try files.observations()
        if try observed.observationDigest() != request.observedDigest {
            unknowns
                .append(
                    "Review observed PR associations in clearance inputs and confirm their current digest.",
                )
        }
        for item in observed {
            evidence.append("Observed \(item.url) — \(item.reason)")
        }
        let candidates = try tree.linked(in: initial).union(previousLinks)
            .union(observed.map(\.url))
        for link in candidates.subtracting(urls).sorted() {
            guard let reason = request.exclusions[link],
                  !reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            else {
                unknowns.append("Check the association with \(link)")
                continue
            }
            evidence.append("Excluded \(link) — \(reason)")
        }
        if urls.isEmpty {
            if let reason = request.unlinkedReason,
               !reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            {
                evidence.append("No linked PR — \(reason)")
            } else {
                unknowns
                    .append("Identify all linked PRs or explicitly explain why there are none.")
            }
        } else if !urls.contains(request.publicationPR ?? "") {
            unknowns.append("Identify the PR that will publish this decision.")
        }
        for path in request.sources.keys
            .sorted()
        {
            evidence.append("Source \(path) \(request.sources[path] ?? "")")
        }
        let recording = mode == "sign-off" || mode == "complete"
        var remote: [RemoteEvidence] = []
        var published = false
        for link in request.links {
            do {
                let client = try githubClient(link.url)
                let current = try client.inspect()
                remote.append(current)
                var expectedSuccessor = false
                if request.publicationPR == link.url, let saved = witness,
                   saved.request == requestHash,
                   let successor = saved.successor,
                   let earlier = saved.comparisons.first(where: { $0.url == link.url })
                {
                    // Record arrival as soon as it is known. A new local comment
                    // can invalidate the decision while leaving publication true.
                    guard try digest(tree.source("Plans/\(tree.series)/" + saved.claim)) == saved
                        .hash else { throw Access.stale }
                    if let receipt = try files.confirmation(for: saved) {
                        witness?.confirmedAt = receipt
                        published = true
                    } else if try client.contains(successor, at: current.head) {
                        let time = stamp.string(from: Date())
                        try files.confirm(saved, at: time)
                        witness?.confirmedAt = time
                        published = true
                    }
                    // Only the inspected successor can change the compared tree
                    // without another decision. A rebase must preserve both trees.
                    // A force push can remove the whole decision, even restoring
                    // the exact original comparison. Keep the historical receipt
                    // but require a new decision for a different published tree.
                    if published, !recording,
                       current.comparison.components(separatedBy: "..").last != saved.tree
                    {
                        unknowns
                            .append(
                                "The publication tree changed at \(link.url). Review the new tree and record a fresh decision.",
                            )
                    }
                    expectedSuccessor = published && earlier.comparison == link.comparison &&
                        current.comparison == earlier.comparison
                        .components(separatedBy: "..")[0] + ".." + (saved.tree ?? "")
                }
                if !expectedSuccessor, current.comparison != link.comparison {
                    unknowns.append("Review both sides of \(link.url) at \(current.comparison).")
                }
                current.assess(link, evidence: &evidence, blockers: &blockers, unknowns: &unknowns)
            } catch {
                unknowns
                    .append(
                        "Could not verify all feedback and stable heads for \(link.url). Check access and retry.",
                    )
            }
        }
        for item in remote {
            do { try githubClient(item.url).confirm(base: item.base, head: item.head) }
            catch {
                unknowns
                    .append("The comparison moved or became unavailable at \(item.url). Recheck.")
            }
        }
        if let prior = witness, prior.request == requestHash, mode == "prepare-push",
           remote != prior.comparisons
        {
            unknowns
                .append(
                    "Feedback or a linked head moved before publication. Recheck the intended claim.",
                )
        }
        let checkedAt = stamp.string(from: Date())
        let indexFingerprint = try tree.indexFingerprint()
        let staged = try tree.index()
        let parent = try tree.reference("HEAD")
        if mode == "verify", !urls.isEmpty,
           !published
        {
            unknowns
                .append("Publication unverified. Establish that the inspected successor landed.")
        }
        if mode == "prepare-push",
           let prior = witness?.comparisons.first(where: { $0.url == request.publicationPR }),
           prior.head != witness?.parent
        {
            unknowns.append("The reviewed publication head was not the successor’s parent.")
        }
        let captured = try library.withReviewScope(series: tree.series) { now -> (
            RemoteReviewCheck,
            LocalClearance
        ) in
            guard now.registration == initial.registration,
                  now.fingerprint == initial.fingerprint
            else { throw HostProblem("Local review changed during the GitHub check. Retry.") }
            for (path, hash) in request.sources where (try? digest(tree.source(path))) != hash {
                unknowns.append("Recheck governing source \(path).")
            }
            for criterion in request.criteria {
                let path = String(criterion.source.prefix(while: { $0 != "#" }))
                if now.files[path] == nil, request.sources[path] == nil {
                    unknowns.append("Pin the source of \(criterion.criterion) to a reviewed file.")
                }
            }
            do { try tree.staged(now, tree: staged, sources: request.sources) }
            catch {
                unknowns
                    .append(
                        "Reconcile staged plan, evidence and governing sources before sign-off.",
                    )
            }
            let github = RemoteReviewCheck(
                checkedAt: checkedAt,
                status:!blockers.isEmpty ? "blocked" : unknowns.isEmpty ? "clear" : "unknown",
                evidence: evidence,
                blockers: blockers,
                unknowns: unknowns,
                fingerprint: requestHash,
            )
            return (
                github,
                now.clearance(scope: request.scope, criteria: request.criteria, github: github),
            )
        }
        let (github, local) = captured
        var publication = urls.isEmpty ? "No linked PR" : "Publication unverified"
        if urls.isEmpty, let saved = witness, saved.request == requestHash,
           saved.successor == parent, try files.confirmation(for: saved) != nil
        {
            published = true
        }
        if recording {
            published = false
            let decision = mode == "complete" ? "completion" : "signOff"
            guard (decision == "completion" ? local.completion : local.signOff).clear
            else {
                throw HostProblem(
                    "Decision withheld. Run clearance check and resolve its findings.",
                )
            }
            if let url = request.publicationPR,
               remote.first(where: { $0.url == url })?.head != parent
            {
                throw HostProblem(
                    "The publication PR must be at the checked parent before creating a claim.",
                )
            }
            let claim = ClearanceClaim(
                id: UUID().uuidString.lowercased(),
                series: tree.series,
                decision: decision,
                scope: request.scope,
                fingerprint: initial.fingerprint,
                latestEvents: initial.latestEvents,
                criteria: request.criteria,
                checkedAt: checkedAt,
                github: github,
            )
            let path = try library.installClaim(claim) { current in
                guard try tree.reference("HEAD") == parent else { throw Access.stale }
                try tree.staged(current, tree: staged, sources: request.sources)
            }
            let hash = try digest(tree.source("Plans/\(tree.series)/" + path))
            claims[path] = hash
            witness = ReviewWitness(
                claim: path,
                hash: hash,
                request: requestHash,
                parent: parent,
                treeBeforeClaim: staged,
                comparisons: remote,
            )
            try files.saveWitness(witness)
            publication = "Proposed \(path). Inspect, commit and pin the successor."
        } else if publishing {
            guard local.signOff.clear,
                  var saved = witness
            else {
                throw HostProblem(
                    "Recheck withheld. Review the current inputs and publication proof.",
                )
            }
            if mode == "verify", urls.isEmpty {
                guard try tree.reference("HEAD") == saved.successor else { throw Access.stale }
                published = true
            }
            if mode == "verify", published, saved.confirmedAt == nil {
                try files.confirm(saved, at: checkedAt)
                saved.confirmedAt = checkedAt
            }
            try files.saveWitness(saved)
            witness = saved
        }
        if let saved = witness, saved.request == requestHash, let time = saved.confirmedAt,
           published
        {
            let location = urls.isEmpty ? "local commit only" : "publication"
            publication = "Verified \(location) \(saved.successor ?? "") at \(time)"
        }
        // A proposal can be eligible for publication while the resulting
        // decision still lacks proof. Never describe such a claim as final.
        let needsProof = try witness?.request == requestHash || tree
            .hasClaim(for: initial.fingerprint)
        let unverified = needsProof && !(published && witness?.confirmedAt != nil)
        func result(_ check: DecisionCheck) -> ClearanceResult {
            if check.clear, unverified {
                return ClearanceResult(
                    status: "unknown",
                    unknowns: [
                        "Publication unverified. Check the exact successor and refresh both review channels.",
                    ],
                )
            }
            return check.result
        }
        let report = ReviewClearance(
            checkedAt: checkedAt,
            scope: request.scope,
            signOff: result(local.signOff),
            completion: result(local.completion),
            publication: publication,
            evidence: evidence,
        )
        let checked = CheckedReview(
            report: report,
            registration: initial.registration,
            fingerprint: initial.fingerprint,
            remote: remote,
        )
        let claimFingerprint = try tree.claimFingerprint()
        guard try library.claimInventory(series: tree.series) == claims,
              try tree.indexFingerprint() == indexFingerprint,
              try tree.reference("HEAD") == parent else { throw Access.stale }
        try files.save(
            checked,
            request: request,
            staged: indexFingerprint,
            claims: claimFingerprint,
            head: parent,
            tree: tree,
        )
        return try reviewJSON(checked)
    }
}

extension DecisionCheck {
    fileprivate var result: ClearanceResult {
        ClearanceResult(
            status:!blockers.isEmpty ? "blocked" : unknowns.isEmpty ? "clear" : "unknown",
            blockers: blockers,
            unknowns: unknowns,
        )
    }
}

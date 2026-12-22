import Foundation
import MrReviewAPI

public struct RemoteReviewCheck: Codable, Hashable, Sendable {
    public let checkedAt: String
    public let status: String
    public let evidence: [String]
    public let blockers: [String]
    public let unknowns: [String]
    public let fingerprint: String

    public init(
        checkedAt: String,
        status: String,
        evidence: [String],
        blockers: [String],
        unknowns: [String],
        fingerprint: String,
    ) {
        self.checkedAt = checkedAt
        self.status = status
        self.evidence = evidence
        self.blockers = blockers
        self.unknowns = unknowns
        self.fingerprint = fingerprint
    }
}

public struct ReviewCriterion: Codable, Hashable, Sendable {
    public let criterion: String
    public let guidanceIDs: [String]
    public let source: String
    public let evidence: [String]
    public let scope: String?

    public init(
        criterion: String,
        guidanceIDs: [String],
        source: String,
        evidence: [String],
        scope: String? = nil,
    ) {
        self.criterion = criterion
        self.guidanceIDs = guidanceIDs
        self.source = source
        self.evidence = evidence
        self.scope = scope
    }
}

public struct DecisionCheck: Codable, Hashable, Sendable {
    public let blockers: [String]
    public let unknowns: [String]
    public var clear: Bool {
        blockers.isEmpty && unknowns.isEmpty
    }

    public init(
        blockers: [String],
        unknowns: [String],
    ) {
        self.blockers = blockers
        self.unknowns = unknowns
    }
}

public struct LocalClearance: Codable, Hashable, Sendable {
    public let signOff: DecisionCheck
    public let completion: DecisionCheck

    public init(
        signOff: DecisionCheck,
        completion: DecisionCheck,
    ) {
        self.signOff = signOff
        self.completion = completion
    }
}

public struct ClearanceClaim: Codable, Hashable, Sendable {
    public let id: String
    public let series: String
    public let decision: String
    public let scope: String
    public let fingerprint: String
    public let latestEvents: [String: String]
    public let criteria: [ReviewCriterion]
    public let checkedAt: String
    public let github: RemoteReviewCheck

    public init(
        id: String,
        series: String,
        decision: String,
        scope: String,
        fingerprint: String,
        latestEvents: [String: String],
        criteria: [ReviewCriterion],
        checkedAt: String,
        github: RemoteReviewCheck,
    ) {
        self.id = id
        self.series = series
        self.decision = decision
        self.scope = scope
        self.fingerprint = fingerprint
        self.latestEvents = latestEvents
        self.criteria = criteria
        self.checkedAt = checkedAt
        self.github = github
    }
}

private func nonempty(_ text: String) -> Bool {
    !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
}

extension RemoteReviewCheck {
    /// The live checker and CI independently compare these recorded hashes
    /// against the staged tree for governing sources outside the plan map.
    fileprivate var externalSources: Set<String> {
        Set(evidence.compactMap { item in
            guard item.hasPrefix("Source "),
                  let separator = item.lastIndex(of: " ") else { return nil }
            let digest = item[item.index(after: separator)...]
            guard digest.utf8.count == 64,
                  digest.allSatisfy({ $0.isASCII && $0.isHexDigit }) else { return nil }
            return String(item[..<separator].dropFirst("Source ".count))
        })
    }
}

extension ReviewScope {
    /// This checks references and recorded decisions. A reviewer still has to
    /// inspect the cited sources, actual delivery and remote dispositions.
    public func clearance(
        scope: String,
        criteria: [ReviewCriterion],
        github: RemoteReviewCheck,
    ) -> LocalClearance {
        var blockers = github.blockers
        var unknowns = github.unknowns + draft.issues + discussion.issues
        var delivery: [String] = []
        let pages = Set(draft.pages.map(\.path))
        func validScope(_ name: String) -> Bool {
            name == "series" || (Reference.isNumbered(name) && pages.contains(name))
        }
        if !validScope(scope) {
            unknowns.append("Select the series or a current numbered page.")
        }
        if github.status == "blocked",
           blockers.isEmpty
        {
            blockers.append("GitHub review is blocked.")
        }
        if !["clear", "blocked"].contains(github.status), github.unknowns.isEmpty {
            unknowns.append("Repeat the GitHub check.")
        }
        if !github.evidence
            .contains(where: nonempty) || !nonempty(github.fingerprint) ||
            !validTime(github.checkedAt)
        {
            unknowns
                .append(
                    "Record a timed GitHub check with sources, including an explicit decision for an unlinked series.",
                )
        }
        for thread in discussion.threads {
            if !thread.resolved {
                blockers.append("Resolve open thread \(thread.id).")
            }
            if thread.editsNeedReview {
                blockers.append("Reconcile interrupted edits in thread \(thread.id).")
            }
        }
        let known = Set(discussion.guidance.map(\.id))
        if criteria.isEmpty {
            unknowns.append("Identify the applicable acceptance criteria.")
        }
        let sources = Set(files.keys).union(github.externalSources)
        for item in criteria {
            let path = String(item.source.prefix(while: { $0 != "#" }))
            let knownNotes = Set(item.guidanceIDs).isSubset(of: known)
            if !nonempty(item.criterion) || !sources
                .contains(path) || !knownNotes || !validScope(item.scope ?? "series")
            {
                unknowns.append("Check criterion, scope and source for \(item.criterion).")
            }
        }
        let applicable = criteria.filter { item in
            scope == "series" || item.scope == nil || item.scope == "series" || item.scope == scope
        }
        if applicable.isEmpty {
            delivery.append("Identify delivery criteria for \(scope).")
        }
        for item in applicable where !item.evidence.contains(where: nonempty) {
            delivery.append("Supply delivery evidence for \(item.criterion).")
        }
        for note in discussion.guidance {
            if note.editsNeedReview {
                blockers.append("Reconcile interrupted edits in guidance \(note.id).")
            }
            guard let effective = note.effective,
                  case let .guide(_, _, .requirement, applies, _, _, _, _, _) = effective.action
            else { continue }
            let relevantPage: String?
            switch applies {
                case .series: relevantPage = nil
                case let .page(page):
                    relevantPage = page
                    if !pages.contains(page) {
                        unknowns.append("Reconcile the missing page for requirement \(note.id).")
                    }
                case .target:
                    relevantPage = effective.context?.anchor.page
                    if note.placement == nil || relevantPage != note.placement?.page {
                        unknowns.append("Reconcile the target and scope of requirement \(note.id).")
                    }
            }
            let mapped = criteria.filter { $0.guidanceIDs.contains(note.id) }
            if mapped.isEmpty {
                blockers.append("Map requirement \(note.id) to an acceptance criterion.")
            }
            if scope == "series" || relevantPage == nil || relevantPage == "README.md" ||
                relevantPage == scope
            {
                if !applicable.contains(where: { $0.guidanceIDs.contains(note.id) }) {
                    delivery.append("Verify delivery of requirement \(note.id) for \(scope).")
                }
            }
        }
        return LocalClearance(
            signOff: .init(blockers: blockers, unknowns: unknowns),
            completion: .init(blockers: blockers + delivery, unknowns: unknowns),
        )
    }
}

private func validTime(_ text: String) -> Bool {
    do {
        _ = try Date(text, strategy: .iso8601)
        return true
    } catch {
        return false
    }
}

extension ClearanceClaim {
    func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        let bytes = try encoder.encode(self) + Data([10])
        guard bytes.count <= RevisionEntry.metadataLimit
        else { throw DiscussionError.invalid("Claim exceeds 2 MiB.") }
        return bytes
    }

    func validate(in current: ReviewScope) throws {
        guard RevisionEntry.validID(id), series == current.series, validTime(checkedAt),
              ["signOff", "completion"].contains(decision),
              fingerprint == current.fingerprint, latestEvents == current.latestEvents
        else {
            throw DiscussionError.conflict("Invalid or stale claim. Repeat the review.")
        }
        let result = current.clearance(scope: scope, criteria: criteria, github: github)
        let check = decision == "signOff" ? result.signOff : result.completion
        guard check.clear
        else {
            throw DiscussionError
                .conflict((check.blockers + check.unknowns).joined(separator: "\n"))
        }
    }
}

extension PlanLibrary {
    public func installClaim(
        _ claim: ClearanceClaim,
        validate: (ReviewScope) throws -> Void,
    ) throws -> String {
        let series = claim.series
        let transaction = try DiscussionTransaction(library: self, series: series)
        defer { withExtendedLifetime(transaction) {} }
        let current = try scope(series: series, transaction: transaction)
        try claim.validate(in: current)
        let bytes = try claim.encoded()
        let name = claim.id + ".json"
        let path = "review/checks/" + name
        let checks = try transaction.root.durableDirectory("review").durableDirectory("checks")
        if try checks.exists(name, directory: false) {
            guard try transaction.root.read(path, limit: RevisionEntry.metadataLimit) == bytes
            else {
                throw DiscussionError.conflict("The claim ID was reused with different evidence.")
            }
            try validate(current)
            try claim.validate(in: scope(series: series, transaction: transaction))
            return path
        }
        try transaction.install(folder: "checks", file: name, previous: nil, bytes: bytes) {
            try validate(current)
            try claim.validate(in: scope(series: series, transaction: transaction))
        }
        return path
    }
}

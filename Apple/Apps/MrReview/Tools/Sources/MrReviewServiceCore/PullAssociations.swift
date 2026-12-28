import Foundation
import MrReviewAPI
import MrReviewDocuments

/// An observation can require reconciliation. It never authorizes a GitHub
/// read, a new checkout binding or a destination for a plan comment.
struct ObservedPull: Codable, Hashable {
    let url: String
    let reason: String
}

typealias PullAssociations = [String: Set<ObservedPull>]

extension PullDescription {
    func associations(id: PullID) -> PullAssociations {
        var result = PullAssociations()
        for reference in references {
            let proposal = PullID(repository: id.repository, number: reference.proposal).url
                .absoluteString
            result[reference.series, default: []].insert(ObservedPull(
                url: id.url.absoluteString,
                reason: "References revision \(reference.revision).",
            ))
            result[reference.series, default: []].insert(ObservedPull(
                url: proposal,
                reason: "Named as the planning PR for \(reference.revision).",
            ))
        }
        return result
    }
}

extension PinnedPull {
    func associations(repository: String) -> PullAssociations {
        let id = PullID(repository: repository, number: metadata.summary.id.number)
        let current = id.url.absoluteString
        var result = PullDescription(metadata.body ?? "").associations(id: id)
        for file in diff.files {
            for blob in [file.old, file.new].compactMap(\.self) {
                let parts = blob.rawPath.split(
                    separator: 47,
                    maxSplits: 2,
                    omittingEmptySubsequences: false,
                )
                guard parts.count == 3, parts[0] == Data("Plans".utf8),
                      let series = String(data: parts[1], encoding: .utf8) else { continue }
                result[series, default: []].insert(ObservedPull(
                    url: current,
                    reason: "Changes a file in the plan.",
                ))
            }
        }
        return result
    }
}

/// A PR can disappear or drop its Plan section before the operator binds
/// this series. Keep only the candidate URLs and reasons, keyed by immutable
/// repository identity. A matching path alone cannot affect another checkout.
struct RepositoryObservations {
    let installation: Installation
    let repositoryID: String

    private var url: URL {
        installation.home.appending(path: "observed-reviews/repositories")
            .appending(path: digest(Data(repositoryID.utf8)) + ".json")
    }

    func load() throws -> PullAssociations {
        do {
            return try JSONDecoder().decode(PullAssociations.self, from: Data(contentsOf: url))
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            return [:]
        }
    }

    /// The installation owner serializes updates. Persist before exposing a
    /// listing, even if no plan has a checkout association yet.
    func remember(_ additions: PullAssociations) throws -> PullAssociations {
        let old = try load()
        let merged = old.merging(additions) { $0.union($1) }
        if old != merged {
            try Installation.secureDirectory(url.deletingLastPathComponent())
            try reviewJSON(merged).write(to: url, options: .atomic)
        }
        return merged
    }
}

extension Library {
    func rememberPullAssociations(_ pin: PinnedPull, source: PullRepository) throws {
        try rememberPullAssociations(pin.associations(repository: source.name), source: source)
    }

    func rememberPullAssociations(_ additions: PullAssociations, source: PullRepository) throws {
        let records = RepositoryObservations(installation: installation, repositoryID: source.id)
        let merged = try records.remember(additions)
        for series in (state.pulls?.bindings[source.id] ?? [:]).keys {
            // Retry every bound series even when the last save reached only
            // the repository ledger before a busy clearance lock interrupted it.
            if let candidates = merged[series] {
                try ClearanceFiles(home: installation.home, series: series).remember(candidates)
            }
        }
    }

    func reconcilePullAssociations(source: PullRepository, series: String) throws {
        let records = RepositoryObservations(installation: installation, repositoryID: source.id)
        if let candidates = try records.load()[series] {
            try ClearanceFiles(home: installation.home, series: series).remember(candidates)
        }
    }
}

extension ClearanceFiles {
    /// An operator can retire a repository or reset device storage without
    /// making the earlier review irrelevant. Keep the observed list with the
    /// designated checkout, outside the disposable registration and reports.
    private var observationsURL: URL {
        home.appending(path: "observed-reviews")
            .appending(path: digest(Data(series.utf8)) + ".json")
    }

    func observations() throws -> [ObservedPull] {
        do {
            return try JSONDecoder().decode(
                [ObservedPull].self,
                from: Data(contentsOf: observationsURL),
            )
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            return []
        }
    }

    func remember(_ additions: Set<ObservedPull>) throws {
        guard try !additions.isSubset(of: observations()) else { return }
        // Publication and automatic checks hold this same lock through their
        // final proof. A busy writer must retry before presenting the new PR.
        try exclusive {
            let old = try observations()
            let merged = additions.union(old)
            guard merged.count != old.count else { return }
            let ordered = merged.sorted { ($0.url, $0.reason) < ($1.url, $1.reason) }
            try Installation.secureDirectory(observationsURL.deletingLastPathComponent())
            try invalidate("new association")
            try reviewJSON(ordered).write(to: observationsURL, options: .atomic)
        }
    }
}

extension [ObservedPull] {
    func observationDigest() throws -> String? {
        isEmpty ? nil : try digest(reviewJSON(self))
    }
}

/// Preserve the command's original top-level scope fields. Only a trusted
/// operator gets the private candidates needed to prepare a clearance request.
struct ClearanceInputs: Encodable {
    let scope: ReviewScope
    let observed: [ObservedPull]

    private enum Keys: CodingKey {
        case observed
        case observedDigest
    }

    func encode(to encoder: any Encoder) throws {
        try scope.encode(to: encoder)
        guard !observed.isEmpty else { return }
        var container = encoder.container(keyedBy: Keys.self)
        try container.encode(observed, forKey: .observed)
        try container.encode(observed.observationDigest(), forKey: .observedDigest)
    }
}

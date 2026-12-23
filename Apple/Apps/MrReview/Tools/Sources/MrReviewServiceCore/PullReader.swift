import Foundation
import MrReviewAPI
import MrReviewDocuments

/// Keep Git and disk reads serial and away from both the HTTP event loop and
/// the library actor. Retirement and device revocation must work during a fetch.
final class PullWork: Sendable {
    private let queue = DispatchQueue(label: "com.stuff.mrreview.git")
    let ruleTrees = RuleTreeCache()
    let patches = PullPatchCache()
    let transfer: any PullGitTransfer

    init(transfer: any PullGitTransfer = GitHubTransfer()) {
        self.transfer = transfer
    }

    func run<T: Sendable>(_ body: @escaping @Sendable () throws -> T) async throws -> T {
        try await withCheckedThrowingContinuation { continuation in
            queue.async { continuation.resume(with: Result(catching: body)) }
        }
    }
}

/// Store the exact description alongside the manifest. A PR body edit can
/// change focus or plan references without changing a single Git object.
struct PinnedPull: Codable, Sendable {
    let metadata: PullMetadata
    let diff: PullDiff
    let focus: [PullFocus]

    func review(
        source: PullRepository,
        comparison: String,
        plans: [PullPlan],
        archives: [PullArchive] = [],
    ) -> PullReview {
        let visible = PullDiff(
            id: comparison,
            base: diff.base,
            mergeBase: diff.mergeBase,
            head: diff.head,
            files: diff.files,
        )
        return PullReview(
            repository: source,
            metadata: metadata,
            diff: visible,
            focus: focus,
            plans: plans,
            archives: archives,
        )
    }
}

struct PullFiles: Sendable {
    let ruleTrees: RuleTreeCache
    let patches: PullPatchCache
    let directory: URL
    let git: PullGit

    static let speculativePrefix = "prefetch-"

    /// A digest exposed to a reader may already be in a shared link or a
    /// disconnected device's drafts. Only new, unpublished bytes can expire.
    func stage(_ pin: PinnedPull) throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let bytes = try encoder.encode(pin)
        let comparison = digest(bytes)
        try Installation.secureDirectory(directory)
        let published = directory.appending(path: comparison)
        let url = FileManager.default.fileExists(atPath: published.path)
            ? published : directory.appending(path: Self.speculativePrefix + comparison)
        // Recreating an exact comparison also repairs damaged cached bytes
        // at its digest. Readers always see a complete file.
        try bytes.write(to: url, options: .atomic)
        return comparison
    }

    /// Only currentComparison publishes a new pin. A reader joining a
    /// speculative transfer must promote its bytes before returning the ID.
    func publish(_ comparison: String) throws {
        guard PullGit.isHex(comparison, length: 64) else { throw Access.invalid }
        let published = directory.appending(path: comparison)
        guard !FileManager.default.fileExists(atPath: published.path) else { return }
        let staged = directory.appending(path: Self.speculativePrefix + comparison)
        try FileManager.default.moveItem(at: staged, to: published)
    }

    func read(_ comparison: String, id: PullID) throws -> PinnedPull {
        try read(comparison, id: id, includeStaged: false)
    }

    func read(_ comparison: String, id: PullID, includeStaged: Bool) throws -> PinnedPull {
        guard PullGit.isHex(comparison, length: 64) else { throw Access.invalid }
        var url = directory.appending(path: comparison)
        if includeStaged, !FileManager.default.fileExists(atPath: url.path) {
            url = directory.appending(path: Self.speculativePrefix + comparison)
        }
        guard FileManager.default.fileExists(atPath: url.path) else { throw Access.missing }
        let bytes = try Data(contentsOf: url)
        guard digest(bytes) == comparison else { throw Access.stale }
        let value = try JSONDecoder().decode(PinnedPull.self, from: bytes)
        guard value.metadata.summary.id.number == id.number,
              value.metadata.summary.id.repository.lowercased() == id.repository.lowercased()
        else { throw Access.missing }
        return value
    }

    func pin(_ summary: PullSummary) throws -> PullDiff {
        try git.pin(
            number: summary.id.number,
            baseRef: summary.baseRef,
            base: summary.base,
            head: summary.head,
        )
    }

    func capture(_ metadata: PullMetadata, diff: PullDiff) -> PinnedPull {
        let description = PullDescription(metadata.body ?? "")
        let focus = description
            .focus(repository: metadata.summary.id.repository, diff: diff) { file, side in
                guard let blob = side == .old ? file.old : file.new else { throw Access.missing }
                return try git.blob(
                    commit: side == .old ? diff.mergeBase : diff.head,
                    path: blob.path,
                )
            } patch: { file in try git.patch(diff: diff, fileID: file.id) }
        return PinnedPull(metadata: metadata, diff: diff, focus: focus)
    }
}

struct ProposalEvidence: Codable, Hashable, Sendable {
    let source: UUID
    let number: Int
    let path: String
    let checksum: String
    let introduced: Bool
}

extension Library {
    func files(_ source: PullRepository) -> PullFiles {
        let root = installation.generation.appending(path: "pulls")
            .appending(path: source.registration.uuidString)
        return PullFiles(
            ruleTrees: pullWork.ruleTrees,
            patches: pullWork.patches,
            directory: root.appending(path: "reviews"),
            git: PullGit(
                root: root.appending(path: "objects.git"),
                repository: source.name,
                transfer: pullWork.transfer,
            ),
        )
    }

    /// Recheck even a failed operation. Its error can disclose information
    /// about a repository that was retired while the caller was suspended.
    func checkedPull<T: Sendable>(
        _ id: PullID,
        _ source: PullRepository,
        _ token: String?,
        on lane: PullCaptures? = nil,
        operation: @escaping @Sendable (PullFiles) throws -> T,
    ) async throws -> T {
        guard try await verifyPullAccess(id: id, token: token) == source else { throw Access.stale }
        let storage = files(source)
        let result: Result<T, any Error>
        do {
            if let lane {
                result = try await .success(lane.run { try operation(storage) })
            } else {
                result = try await .success(pullWork.run { try operation(storage) })
            }
        } catch { result = .failure(error) }
        guard try await verifyPullAccess(id: id, token: token) == source else { throw Access.stale }
        try Task.checkCancellation()
        return try result.get()
    }

    func pullReview(
        id: PullID,
        token: String? = nil,
        fresh: Bool = false,
    ) async throws -> PullReview {
        let source = try pullSource(id: id, token: token)
        let prepared = try await currentComparison(id, source: source, token: token, fresh: fresh)
        let pin = prepared.pin
        let comparison = prepared.comparison
        let selected = pullObservations[source.registration]?.comparisonMetadata(id.number)
        try await reconcileRuleChoices(pin, comparison: comparison, source: source, token: token)
        if let review = state.progress?.reviews[.pull(source.registration, id.number)],
           review.inventory?.review.endpoint != comparison
        {
            // Observing a withdrawal can reopen a reviewed file. Do not
            // advance that ledger on the strength of a cached listing.
            let status = try await ruleStatus(id: id, source: source, token: token, fresh: true)
            guard status.summary == pin.metadata.summary else { throw Access.stale }
            try observePullProgress(pin, source: source, comparison: comparison)
        }
        let review = try await present(pin, comparison: comparison, source: source, token: token)
        let current = pullObservations[source.registration]?.comparisonMetadata(id.number)
        guard current == selected || current == pin.metadata else { throw Access.stale }
        return review
    }

    func pinnedReview(_ destination: PullDestination, token: String) async throws -> PullReview {
        let source = try pullSource(id: destination.id, token: token)
        guard source.registration == destination.registration else { throw Access.stale }
        let pin = try await checkedPull(destination.id, source, token) {
            try $0.read(destination.comparison, id: destination.id)
        }
        if let file = destination.fileID {
            guard let entry = pin.diff.files.first(where: { $0.id == file })
            else { throw Access.missing }
            if let side = destination.side {
                guard (side == .old ? entry.old : entry.new) != nil else { throw Access.missing }
            }
        }
        return try await present(
            pin,
            comparison: destination.comparison,
            source: source,
            token: token,
        )
    }

    func pullFiles(_ request: PullPageRequest, token: String) async throws -> PullFilePage {
        let source = try pullSource(id: request.id, token: token)
        guard source.registration == request.registration else { throw Access.stale }
        guard request.offset > 0 else { throw Access.invalid }
        return try await checkedPull(request.id, source, token) { files in
            let pin = try files.read(request.comparison, id: request.id)
            guard request.offset < pin.diff.files.count else { throw Access.invalid }
            return try PullFilePage(request: request, manifest: pin.diff.files)
        }
    }

    func pullPatch(_ target: PullRead, context: Int, token: String) async throws -> PullPatch {
        let source = try pullSource(id: target.id, token: token)
        guard source.registration == target.registration else { throw Access.stale }
        return try await checkedPull(target.id, source, token) { files in
            let pin = try files.read(target.comparison, id: target.id)
            return try files.patch(pin, target: target, context: context)
        }
    }

    func pullImage(_ target: PullRead, side: PullSide, token: String) async throws -> Data {
        let source = try pullSource(id: target.id, token: token)
        guard source.registration == target.registration else { throw Access.stale }
        let bytes = try await checkedPull(target.id, source, token) { files in
            let pin = try files.read(target.comparison, id: target.id)
            return try files.git.image(diff: pin.diff, fileID: target.fileID, side: side)
        }
        guard try pullSource(id: target.id, token: token) == source else { throw Access.stale }
        return bytes
    }

    func verified(
        _ proposal: RegisteredProposal,
        source: PullRepository,
        number: Int,
    ) -> Bool {
        let observations = (state.proposals ?? [])
            .filter { $0.source == source.registration && $0.path == proposal.inventoryPath }
        return observations.contains { $0.number == number && $0.introduced } &&
            observations.allSatisfy { $0.checksum == proposal.checksum }
    }

    /// Standalone plan links survive retirement. An operation started in a PR
    /// also needs that particular binding and the same complete named inventory.
    func checkAssociation(_ association: PullAssociation, reviewID: String, token: String) throws {
        let source = try pullSource(id: association.id, token: token)
        let series = association.series
        guard source.registration == association.registration,
              state.pulls?.bindingIDs[series] == association.binding,
              try boundPlan(repository: source.name, series: series) == reviewID
        else { throw Access.stale }
        let pin = try files(source).read(association.comparison, id: association.id)
        let refs = PullDescription(pin.metadata.body ?? "").references
            .filter { $0.series == series }
        if association.revision == nil {
            guard refs.isEmpty, association.checksum == nil else { throw Access.stale }
            return
        }
        guard refs.count == 1, let reference = refs.first,
              reference.revision == association.revision else { throw Access.stale }
        let proposal = try documents.proposal(reference)
        guard proposal.checksum == association.checksum, verified(
            proposal,
            source: source,
            number: reference.proposal,
        ) else { throw Access.stale }
    }

    private func present(
        _ pin: PinnedPull,
        comparison: String,
        source: PullRepository,
        token: String?,
    ) async throws -> PullReview {
        try rememberPullAssociations(pin, source: source)
        let version = pullBindingVersion
        let id = pin.metadata.summary.id
        let body = PullDescription(pin.metadata.body ?? "")
        let references = body.references
        func association(
            series: String,
            revision: String?,
            checksum: String?,
        ) throws -> PullAssociation {
            guard let binding = state.pulls?.bindingIDs[series] else { throw Access.stale }
            return PullAssociation(
                id: id,
                registration: source.registration,
                comparison: comparison,
                binding: binding,
                series: series,
                checksum: checksum,
                revision: revision,
            )
        }
        var plans = [PullPlan]()
        if body.invalidPlanLists {
            plans.append(PullPlan(
                series: "Plan reference",
                phase: nil,
                destination: nil,
                issue: "Check the plan fields in the PR description.",
            ))
        }
        for reference in references {
            let series = reference.series
            let phase = reference.phases.joined(separator: ", ")
            func unavailable(_ reason: String) -> PullPlan {
                PullPlan(series: series, phase: phase, destination: nil, issue: reason)
            }
            guard references.filter({ $0.series == series }).count == 1 else {
                plans
                    .append(
                        unavailable(
                            "Multiple references disagree or repeat this series. Check the description.",
                        ),
                    )
                continue
            }
            do {
                guard let reviewID = try boundPlan(repository: source.name, series: series) else {
                    plans
                        .append(
                            unavailable(
                                "Ask the planning agent to register this plan on the mini. The ordinary diff stays available.",
                            ),
                        )
                    continue
                }
                let proposal = try documents.proposal(reference)
                let origin = PullID(repository: source.name, number: reference.proposal)
                let prepared = try await currentComparison(origin, source: source, token: token)
                let observed = try await checkedPull(
                    origin,
                    source,
                    token,
                ) { files -> ProposalEvidence? in
                    let diff = prepared.pin.diff
                    guard let file = diff.files
                        .first(where: { $0.new?.rawPath == Data(proposal.inventoryPath.utf8) })
                    else { return nil }
                    return try ProposalEvidence(
                        source: source.registration,
                        number: reference.proposal,
                        path: proposal.inventoryPath,
                        checksum: digest(files.git.blob(
                            commit: diff.head,
                            path: proposal.inventoryPath,
                        )),
                        introduced: file.status == "A" || file.status == "C",
                    )
                }
                if let observed, state.proposals?.contains(observed) != true {
                    var next = state
                    next.proposals = (next.proposals ?? []).union([observed])
                    try store.save(next)
                }
                guard verified(proposal, source: source, number: reference.proposal) else {
                    plans
                        .append(
                            unavailable(
                                "The published inventory is missing or conflicts with the registered copy. Check the planning PR and history separately.",
                            ),
                        )
                    continue
                }
                let association = try association(
                    series: series,
                    revision: reference.revision,
                    checksum: proposal.checksum,
                )
                let destination = ReviewDestination(
                    reviewID: reviewID,
                    pageID: proposal.pageID,
                    revision: reference.revision,
                    from: reference.proposal == id.number ? proposal.parent : nil,
                    association: association,
                )
                plans.append(PullPlan(
                    series: series,
                    phase: phase,
                    destination: destination,
                    issue: nil,
                ))
            } catch {
                plans
                    .append(
                        unavailable(
                            "Could not verify this proposal. Inspect the planning PR and registered history separately.",
                        ),
                    )
            }
        }
        let changed = Set(pin.diff.files.flatMap { [$0.old, $0.new].compactMap { blob -> String? in
            guard let blob else { return nil }
            let parts = blob.path.split(separator: "/")
            guard parts.count >= 3, parts[0] == "Plans" else { return nil }
            return String(parts[1])
        } })
        for series in changed.sorted() where !references.contains(where: { $0.series == series }) {
            let reviewID: String
            let draft: ReviewContent
            do {
                guard let bound = try boundPlan(repository: source.name, series: series)
                else { continue }
                reviewID = bound
                draft = try documents.read(series: series).content
            } catch {
                plans.append(PullPlan(
                    series: series,
                    phase: nil,
                    destination: nil,
                    issue: "The registered plan is unavailable. Inspect the ordinary diff.",
                ))
                continue
            }
            guard let page = draft.pages.first(where: { $0.path == "README.md" }) else { continue }
            let destination = try ReviewDestination(
                reviewID: reviewID,
                pageID: page.id,
                digest: draft.digest,
                association: association(series: series, revision: nil, checksum: nil),
            )
            plans.append(PullPlan(
                series: series,
                phase: nil,
                destination: destination,
                issue: "Registered draft. No governing revision was specified.",
            ))
        }
        let archives: [PullArchive] = if changed.isEmpty {
            []
        } else {
            try await pullArchives(pin, source: source, token: token)
        }
        guard try pullSource(id: id, token: token) == source,
              version == pullBindingVersion else { throw Access.stale }
        for plan in plans {
            if let destination = plan.destination {
                guard try boundPlan(repository: source.name, series: plan.series) == destination
                    .reviewID else { throw Access.stale }
                if let token, let association = destination.association {
                    try checkAssociation(association, reviewID: destination.reviewID, token: token)
                }
            }
        }
        return pin.review(source: source, comparison: comparison, plans: plans, archives: archives)
    }
}

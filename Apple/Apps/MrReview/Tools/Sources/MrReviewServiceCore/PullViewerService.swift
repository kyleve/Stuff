import Foundation
import MrReviewAPI
import MrReviewDocuments

struct ViewerIndexKey: Hashable {
    let source: UUID
    let pull: PullID
    let comparison: String
    let preview: Bool
    let temporaryRules: Bool
}

extension Library {
    func pullViewers(
        _ destination: PullDestination,
        preview: Bool,
        token: String,
    ) async throws -> PullViewerIndex {
        let source = try await verifyPullAccess(id: destination.id, token: token)
        guard source.registration == destination.registration else { throw Access.stale }
        let temporaryRules = try await temporaryProtocolViewer(
            destination,
            source: source,
            token: token,
        )
        let key = ViewerIndexKey(
            source: source.registration,
            pull: destination.id,
            comparison: destination.comparison,
            preview: preview,
            temporaryRules: temporaryRules,
        )
        if let cached = viewerIndexes[key] {
            return cached
        }
        // Large comparisons can inspect many settings files. Keep their Git
        // reads off the queue serving a reviewer who has already jumped to a diff.
        let index = try await checkedPull(destination.id, source, token, on: viewerReads) { files in
            let pin = try files.read(destination.comparison, id: destination.id)
            var tree = RuleTree(git: files.git, commit: preview ? pin.diff.head : pin.diff.base)
            return ProtocolViewers
                .discover(diff: pin.diff, temporaryProtocolRules: temporaryRules) {
                    try tree.read($0)
                }
        }
        // Membership depends only on this immutable comparison and settings tree.
        let scope = RuleScope(registration: source.registration, number: destination.id.number)
        guard (state.ruleOverrides?[scope]?.protocolViewer == true) == temporaryRules
        else { throw Access.stale }
        guard index.warnings.isEmpty, index.targets.count <= 512 else { return index }
        if viewerIndexes.count >= 8, let first = viewerIndexes.keys.first {
            viewerIndexes.removeValue(forKey: first)
        }
        viewerIndexes[key] = index
        return index
    }

    func pullViewer(
        _ destination: PullDestination,
        targetID: String,
        preview: Bool,
        token: String,
    ) async throws -> PullViewerManifest {
        guard PullGit.isHex(targetID, length: 64) else { throw Access.invalid }
        let index = try await pullViewers(destination, preview: preview, token: token)
        guard let target = index.targets.first(where: { $0.id == targetID })
        else { throw Access.missing }
        let source = try pullSource(id: destination.id, token: token)
        guard source.registration == destination.registration else { throw Access.stale }
        let manifest = try await checkedPull(
            destination.id,
            source,
            token,
            on: viewerReads,
        ) { files in
            let pin = try files.read(destination.comparison, id: destination.id)
            let diff = PullDiff(
                id: destination.comparison,
                base: pin.diff.base,
                mergeBase: pin.diff.mergeBase,
                head: pin.diff.head,
                files: pin.diff.files,
            )
            var manifest = try ProtocolViewers.manifest(target: target, diff: diff) { side, path in
                try files.git.optionalBlob(
                    commit: side == .old ? diff.mergeBase : diff.head,
                    path: path,
                    limit: 256 * 1024,
                )
            }
            let folder = target.kind == .folder ? target.path : (target.path as NSString)
                .deletingLastPathComponent
            for revision in Set([diff.mergeBase, diff.head]).sorted() {
                do {
                    if let evidence = try files.protocolEvidence(
                        comparison: destination.comparison,
                        folder: folder,
                        revision: revision,
                    ) {
                        manifest.includeEvidence(evidence)
                    }
                } catch {
                    try Task.checkCancellation()
                    manifest.warnings
                        .append("The recorded run for " + String(revision.prefix(12)) +
                            " could not be read. Import it again to restore playback.")
                }
            }
            return manifest
        }
        let scope = RuleScope(registration: source.registration, number: destination.id.number)
        guard (state.ruleOverrides?[scope]?.protocolViewer == true) == index.protocolOverride
        else { throw Access.stale }
        return manifest
    }
}

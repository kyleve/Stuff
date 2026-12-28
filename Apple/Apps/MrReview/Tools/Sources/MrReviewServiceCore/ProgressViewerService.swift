import Foundation
import MrReviewAPI
import MrReviewDocuments

extension FileReview {
    func viewerOptions(
        target: ProgressTarget,
        rows: [(String, ProgressFile)],
        viewers: PullViewerIndex,
    ) throws -> ProgressViewerOptions {
        guard let (selected, row) = rows.first(where: { $0.1.target == target }),
              row.canCompare, !row.withdrawn, let mark = entries[selected]?.decision.mark,
              mark.state == .reviewed, case .pull = target.review
        else { throw Access.stale }
        guard inventory?.review.endpoint == target.review.endpoint,
              let selectedItem = entries[selected]?.item
        else {
            return .init(
                target: target,
                choices: [],
                issue: "Open the current PR to compare its models with earlier decisions.",
            )
        }
        let matching = viewers.targets.filter { $0.fileIDs.contains(target.fileID) }
        guard !matching.isEmpty else { return .init(target: target, choices: [], issue: nil) }
        guard mark.pullComparison != nil else {
            return .init(
                target: target,
                choices: [],
                issue: "This earlier mark retained file contents only. Use the text comparison below.",
            )
        }
        let byID = Dictionary(uniqueKeysWithValues: rows.filter { !$0.1.withdrawn }.map { (
            $0.1.id,
            $0.0,
        ) })
        var result = [ProgressViewerChoice]()
        var missing = false
        for viewer in matching {
            var groups = [String: [FileReview.Mark]]()
            for file in viewer.fileIDs {
                guard let key = byID[file], let entry = entries[key], !entry.decision.lostEvidence,
                      let baseline = entry.decision.mark,
                      baseline.state == .reviewed else { continue }
                guard let pin = baseline.pullComparison else { missing = true; continue }
                groups[pin, default: []].append(baseline)
            }
            for (pin, marks) in groups.sorted(by: { $0.key < $1.key }) {
                let sorted = marks.sorted { $0.item.path < $1.item.path }
                guard let example = sorted.first else { continue }
                result.append(.init(
                    id: digest(Data([viewer.id, pin].joined(separator: "\0").utf8)),
                    target: PullViewerTarget(
                        id: viewer.id,
                        viewer: viewer.viewer,
                        kind: viewer.kind,
                        path: viewer.path,
                        rule: viewer.rule,
                        fileIDs: [],
                    ),
                    baseline: pin,
                    before: example.item.label,
                    after: selectedItem.label,
                    files: marks.count,
                    examplePath: example.item.path,
                ))
            }
        }
        let issue = missing ?
            "Some earlier marks retained file contents only. Those files still have their text comparison." :
            nil
        return .init(target: target, choices: result, issue: issue)
    }
}

extension Library {
    private func personalViewerOverride(_ pin: PullDestination) -> Bool {
        state.ruleOverrides?[RuleScope(registration: pin.registration, number: pin.id.number)]?
            .protocolViewer == true
    }

    func progressViewerOptions(
        _ target: ProgressTarget,
        token: String,
    ) async throws -> ProgressViewerOptions {
        guard case let .pull(pin) = target.review else { throw Access.invalid }
        let index = try await pullViewers(pin, preview: false, token: token)
        let view = try await progressView(target.review, token: token, fresh: false)
        guard let review = state.progress?.reviews[target.review.scope],
              personalViewerOverride(pin) == index.protocolOverride else { throw Access.stale }
        let rows = view.rows(review, missing: progressStorage.failures(review))
        return try review.viewerOptions(target: target, rows: rows, viewers: index)
    }

    func progressViewer(
        _ target: ProgressTarget,
        choiceID: String,
        side: PullSide,
        token: String,
    ) async throws -> PullViewerManifest {
        guard case let .pull(pin) = target.review,
              PullGit.isHex(choiceID, length: 64) else { throw Access.invalid }
        let temporaryRules = personalViewerOverride(pin)
        let options = try await progressViewerOptions(target, token: token)
        guard let choice = options.choices.first(where: { $0.id == choiceID })
        else { throw Access.stale }
        let source = try pullSource(id: pin.id, token: token)
        guard source.registration == pin.registration else { throw Access.stale }
        let version = state.progress?.version
        let manifest = try await checkedPull(pin.id, source, token, on: viewerReads) { files in
            let before = try files.read(choice.baseline, id: pin.id)
            let after = try files.read(pin.comparison, id: pin.id)
            return try files.personalViewer(
                choice: choice,
                before: before,
                after: after,
                side: side,
                current: pin.comparison,
            )
        }
        // Replacing a mark or its baseline while Git is reading invalidates this selection.
        guard state.progress?.version == version,
              personalViewerOverride(pin) == temporaryRules else { throw Access.stale }
        return manifest
    }
}

extension PullFiles {
    func personalViewer(
        choice: ProgressViewerChoice,
        before: PinnedPull,
        after: PinnedPull,
        side: PullSide,
        current: String,
    ) throws -> PullViewerManifest {
        let first = side == .old ? before.diff.mergeBase : before.diff.head
        let last = side == .old ? after.diff.mergeBase : after.diff.head
        let id = digest(Data([choice.id, current, side.rawValue].joined(separator: "\0").utf8))
        let diff = try git.manifest(id: id, base: first, mergeBase: first, head: last)
        let target = choice.target
        let encoded = Data(target.path.utf8)
        let prefix = Data((target.path + "/").utf8)
        let files = diff.files.filter { file in
            [file.old, file.new].compactMap(\.self).contains { blob in
                target.kind == .file ? blob.rawPath == encoded : blob.rawPath.starts(with: prefix)
            }
        }
        let personal = PullViewerTarget(
            id: target.id,
            viewer: target.viewer,
            kind: target.kind,
            path: target.path,
            rule: target.rule,
            fileIDs: files.map(\.id),
        )
        var manifest = try ProtocolViewers
            .personalManifest(target: personal, diff: diff) { revision, path in
                try git.optionalBlob(
                    commit: revision == .old ? first : last,
                    path: path,
                    limit: 256 * 1024,
                )
            }
        if files.isEmpty {
            manifest.warnings
                .append("The selected path has identical contents at these two revisions.")
        }
        let folder = target.kind == .folder ? target.path : (target.path as NSString)
            .deletingLastPathComponent
        for (pin, revision) in [(choice.baseline, first), (current, last)] {
            do {
                if let recorded = try protocolEvidence(
                    comparison: pin,
                    folder: folder,
                    revision: revision,
                ) {
                    manifest.includeEvidence(recorded)
                }
            } catch {
                try Task.checkCancellation()
                manifest.warnings
                    .append("Recorded evidence unavailable for " + String(revision.prefix(12)) +
                        ".")
            }
        }
        return manifest
    }
}

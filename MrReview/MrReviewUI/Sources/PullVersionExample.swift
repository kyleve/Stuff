#if DEBUG
    import MrReviewAPI
    import SwiftUI

    @MainActor struct PullVersionExample {
        let reader: PullReader
        let offer: PullVersionOffer
        let progress: LocalProgress

        init() {
            let sample = CodeExample().review
            let previous = Self.version(sample, head: sample.diff.head, files: sample.diff.files + [
                Self.added("Package.swift", oid: "previous"),
            ])
            let reader = PullReader(previous)
            reader.top = .init(file: "lock")
            self.reader = reader
            offer = Self.offer(for: previous)
            let source = ProgressReview.pull(reader.destination())
            let files = previous.diff.files.map { file in
                ProgressFile(
                    path: file.path,
                    target: .init(
                        review: source,
                        fileID: file.id,
                        fingerprint: file.path,
                        generation: UUID(),
                    ),
                    state: .remaining,
                    changed: true,
                    canCompare: file.id != "lock",
                )
            }
            progress = LocalProgress(
                snapshot: .init(review: source, version: UUID(), current: false, files: files),
                pending: [],
                problems: [:],
                uncertain: [],
                accepted: [],
                paths: [:],
            )
        }

        static func offer(for previous: PullReview) -> PullVersionOffer {
            let lock = PullRuleExample().file
            let latest = version(previous, head: "af6c431b", files: [
                .init(
                    id: "updated",
                    status: "M",
                    old: lock.old,
                    new: .init(path: lock.path, mode: "100644", oid: "updated"),
                    additions: 3,
                    deletions: 2,
                ),
                added("Package.swift", oid: "replacement"),
                added("SnapshotTests.swift", oid: "tests"),
            ])
            return .init(latest: latest, changes: .init(from: previous.diff, to: latest.diff))
        }

        private static func added(_ name: String, oid: String) -> PullFile {
            .init(
                id: oid,
                status: "A",
                old: nil,
                new: .init(path: name, mode: "100644", oid: oid),
                additions: 5,
                deletions: 0,
            )
        }

        private static func version(
            _ original: PullReview,
            head: String,
            files: [PullFile],
        ) -> PullReview {
            let old = original.metadata.summary
            let summary = PullSummary(
                id: old.id,
                title: old.title,
                baseRef: old.baseRef,
                headRef: old.headRef,
                base: old.base,
                head: head,
                draft: old.draft,
                state: old.state,
            )
            return .init(
                repository: original.repository,
                metadata: .init(summary: summary, body: nil, stack: [], issue: nil),
                diff: .init(
                    id: head,
                    base: old.base,
                    mergeBase: old.base,
                    head: head,
                    files: files,
                ),
                focus: [],
                plans: [],
            )
        }

        var preview: some View {
            PullVersionPreview(
                reader: reader,
                latest: offer.latest,
                changes: offer.changes,
                loading: false,
                open: {},
            )
            .environment(\.localProgress, progress)
        }
    }
#endif

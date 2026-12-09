#if DEBUG
    import MrReviewAPI
    import SnapshotKit
    import SwiftUI

    public enum PullSnapshots: SnapshotProviding {
        public static var snapshots: [SnapshotCase] {
            SnapshotCase(name: "Inbox", configurations: SnapshotConfiguration.combinations(
                devices: [.iPhoneFullContent],
                layoutTraits: [.phonePortrait],
            ), settle: .settledAtLeast(minDuration: 0.6)) { InboxExample() }
            SnapshotCase(name: "SavedInbox", configurations: SnapshotConfiguration.combinations(
                devices: [.iPhoneFullContent],
                layoutTraits: [.phonePortrait],
            ), settle: .settledAtLeast(minDuration: 0.6)) { InboxExample(interrupted: true) }
            // The partial page can contain 256 paths. Cover the reader's actual
            // summary and patch, where the warning and retry action appear.
            SnapshotCase(
                name: "PartialComparison",
                configurations: SnapshotConfiguration.combinations(
                    devices: [.iPhoneFullContent],
                    layoutTraits: [.phonePortrait],
                ),
                settle: .settledAtLeast(minDuration: 0.6),
            ) { PartialComparisonExample() }
            SnapshotCase(name: "ReviewProgress", configurations: SnapshotConfiguration.combinations(
                devices: [.iPhoneFullContent],
                layoutTraits: [.phonePortrait],
            )) { ProgressExample() }
            SnapshotCase(name: "GitHubPreview", configurations: SnapshotConfiguration.combinations(
                devices: [.iPhoneFullContent],
                layoutTraits: [.phonePortrait],
            ), settle: .settledAtLeast(minDuration: 0.6)) { CodeExample().sample() }
            SnapshotCase(name: "RulesFolded", configurations: SnapshotConfiguration.combinations(
                devices: [.iPadFullContent],
                layoutTraits: [.tabletPortrait],
            ), settle: .settledAtLeast(minDuration: 0.6)) {
                PullRuleExample().sample(expanded: false)
            }
            SnapshotCase(name: "RulesExpanded", configurations: SnapshotConfiguration.combinations(
                devices: [.iPadFullContent],
                layoutTraits: [.tabletPortrait],
            ), settle: .settledAtLeast(minDuration: 0.6)) {
                PullRuleExample().sample(expanded: true)
            }
            SnapshotCase(name: "Unified", configurations: SnapshotConfiguration.combinations(
                devices: [.iPhoneFullContent],
                layoutTraits: [.phonePortrait],
            ), settle: .settledAtLeast(minDuration: 0.6)) { sample(split: false) }
            SnapshotCase(name: "Split", configurations: SnapshotConfiguration.combinations(
                devices: [.iPadFullContent],
                layoutTraits: [.tabletPortrait],
            ), settle: .settledAtLeast(minDuration: 0.6)) { sample(split: true) }
        }

        @MainActor private static func sample(split: Bool) -> some View {
            let blob = PullBlob(path: "Sources/RetryPolicy.swift", mode: "100644", oid: "old")
            let file = PullFile(
                id: "policy",
                status: "M",
                old: blob,
                new: PullBlob(path: blob.path, mode: blob.mode, oid: "new"),
                additions: 2,
                deletions: 1,
            )
            let patch = PullPatch(file: file, lines: [
                .init(kind: .header, old: nil, new: nil, text: "@@ -14,3 +14,4 @@"),
                .init(kind: .context, old: 14, new: 14, text: "func retry() {"),
                .init(kind: .deletion, old: 15, new: nil, text: "    sendImmediately()"),
                .init(kind: .addition, old: nil, new: 15, text: "    if hasReceipt { return }"),
                .init(kind: .addition, old: nil, new: 16, text: "    send()"),
                .init(kind: .context, old: 16, new: 17, text: "}"),
            ], issue: nil)
            let tests = PullFile(
                id: "tests",
                status: "A",
                old: nil,
                new: PullBlob(path: "Tests/RetryTests.swift", mode: "100644", oid: "tests"),
                additions: 5,
                deletions: 0,
            )
            let source = [
                "@Test func received() {",
                "    saveReceipt()",
                "    retry()",
                "    #expect(sends == 0)",
                "}",
            ]
            let testPatch = PullPatch(
                file: tests,
                lines: source.enumerated().map { i, text in PullLine(
                    kind: .addition,
                    old: nil,
                    new: i + 1,
                    text: text,
                ) },
                issue: nil,
            )
            let summary = PullSummary(
                id: .init(repository: "sample/Guides", number: 21),
                title: "Recover a queued download",
                baseRef: "main",
                headRef: "retry",
                base: "ffd27cda",
                head: "981cee71",
                draft: false,
                state: "Open",
            )
            let review = PullReview(
                repository: .init(
                    id: "repo",
                    name: "sample/Guides",
                    account: "sample",
                    registration: UUID(),
                ),
                metadata: .init(
                    summary: summary,
                    body: "Check for a saved receipt before retrying a download.",
                    stack: [],
                    issue: nil,
                ),
                diff: .init(
                    id: "pair",
                    base: summary.base,
                    mergeBase: summary.base,
                    head: summary.head,
                    files: [file, tests],
                ),
                focus: [.init(
                    reason: "What if the first request succeeded?",
                    fileID: file.id,
                    side: .new,
                    lines: 15 ... 15,
                    issue: nil,
                )],
                plans: [],
            )
            let reader = PullReader(review)
            reader.splitPreferred = split
            reader.setSplit(split)
            reader.display(patch)
            reader.display(testPatch)
            return NavigationStack {
                PullFeed(reader: reader, patch: { _, _ in patch }, image: { _, _ in Data() })
                    .navigationTitle("#21")
                    .navigationBarTitleDisplayMode(.inline)
            }.reviewRoot()
        }
    }

    #Preview("Pull request") { PullSnapshots.snapshotPreviews }
#endif

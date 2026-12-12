#if DEBUG
    import BroadwayUI
    import MrReviewAPI
    import SnapshotKit
    import SwiftUI

    public enum PullSnapshots: SnapshotProviding {
        public static var snapshots: [SnapshotCase] {
            // Inbox and the scrolling patch have full-content coverage below.
            // Compare the same open editor in two bounded tablet windows.
            SnapshotCase(
                name: "ReviewColumns",
                configurations: SnapshotConfiguration.combinations(devices: [
                    .viewport(
                        name: "wide",
                        size: CGSize(width: 1500, height: 930),
                        layoutTraits: .init(
                            horizontalSizeClass: .regular,
                            verticalSizeClass: .regular,
                            interfaceIdiom: .pad,
                        ),
                    ),
                    .viewport(
                        name: "narrow",
                        size: CGSize(width: 1200, height: 930),
                        layoutTraits: .init(
                            horizontalSizeClass: .regular,
                            verticalSizeClass: .regular,
                            interfaceIdiom: .pad,
                        ),
                    ),
                ]),
                settle: .settledAtLeast(minDuration: 0.6),
            ) { ReviewWindowExample() }
            SnapshotCase(name: "Inbox", configurations: SnapshotConfiguration.combinations(
                devices: [.iPhoneFullContent],
                layoutTraits: [.phonePortrait],
            ), settle: .settledAtLeast(minDuration: 0.6)) { InboxExample() }
            SnapshotCase(name: "InboxDetails", configurations: SnapshotConfiguration.combinations(
                devices: [.iPhoneFullContent],
                layoutTraits: [.phonePortrait],
            ), settle: .settledAtLeast(minDuration: 0.6)) { InboxExample(showDetails: true) }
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
            SnapshotCase(
                name: "ReviewProgress",
                configurations: SnapshotConfiguration.combinations(
                    devices: [.iPhoneFullContent],
                    layoutTraits: [.phonePortrait],
                ) + SnapshotConfiguration.combinations(devices: [
                    .viewport(
                        name: "wide",
                        size: CGSize(width: 820, height: 460),
                        layoutTraits: .init(
                            horizontalSizeClass: .regular,
                            verticalSizeClass: .regular,
                            interfaceIdiom: .pad,
                        ),
                    ),
                ]) + SnapshotConfiguration.combinations(
                    devices: [.iPhoneFullContent],
                    colorSchemes: [.dark],
                    dynamicTypes: [.accessibility1],
                    layoutTraits: [.phonePortrait],
                ),
            ) { ProgressExample() }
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
            SnapshotCase(
                name: "Markdown",
                configurations: SnapshotConfiguration.combinations(
                    devices: [.iPhoneFullContent],
                    layoutTraits: [.phonePortrait],
                ) + SnapshotConfiguration.combinations(
                    devices: [.iPadFullContent],
                    layoutTraits: [.tabletPortrait],
                ),
                settle: .settledAtLeast(minDuration: 0.6),
            ) { MarkdownPatchExample.view() }
            SnapshotCase(
                name: "TableExcerpts",
                configurations: SnapshotConfiguration.combinations(
                    devices: [.iPhoneFullContent],
                    layoutTraits: [.phonePortrait],
                ) + SnapshotConfiguration.combinations(
                    devices: [.iPadFullContent],
                    layoutTraits: [.tabletPortrait],
                ),
                settle: .settledAtLeast(minDuration: 0.6),
            ) { PullTableExample.view() }
            SnapshotCase(
                name: "ReadDocument",
                configurations: SnapshotConfiguration.combinations(
                    devices: [.iPhoneFullContent],
                    layoutTraits: [.phonePortrait],
                ) + SnapshotConfiguration.combinations(
                    devices: [.iPadFullContent],
                    layoutTraits: [.tabletPortrait],
                ),
                settle: .settledAtLeast(minDuration: 0.6),
            ) { MarkdownPatchExample.view(read: true) }
            SnapshotCase(name: "Unified", configurations: SnapshotConfiguration.combinations(
                devices: [.iPhoneFullContent],
                layoutTraits: [.phonePortrait],
            ), settle: .settledAtLeast(minDuration: 0.6)) { sample(split: false) }
            SnapshotCase(
                name: "DifferentiateWithoutColor",
                configurations: SnapshotConfiguration.combinations(
                    devices: [.iPhoneFullContent],
                    layoutTraits: [.phonePortrait],
                ),
                settle: .settledAtLeast(minDuration: 0.6),
            ) {
                sample(split: false, differentiateWithoutColor: true)
            }
            SnapshotCase(name: "Split", configurations: SnapshotConfiguration.combinations(
                devices: [.iPadFullContent],
                layoutTraits: [.tabletPortrait],
            ), settle: .settledAtLeast(minDuration: 0.6)) { sample(split: true) }
        }

        @MainActor private static func sample(
            split: Bool,
            differentiateWithoutColor: Bool = false,
        ) -> some View {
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
                    reason: """
                    - [The receipt check](https://github.com/sample/Guides/blob/981cee71/Sources/RetryPolicy.swift#L15) runs before `send()`. What happens if the first request **already succeeded**?
                    """,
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
            }
            .bTraitOverrides { traits, overrides in
                if differentiateWithoutColor {
                    var accessibility = traits.accessibility
                    accessibility.shouldDifferentiateWithoutColor = true
                    overrides.accessibility = accessibility
                }
            }
            .reviewRoot()
        }
    }

    struct ReviewWindowExample: View {
        @State private var columns = ReviewColumns()
        @State private var navigation = ReviewNavigation()
        @State private var reader: PullReader

        init() {
            let sample = CodeExample()
            let reader = PullReader(sample.review, discussion: sample.service)
            reader.display(PullRuleExample().patch)
            let draft = sample.draft
            reader.code?.state = sample.state([draft])
            reader.code?.edit(draft.anchor, thread: draft.threadID, saved: draft)
            _reader = State(initialValue: reader)
            let selected = ReviewNavigation()
            selected.inboxRowID = .pull(
                sample.review.metadata.summary.id,
                sample.review.repository.registration,
            )
            _navigation = State(initialValue: selected)
        }

        var body: some View {
            ReviewSplit(columns: columns, navigation: navigation) {
                List {
                    let summary = reader.review.metadata.summary
                    let current = InboxRow(
                        id: "snapshot",
                        version: "1",
                        section: .owner,
                        source: "sample/Stuff #539",
                        title: summary.title,
                        reason: "One private draft",
                        target: .pull(
                            summary.id,
                            registration: reader.review.repository.registration,
                        ),
                    )
                    InboxRows(
                        sections: InboxGroup.sections([current] + InboxExample.rows(), query: ""),
                        open: { _, _ in },
                        remind: { _ in },
                        cancel: { _ in },
                    )
                }
                .listStyle(.sidebar)
                .navigationTitle("Inbox")
            } detail: {
                NavigationStack {
                    PullFeed(
                        reader: reader,
                        patch: { _, _ in PullRuleExample().patch },
                        image: { _, _ in Data() },
                    )
                    .environment(\.reviewBar, .example(page: false))
                    .navigationTitle("#539")
                    .navigationBarTitleDisplayMode(.inline)
                }
            }
            .environment(\.timeZone, .gmt)
            .reviewRoot()
        }
    }

    #Preview("Pull request") { PullSnapshots.snapshotPreviews }
#endif

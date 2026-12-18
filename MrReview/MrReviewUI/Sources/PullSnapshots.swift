#if DEBUG
    import BroadwayUI
    import MrReviewAPI
    import SFSafeSymbols
    import SnapshotKit
    import SwiftUI

    public enum PullSnapshots: SnapshotProviding {
        public static var snapshots: [SnapshotCase] {
            for rail in [false, true] {
                // Hold the window and selected line constant as the sidebar changes width.
                SnapshotCase(
                    name: rail ? "FileRail" : "FileTree",
                    configurations: SnapshotConfiguration.combinations(devices: [
                        .viewport(
                            name: "wide",
                            size: CGSize(width: 980, height: 840),
                            layoutTraits: .init(
                                horizontalSizeClass: .regular,
                                verticalSizeClass: .regular,
                                interfaceIdiom: .pad,
                            ),
                        ),
                    ]),
                    settle: .settledAtLeast(minDuration: 0.8),
                ) { FileNavigationExample(rail: rail) }
            }
            SnapshotCase(
                name: "CompactFileRail",
                configurations: SnapshotConfiguration.combinations(devices: [
                    .viewport(
                        name: "phone",
                        size: CGSize(width: 390, height: 794),
                        layoutTraits: .phonePortrait,
                    ),
                ]),
                settle: .settledAtLeast(minDuration: 0.8),
            ) { FileNavigationExample(rail: true) }
            // The bounded window tests card placement. Inbox covers the full list below.
            SnapshotCase(
                name: "LibraryWindow",
                configurations: SnapshotConfiguration.combinations(devices: [
                    .viewport(
                        name: "phone",
                        size: CGSize(width: 402, height: 794),
                        layoutTraits: .phonePortrait,
                    ),
                    .viewport(
                        name: "wide",
                        size: CGSize(width: 1284, height: 750),
                        layoutTraits: .init(
                            horizontalSizeClass: .regular,
                            verticalSizeClass: .regular,
                            interfaceIdiom: .pad,
                        ),
                    ),
                ]),
                settle: .settledAtLeast(minDuration: 0.6),
            ) { LibraryWindowExample() }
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
            // Fixed screens include both card edges and the bottom action bar.
            for discussion in [false, true] {
                SnapshotCase(
                    name: discussion ? "DiscussionCard" : "ReviewCard",
                    configurations: SnapshotConfiguration.combinations(devices: [
                        .viewport(
                            name: "phone",
                            size: CGSize(width: 402, height: 794),
                            layoutTraits: .phonePortrait,
                        ),
                    ]),
                    settle: .settledAtLeast(minDuration: 0.6),
                ) { ReviewWindowExample(discussion: discussion) }
            }
            // The bounded phone checks that New version fits alongside Files and
            // Discussion. Capture the popover content separately at its natural width.
            SnapshotCase(name: "VersionHeader", configurations: SnapshotConfiguration.combinations(
                devices: [.viewport(
                    name: "phone",
                    size: CGSize(width: 390, height: 794),
                    layoutTraits: .phonePortrait,
                )],
            ), settle: .settledAtLeast(minDuration: 0.6)) {
                ReviewWindowExample(discussion: false, version: true)
            }
            SnapshotCase(name: "VersionPreview", configurations: SnapshotConfiguration.combinations(
                devices: [.fullContent(name: "phone", width: 338)],
                colorSchemes: [.light, .dark],
                layoutTraits: [.phonePortrait],
            ), settle: .settledAtLeast(minDuration: 0.6)) {
                PullVersionExample().preview.reviewRoot()
            }
            // Keep the file map, diff and decision controls visible around the
            // notice. The compact layout must still have room for Retry.
            SnapshotCase(
                name: "OfflineReview",
                configurations: SnapshotConfiguration.combinations(devices: [
                    .viewport(
                        name: "outer",
                        size: CGSize(width: 382, height: 644),
                        layoutTraits: .phonePortrait,
                    ),
                    .viewport(
                        name: "wide",
                        size: CGSize(width: 670, height: 822),
                        layoutTraits: .init(
                            horizontalSizeClass: .regular,
                            verticalSizeClass: .regular,
                            interfaceIdiom: .pad,
                        ),
                    ),
                ]),
                settle: .settledAtLeast(minDuration: 0.6),
            ) {
                ReviewWindowExample(discussion: false)
                    .environment(
                        \.offlineToast,
                        OfflineToast(context: .pull(saved: nil, discussion: true), retry: {}),
                    )
            }
            // The Duo outer screen leaves 382 × 644 points for content. Test the file
            // header and action bar here. Native toolbar placement needs a Duo runtime.
            SnapshotCase(
                name: "NarrowReview",
                configurations: SnapshotConfiguration.combinations(devices: [
                    .viewport(
                        name: "phone",
                        size: CGSize(width: 382, height: 644),
                        layoutTraits: .phonePortrait,
                    ),
                ]),
                settle: .settledAtLeast(minDuration: 0.6),
            ) { ReviewWindowExample(discussion: false) }
            SnapshotCase(
                name: "CodeDiscussion",
                configurations: SnapshotConfiguration.combinations(
                    devices: [.viewport(
                        name: "phone",
                        size: CGSize(width: 402, height: 794),
                        layoutTraits: .phonePortrait,
                    )],
                    colorSchemes: [.light, .dark],
                ),
                settle: .settledAtLeast(minDuration: 0.6),
            ) { ReviewWindowExample(showList: true) }
            SnapshotCase(
                name: "ThreadCard",
                configurations: SnapshotConfiguration.combinations(devices: [
                    .viewport(
                        name: "phone",
                        size: CGSize(width: 402, height: 794),
                        layoutTraits: .phonePortrait,
                    ),
                    .viewport(
                        name: "wide",
                        size: CGSize(width: 1360, height: 880),
                        layoutTraits: .init(
                            horizontalSizeClass: .regular,
                            verticalSizeClass: .regular,
                            interfaceIdiom: .pad,
                        ),
                    ),
                ]),
                settle: .settledAtLeast(minDuration: 0.6),
            ) { ReviewWindowExample(showThread: true) }
            // The Duo frame supplies the safe inset, but the host has no Duo
            // clock. Its measured 27.2 region exercises the full path above the
            // cards, where an edge-to-edge background could cover the buttons.
            SnapshotCase(
                name: "ThreadHeader",
                configurations: SnapshotConfiguration.combinations(devices: [.duoInnerPortrait]),
                settle: .settledAtLeast(minDuration: 0.6),
            ) {
                ReviewWindowExample(showThread: true)
                    .environment(\.paneHeaderOcclusions, [
                        CGRect(x: 525, y: 0, width: 144, height: 82),
                    ])
            }
            // The dock and deck are intentionally bounded. Check the full list and
            // stacked screenshots at the first accessibility size without their shells.
            for showThread in [false, true] {
                SnapshotCase(
                    name: showThread ? "ThreadMessages" : "DiscussionIndex",
                    configurations: SnapshotConfiguration.combinations(
                        devices: [.fullContent(name: "iPhone", width: 360)],
                        dynamicTypes: [.accessibility1],
                        layoutTraits: [.phonePortrait],
                    ),
                    settle: .settledAtLeast(minDuration: 0.6),
                ) { DiscussionExample(showThread: showThread).reviewRoot() }
            }
            // The bounded review card ends before the last line's full conversation.
            SnapshotCase(name: "InlineComments", configurations: SnapshotConfiguration.combinations(
                devices: [.fullContent(name: "iPhone", width: 402)],
                colorSchemes: [.light, .dark],
                layoutTraits: [.phonePortrait],
            ), settle: .settledAtLeast(minDuration: 0.6)) { InlineCommentsExample.view() }
            SnapshotCase(name: "Syntax", configurations: SnapshotConfiguration.combinations(
                devices: [.iPhoneFullContent],
                colorSchemes: [.light, .dark],
                layoutTraits: [.phonePortrait],
            ), settle: .settledAtLeast(minDuration: 0.6)) { SyntaxExample.view() }
            SnapshotCase(name: "Inbox", configurations: SnapshotConfiguration.combinations(
                devices: [.iPhoneFullContent],
                layoutTraits: [.phonePortrait],
            ), settle: .settledAtLeast(minDuration: 0.6)) { InboxExample() }
            SnapshotCase(name: "AllReviews", configurations: SnapshotConfiguration.combinations(
                devices: [.iPhoneFullContent],
                layoutTraits: [.phonePortrait],
            ), settle: .settledAtLeast(minDuration: 0.6)) { InboxExample(tab: .all) }
            for page in [ReviewPreview.Page.changes, .stack, .focus] {
                SnapshotCase(
                    name: "Library\(page.rawValue.replacingOccurrences(of: " ", with: ""))",
                    configurations: SnapshotConfiguration.combinations(
                        devices: [page == .changes ? .fullContent(name: "iPhone", width: 402) :
                            .iPhoneFullContent],
                        layoutTraits: [.phonePortrait],
                    ),
                    settle: .settledAtLeast(minDuration: 0.6),
                ) {
                    ReviewPreviewSheet(
                        preview: InboxExample.preview(page),
                        index: InboxExample.index,
                        open: { _ in },
                    ).reviewRoot()
                }
            }
            SnapshotCase(
                name: "MixedChanges",
                configurations: SnapshotConfiguration.combinations(
                    devices: [.fullContent(name: "iPhone", width: 402)],
                    layoutTraits: [.phonePortrait],
                ) + SnapshotConfiguration.combinations(
                    devices: [.iPhoneFullContent],
                    colorSchemes: [.dark],
                    dynamicTypes: [.accessibility1],
                    layoutTraits: [.phonePortrait],
                ),
                settle: .settledAtLeast(minDuration: 0.6),
            ) {
                ReviewPreviewSheet(
                    preview: InboxExample.preview(.changes),
                    index: InboxExample.mixedChanges,
                    open: { _ in },
                ).reviewRoot()
            }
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
                        size: CGSize(width: 820, height: 590),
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
            SnapshotCase(name: "FileMap", configurations: SnapshotConfiguration.combinations(
                devices: [.fullContent(name: "phone", width: 388)],
                layoutTraits: [.phonePortrait],
            )) { FileMapExample() }
            SnapshotCase(
                name: "SmallCurrentFile",
                configurations: SnapshotConfiguration.combinations(
                    devices: [.iPhoneFullContent],
                    layoutTraits: [.phonePortrait],
                ),
            ) { ProgressExample(dense: true) }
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
                    .environment(
                        \.reviewBar,
                        .example(page: false, total: review.diff.files.count, path: blob.path),
                    )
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

    private struct LibraryWindowExample: View {
        @State private var navigation = ReviewNavigation()

        var body: some View {
            ReviewSplit(navigation: navigation) {
                InboxExample()
            } detail: {
                EmptyView()
            }
            .environment(\.timeZone, .gmt)
            .reviewRoot()
        }
    }

    struct ReviewWindowExample: View {
        @State private var navigation = ReviewNavigation()
        @State private var reader: PullReader

        private let offer: PullVersionOffer?

        init(
            discussion: Bool = true,
            showList: Bool = false,
            showThread: Bool = false,
            version: Bool = false,
        ) {
            let sample = CodeExample()
            let reader = PullReader(sample.review, discussion: sample.service)
            reader.display(PullRuleExample().patch)
            offer = version ? PullVersionExample.offer(for: reader.review) : nil
            let draft = sample.draft
            reader.code?.state = showList || showThread ? sample.discussionExample : sample
                .state([draft])
            if showThread {
                reader.code?.open(.thread(sample.thread.id))
            } else if showList {
                reader.code?.open()
            } else if discussion {
                reader.code?.edit(draft.anchor, thread: draft.threadID, saved: draft)
                reader.code?.editors.values.first?.text = sample.editedReply
            }
            _reader = State(initialValue: reader)
            let selected = ReviewNavigation()
            selected.selection = .pull(sample.review.metadata.summary.id)
            selected.visit(.review)
            selected.inboxRowID = .pull(
                sample.review.metadata.summary.id,
                sample.review.repository.registration,
            )
            _navigation = State(initialValue: selected)
        }

        var body: some View {
            ReviewSplit(navigation: navigation) {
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
                InboxExample(current: current)
            } detail: {
                NavigationStack {
                    PullFeed(
                        reader: reader,
                        patch: { _, _ in PullRuleExample().patch },
                        image: { _, _ in Data() },
                    )
                    .toolbar {
                        if let offer {
                            PullVersionToolbar(
                                reader: reader,
                                offer: offer,
                                loading: false,
                                open: {},
                            )
                        }
                    }
                    .environment(\.reviewBar, .example(page: false, path: "Package.resolved"))
                    .navigationTitle("#539")
                    .navigationBarTitleDisplayMode(.inline)
                }
            }
            .environment(\.timeZone, .gmt)
            .environment(\.gitHubImageLoader, DiscussionExample.images)
            .reviewRoot()
        }
    }

    private struct DiscussionExample: View {
        let showThread: Bool
        @Environment(\.reviewStyle) private var style
        @State private var reader: PullReader = {
            let sample = CodeExample()
            let reader = PullReader(sample.review, discussion: sample.service)
            reader.display(PullRuleExample().patch)
            reader.code?.state = sample.discussionExample
            reader.code?.open(.thread(sample.thread.id))
            return reader
        }()

        var body: some View {
            Group {
                if let code = reader.code, let thread = code.feedback?.threads.first {
                    if showThread {
                        CodeThreadView(reader: reader, code: code, id: thread.id)
                            .conversation(thread)
                    } else {
                        CodeDiscussionList(code: code)
                    }
                }
            }
            .background(style.deck.surface)
            .environment(\.allowsGitHubPreviews, true)
            .environment(\.gitHubImageLoader, Self.images)
            .environment(\.conversationFont, style.conversation.message)
            .environment(\.reviewMarkdownLinks, .pull(reader.review.metadata.summary))
        }

        static let images = GitHubImageFixture { url in
            // Keep the attachment previews deterministic and independent of GitHub.
            let dark = url.lastPathComponent == "dark.png"
            let sample = VStack(alignment: .leading, spacing: 12) {
                Text("December").font(.largeTitle.bold())
                Text("Upcoming trips").font(.headline).foregroundStyle(.secondary)
                Divider()
                ForEach(["Berlin", "Paris", "London"], id: \.self) { city in
                    HStack {
                        Text(verbatim: city).font(.title3)
                        Spacer()
                        Image(systemSymbol: .chevronForward).foregroundStyle(.secondary)
                    }
                }
            }
            .padding(20)
            .frame(width: 244, height: 284, alignment: .topLeading)
            .background(.background)
            .environment(\.colorScheme, dark ? .dark : .light)
            return ImageRenderer(content: sample).uiImage
        }
    }

    #Preview("Pull request") { PullSnapshots.snapshotPreviews }
#endif

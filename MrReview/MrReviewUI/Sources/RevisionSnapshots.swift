#if DEBUG
    import MrReviewAPI
    import SnapshotKit
    import SwiftUI

    public enum RevisionSnapshots: SnapshotProviding {
        public static var snapshots: [SnapshotCase] {
            let phone = SnapshotConfiguration.combinations(
                devices: [.iPhone],
                layoutTraits: [.phonePortrait],
            )
            let sheet = SnapshotConfiguration.combinations(
                devices: [.iPhoneFullContent],
                layoutTraits: [.phonePortrait],
            )
            SnapshotCase(
                name: "AskPermission",
                configurations: sheet,
                settle: .settledAtLeast(minDuration: 0.6),
            ) {
                AskConfirmation(
                    question: "Could a retry save my comment twice?",
                    agent: ReviewAgent(id: "linked", forksConversation: true),
                    started: true,
                ) {}
                    .reviewRoot()
            }
            // Exercise the alternate disclosure at a larger reading size.
            SnapshotCase(
                name: "AskFresh",
                configurations: SnapshotConfiguration.combinations(
                    devices: [.iPhoneFullContent],
                    dynamicTypes: [.accessibility2],
                    layoutTraits: [.phonePortrait],
                ),
                settle: .settledAtLeast(minDuration: 0.6),
            ) {
                AskConfirmation(
                    question: "Could a retry save my comment twice?",
                    agent: ReviewAgent(id: "fresh", forksConversation: false),
                    started: false,
                ) {}
                    .reviewRoot()
            }
            SnapshotCase(
                name: "BatchPublication",
                configurations: sheet,
                settle: .settledAtLeast(minDuration: 0.6),
            ) {
                DiscussionFixture().batchPreview()
            }
            SnapshotCase(
                name: "ReviewChecks",
                configurations: sheet,
                settle: .settledAtLeast(minDuration: 0.6),
            ) {
                DiscussionFixture().clearancePreview()
            }
            // Capture the scrolling sheet content independently. The tablet
            // exercises the same conversation beside its highlighted passage.
            SnapshotCase(name: "Discussion", configurations: SnapshotConfiguration.combinations(
                devices: [.iPhoneFullContent],
                layoutTraits: [.phonePortrait],
            ), settle: .settledAtLeast(minDuration: 0.6)) {
                DiscussionPreview(wide: false)
            }
            SnapshotCase(
                name: "DiscussionMargin",
                configurations: SnapshotConfiguration.combinations(
                    devices: [.iPad],
                    layoutTraits: [.tabletPortrait],
                ),
                settle: .settledAtLeast(minDuration: 0.6),
            ) {
                DiscussionPreview(wide: true)
            }
            SnapshotCase(
                name: "Named",
                configurations: phone,
                settle: .settledAtLeast(minDuration: 0.6),
            ) {
                fixture(changes: false)
            }
            SnapshotCase(
                name: "Changes",
                configurations: phone,
                settle: .settledAtLeast(minDuration: 0.6),
            ) {
                fixture(changes: true)
            }
            SnapshotCase(name: "WideChanges", configurations: SnapshotConfiguration.combinations(
                devices: [.iPad],
                colorSchemes: [.dark],
                layoutTraits: [.tabletPortrait],
            ), settle: .settledAtLeast(minDuration: 0.6)) {
                fixture(changes: true)
            }
        }

        @MainActor private static func fixture(changes: Bool) -> some View {
            let beforePage = page("Discard the saved copy when a retry starts.")
            let afterPage = page("Keep the saved copy until the Mac confirms the replacement.")
            let before = content(beforePage, digest: "one")
            let after = content(afterPage, digest: "two")
            let earlier = ReviewRevision(
                id: "one",
                title: "First draft",
                author: "Reviewer",
                explanation: "Retry the interrupted save.",
                digest: before.digest,
                created: .distantPast,
                parents: [],
                base: nil,
                order: [],
            )
            let later = ReviewRevision(
                id: "two",
                title: "Safer retries",
                author: "Reviewer",
                explanation: "Keep a readable copy if the retry fails.",
                digest: after.digest,
                created: .distantPast,
                parents: [earlier.id],
                base: earlier.id,
                order: [],
            )
            let display = DisplayedReview(
                reader: ReaderState(content: after, page: afterPage),
                revision: later,
            )
            display.earlier = earlier
            display.before = before
            display.showingChanges = changes
            let model = ReviewDetailModel()
            model.timeline = ReviewTimeline(revisions: [earlier, later])
            model.displayed = display
            return NavigationStack {
                Group {
                    if display.showingChanges {
                        ReviewComparisonView(
                            before: before,
                            after: after,
                            pageID: afterPage.id,
                            section: nil,
                            loadBefore: { _ in Data() },
                            loadAfter: { _ in Data() },
                            state: display.comparison,
                            display: display,
                        )
                        .navigationTitle("Changes")
                        .navigationBarTitleDisplayMode(.inline)
                    } else {
                        ReaderView(reader: display.reader) { _ in Data() }
                    }
                }
                .toolbar { RevisionToolbar(model: model, display: display, reviewID: "example") }
                .safeAreaInset(edge: .top) { RevisionLabel(model: model, display: display) }
            }
            .reviewRoot()
        }

        private static func page(_ text: String) -> ReviewDocument {
            ReviewDocument(id: "page", path: "01-recovery.md", title: "Recovery", blocks: [
                .init(
                    id: "title",
                    kind: .heading,
                    source: "# Retry policy",
                    line: 1,
                    endLine: 1,
                    level: 1,
                    text: "Retry policy",
                ),
                .init(id: "change", kind: .paragraph, source: text, line: 3, endLine: 3),
            ])
        }

        private static func content(_ page: ReviewDocument, digest: String) -> ReviewContent {
            ReviewContent(digest: digest, pages: [page], focus: [
                .init(
                    id: "focus",
                    reason: "What if the retry fails?",
                    pageID: page.id,
                    blockIDs: ["change"],
                ),
            ], assets: [])
        }
    }

    #Preview("Versions") { RevisionSnapshots.snapshotPreviews }
#endif

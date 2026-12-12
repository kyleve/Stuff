#if DEBUG
    import MrReviewAPI
    import SnapshotKit
    import SwiftUI

    public enum ReaderSnapshots: SnapshotProviding {
        public static var snapshots: [SnapshotCase] {
            let phone = SnapshotConfiguration.combinations(
                devices: [.iPhoneFullContent],
                layoutTraits: [.phonePortrait],
            )
            SnapshotCase(
                name: "Full",
                configurations: phone,
                settle: .settledAtLeast(minDuration: 0.6),
            ) {
                fixture(focused: false)
            }
            SnapshotCase(
                name: "Focus",
                configurations: phone,
                settle: .settledAtLeast(minDuration: 0.6),
            ) {
                fixture(focused: true)
            }
            SnapshotCase(
                name: "Paper",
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
                ]),
                settle: .settledAtLeast(minDuration: 0.6),
            ) { PaperExample() }
            SnapshotCase(name: "LargeText", configurations: SnapshotConfiguration.combinations(
                devices: [.iPhoneFullContent],
                colorSchemes: [.dark],
                dynamicTypes: [.accessibility3],
                contrasts: [.increased],
                layoutTraits: [.phonePortrait],
            ), settle: .settledAtLeast(minDuration: 0.6)) {
                fixture(focused: true)
            }
            SnapshotCase(
                name: "Wide",
                configurations: SnapshotConfiguration.combinations(
                    devices: [.iPad],
                    layoutTraits: [.tabletPortrait],
                ),
                settle: .settledAtLeast(minDuration: 0.6),
            ) {
                NavigationSplitView {
                    List { Text("Recovering a draft") }.navigationTitle("Plans")
                } detail: { fixture(focused: false) }
                    .reviewRoot()
            }
        }

        @MainActor private static func fixture(focused: Bool) -> some View {
            let page = ReviewDocument(
                id: "plan",
                path: "01-recovery.md",
                title: "Draft recovery",
                blocks: [
                    .init(
                        id: "title",
                        kind: .heading,
                        source: "# Recovering a draft",
                        line: 1,
                        endLine: 1,
                        level: 1,
                        anchor: "retry",
                        text: "Recovering a draft",
                    ),
                    .init(
                        id: "before",
                        kind: .paragraph,
                        source: "A reviewer edits a draft while the Mac is offline.",
                        line: 3,
                        endLine: 3,
                    ),
                    .init(
                        id: "decision",
                        kind: .paragraph,
                        source: "Keep the **last saved copy** until the Mac confirms the replacement. See the [retry policy](#retry).",
                        line: 5,
                        endLine: 5,
                    ),
                    .init(
                        id: "figure",
                        kind: .figure,
                        source: "![Keep the saved copy while reconnecting](retry.png)",
                        line: 7,
                        endLine: 7,
                        assetID: "image",
                        text: "Keep the saved copy while reconnecting.",
                    ),
                    .init(
                        id: "after",
                        kind: .paragraph,
                        source: "An interrupted save can safely be retried.",
                        line: 9,
                        endLine: 9,
                    ),
                ],
            )
            let overview = ReviewDocument(
                id: "overview",
                path: "README.md",
                title: "Overview",
                blocks: [
                    .init(
                        id: "review",
                        kind: .heading,
                        source: "## Review focus",
                        line: 1,
                        endLine: 1,
                        level: 2,
                        text: "Review focus",
                    ),
                    .init(
                        id: "question",
                        kind: .list,
                        source: "- [Could a **failed retry**](01-recovery.md#retry) overwrite the saved copy?",
                        line: 3,
                        endLine: 3,
                    ),
                ],
            )
            let content = ReviewContent(digest: "draft", pages: [page, overview], focus: [
                .init(
                    id: "one",
                    reason: "Could a failed retry overwrite the saved copy?",
                    pageID: page.id,
                    blockIDs: ["decision", "figure"],
                    sourcePageID: overview.id,
                    sourceLine: 3,
                ),
            ], assets: [])
            let reader = ReaderState(content: content, page: page)
            if focused {
                reader.toggleFocus()
            }
            let image = diagram()
            return NavigationStack {
                ReaderView(reader: reader) { _ in image }
                    .environment(
                        \.reviewBar,
                        .example(page: true, total: 2, folded: focused ? 2 : 0),
                    )
            }.reviewRoot()
        }

        /// Draw the bundled example locally so capture never needs a running service.
        @MainActor private static func diagram() -> Data {
            UIGraphicsImageRenderer(size: CGSize(width: 480, height: 108)).pngData { context in
                UIColor.white.setFill()
                context.fill(CGRect(x: 0, y: 0, width: 480, height: 108))
                let labels = ["Saved", "Retry", "Confirmed"]
                for (index, text) in labels.enumerated() {
                    let x = CGFloat(index) * 162 + 12
                    let rect = CGRect(x: x, y: 26, width: 132, height: 56)
                    UIColor(red: 0.86, green: 0.9, blue: 1, alpha: 1).setFill()
                    UIBezierPath(roundedRect: rect, cornerRadius: 12).fill()
                    let attributes: [NSAttributedString.Key: Any] = [
                        .font: UIFont.systemFont(ofSize: 19, weight: .medium),
                        .foregroundColor: UIColor.black,
                    ]
                    let size = text.size(withAttributes: attributes)
                    text.draw(
                        at: CGPoint(x: rect.midX - size.width / 2, y: rect.midY - size.height / 2),
                        withAttributes: attributes,
                    )
                    if index < 2 {
                        "→".draw(
                            at: CGPoint(x: rect.maxX + 6, y: rect.midY - 12),
                            withAttributes: attributes,
                        )
                    }
                }
            }
        }
    }

    #Preview("Reader") { ReaderSnapshots.snapshotPreviews }
#endif

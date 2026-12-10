#if DEBUG
    import MrReviewAPI
    import SwiftUI

    @MainActor
    enum MarkdownPatchExample {
        static let file = PullFile(
            id: "guide",
            status: "M",
            old: .init(path: "Plans/Downloads/README.md", mode: "100644", oid: "old"),
            new: .init(path: "Plans/Downloads/README.md", mode: "100644", oid: "new"),
            additions: 3,
            deletions: 1,
        )

        static let patch = PullPatch(file: file, lines: [
            .init(kind: .header, old: nil, new: nil, text: "@@ -1,5 +1,7 @@"),
            .init(kind: .context, old: 1, new: 1, text: "# Offline reading"),
            .init(kind: .context, old: 2, new: 2, text: ""),
            .init(
                kind: .deletion,
                old: 3,
                new: nil,
                text: "Retry every download when the connection returns.",
            ),
            .init(
                kind: .addition,
                old: nil,
                new: 3,
                text: "Check the **saved receipt** before retrying a download. This keeps a second copy out of the library.",
            ),
            .init(kind: .context, old: 4, new: 4, text: ""),
            .init(kind: .context, old: 5, new: 5, text: "## What to test"),
            .init(
                kind: .addition,
                old: nil,
                new: 6,
                text: "- Open a saved book in *airplane mode*.",
            ),
            .init(kind: .addition, old: nil, new: 7, text: "- Reconnect and check `receipt.id`."),
        ], issue: nil)

        static var review: PullReview {
            let summary = PullSummary(
                id: .init(repository: "sample/Books", number: 24),
                title: "Keep one copy of each book",
                baseRef: "main",
                headRef: "offline",
                base: "ffd27cda",
                head: "981cee71",
                draft: false,
                state: "Open",
            )
            return PullReview(
                repository: .init(
                    id: "repo",
                    name: "sample/Books",
                    account: "sample",
                    registration: UUID(),
                ),
                metadata: .init(
                    summary: summary,
                    body: "The reader now checks for a **receipt** before calling `download()` again.",
                    stack: [],
                    issue: nil,
                ),
                diff: .init(
                    id: "pair",
                    base: summary.base,
                    mergeBase: summary.base,
                    head: summary.head,
                    files: [file],
                ),
                focus: [],
                plans: [],
            )
        }

        static func view() -> some View {
            let reader = PullReader(review)
            reader.display(patch)
            return NavigationStack {
                PullFeed(reader: reader, patch: { _, _ in patch }, image: { _, _ in Data() })
                    .navigationTitle("#24")
                    .navigationBarTitleDisplayMode(.inline)
            }.reviewRoot()
        }
    }

    #Preview("Markdown in a pull request") { MarkdownPatchExample.view() }
#endif

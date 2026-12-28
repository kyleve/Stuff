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
            additions: 4,
            deletions: 1,
        )

        static let patch = PullPatch(file: file, lines: [
            .init(kind: .header, old: nil, new: nil, text: "@@ -1,5 +1,8 @@"),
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
                text: "Check the **saved receipt** before retrying a download.",
            ),
            .init(
                kind: .addition,
                old: nil,
                new: 4,
                text: "This keeps a second copy out of the library.",
            ),
            .init(kind: .context, old: 4, new: 5, text: ""),
            .init(kind: .context, old: 5, new: 6, text: "## What to test"),
            .init(
                kind: .addition,
                old: nil,
                new: 7,
                text: "- Open a saved book in *airplane mode*.",
            ),
            .init(kind: .addition, old: nil, new: 8, text: "- Reconnect and check `receipt.id`."),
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
                archives: [],
            )
        }

        static let document = PullMarkdown(
            page: .init(id: "guide", path: file.path, title: "Offline reading", blocks: [
                .init(
                    id: "start",
                    kind: .heading,
                    source: "# Offline reading",
                    line: 1,
                    endLine: 1,
                    level: 1,
                ),
                .init(
                    id: "body",
                    kind: .paragraph,
                    source: patch.lines[4].text + "\n" + patch.lines[5].text,
                    line: 3,
                    endLine: 4,
                ),
                .init(
                    id: "test",
                    kind: .heading,
                    source: "## What to test",
                    line: 6,
                    endLine: 6,
                    level: 2,
                    anchor: "what-to-test",
                ),
                .init(
                    id: "items",
                    kind: .list,
                    source: patch.lines[8].text + "\n" + patch.lines[9].text,
                    line: 7,
                    endLine: 8,
                ),
            ]),
            source: patch.lines.compactMap { $0.new == nil ? nil : $0.text }
                .joined(separator: "\n"),
            links: [:],
            assets: [:],
        )

        static func view(read: Bool = false) -> some View {
            let reader = PullReader(review, documents: .init(
                page: { _, _ in document },
                asset: { _, _, _ in Data() },
            ))
            if read {
                reader.section(file.id)?.document = document
                reader.present(.read, file: file.id)
            }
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

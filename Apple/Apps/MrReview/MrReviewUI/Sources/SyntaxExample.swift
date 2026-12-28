#if DEBUG
    import MrReviewAPI
    import SwiftUI

    @MainActor
    enum SyntaxExample {
        static let file = PullFile(
            id: "retry",
            status: "M",
            old: .init(path: "Client/Retry.swift", mode: "100644", oid: "old"),
            new: .init(path: "Client/Retry.swift", mode: "100644", oid: "new"),
            additions: 1,
            deletions: 1,
        )

        static var patch: PullPatch {
            .init(file: file, lines: [
                .init(kind: .header, old: nil, new: nil, text: "@@ -1,4 +1,4 @@"),
                .init(kind: .context, old: 1, new: 1, text: "func retry(_ count: Int) -> Bool {"),
                .init(kind: .context, old: 2, new: 2, text: "    // Limit requests."),
                .init(kind: .deletion, old: 3, new: nil, text: "    return count < 5"),
                .init(kind: .addition, old: nil, new: 3, text: "    return count < 2"),
                .init(kind: .context, old: 4, new: 4, text: "}"),
            ], issue: nil)
        }

        /// Recorded from the bundled Swift grammar. Keep snapshots independent of Node.
        static let runs: [SyntaxRun] = [
            .init(line: 1, start: 0, length: 4, kind: .keyword),
            .init(line: 1, start: 5, length: 5, kind: .function),
            .init(line: 1, start: 11, length: 1, kind: .function),
            .init(line: 1, start: 20, length: 3, kind: .type),
            .init(line: 1, start: 28, length: 4, kind: .type),
            .init(line: 2, start: 4, length: 18, kind: .comment),
            .init(line: 3, start: 4, length: 6, kind: .keyword),
            .init(line: 3, start: 19, length: 1, kind: .literal),
        ]

        static func reader() -> PullReader {
            let summary = PullSummary(
                id: .init(repository: "sample/Client", number: 24),
                title: "Limit retries",
                baseRef: "main",
                headRef: "retries",
                base: "base",
                head: "head",
                draft: false,
                state: "Open",
            )
            let review = PullReview(
                repository: .init(
                    id: "repo",
                    name: summary.id.repository,
                    account: "sample",
                    registration: UUID(),
                ),
                metadata: .init(
                    summary: summary,
                    body: "Try twice before asking the user to reconnect.",
                    stack: [],
                    issue: nil,
                ),
                diff: .init(
                    id: "pair",
                    base: "base",
                    mergeBase: "base",
                    head: "head",
                    files: [file],
                ),
                focus: [],
                plans: [],
            )
            let reader = PullReader(review)
            reader.display(patch)
            return reader
        }

        static func view() -> some View {
            let reader = reader()
            let syntax = ReviewSyntax(
                generation: UUID(),
                loadSnippet: { _, _ in nil },
                loadLines: { target, context in
                    guard target.fileID == file.id, context == 3 else { return nil }
                    return SyntaxLines(.init(old: runs, new: runs))
                },
            )
            return NavigationStack {
                PullFeed(reader: reader, patch: { _, _ in patch }, image: { _, _ in Data() })
                    .navigationTitle("#24")
                    .navigationBarTitleDisplayMode(.inline)
            }
            .environment(\.reviewSyntax, syntax)
            .reviewRoot()
        }
    }

    #Preview("Swift diff") { SyntaxExample.view() }
#endif

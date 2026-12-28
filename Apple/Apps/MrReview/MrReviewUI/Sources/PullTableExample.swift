#if DEBUG
    import MrReviewAPI
    import SwiftUI

    /// The first excerpt starts in the body. The second starts at the rule
    /// separating the headings from the data. Neither includes the headings.
    @MainActor
    enum PullTableExample {
        static let file = PullFile(
            id: "protocol",
            status: "M",
            old: .init(path: "Specifications/README.md", mode: "100644", oid: "old"),
            new: .init(path: "Specifications/README.md", mode: "100644", oid: "new"),
            additions: 2,
            deletions: 2,
        )

        static func blocks(_ side: PullSide) -> [ReviewBlock] {
            let old = side == .old
            let mapping = [
                "| Model state or action | Production counterpart |",
                "| --- | --- |",
                "| `submitted` | The latest command sequence |",
                "| `desired` | The requested setting |",
                old ? "| Stale permission rejection | The sequence guard after permission |"
                    :
                    "| `rejectedCommands` | IDs of requests rejected by the sequence guard after permission |",
            ]
            let checks = [
                "| Configuration | Commands | Authorized | Generated / distinct states | Depth |",
                "| --- | --- | --- | --- | --- |",
                "| `CurrentRepeated.cfg` | enable, enable, disable | true | \(old ? "96 / 56" : "100 / 60") | 12 |",
            ]
            return [
                .init(
                    id: "mapping",
                    kind: .table,
                    source: mapping.joined(separator: "\n"),
                    line: 14,
                    endLine: 18,
                ),
                .init(
                    id: "checks",
                    kind: .table,
                    source: checks.joined(separator: "\n"),
                    line: 63,
                    endLine: 65,
                ),
            ]
        }

        static var patch: PullPatch {
            let old = blocks(.old)
            let new = blocks(.new)
            var lines = [PullLine]()
            for index in old.indices {
                let before = old[index].source.components(separatedBy: "\n")
                let after = new[index].source.components(separatedBy: "\n")
                let end = old[index].endLine
                lines.append(.init(
                    kind: .header,
                    old: nil,
                    new: nil,
                    text: "@@ -\(end - 1),2 +\(end - 1),2 @@",
                ))
                lines.append(.init(
                    kind: .context,
                    old: end - 1,
                    new: end - 1,
                    text: before[before.count - 2],
                ))
                lines.append(.init(
                    kind: .deletion,
                    old: end,
                    new: nil,
                    text: before[before.count - 1],
                ))
                lines.append(.init(
                    kind: .addition,
                    old: nil,
                    new: end,
                    text: after[after.count - 1],
                ))
            }
            return .init(file: file, lines: lines, issue: nil)
        }

        static var review: PullReview {
            let summary = PullSummary(
                id: .init(repository: "sample/Recorder", number: 24),
                title: "Track rejected permission requests",
                baseRef: "main",
                headRef: "recording",
                base: "ffd27cda",
                head: "981cee71",
                draft: false,
                state: "Open",
            )
            return PullReview(
                repository: .init(
                    id: "repo",
                    name: summary.id.repository,
                    account: "sample",
                    registration: UUID(),
                ),
                metadata: .init(
                    summary: summary,
                    body: "Check the repeated enable case.",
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

        static func view() -> some View {
            let reader = PullReader(review, documents: .init(
                page: { _, side in
                    PullMarkdown(
                        page: .init(
                            id: file.id,
                            path: file.path,
                            title: "Protocol",
                            blocks: blocks(side),
                        ),
                        source: "",
                        links: [:],
                        assets: [:],
                    )
                },
                asset: { _, _, _ in Data() },
            ))
            let inputs = PullProjectionInputs(
                split: false,
                focus: [],
                only: false,
                target: nil,
                rules: nil,
                expanded: false,
                revealed: [],
            )
            let prepared = PullPreparation(
                patch,
                inputs: inputs,
                tables: [.old: blocks(.old), .new: blocks(.new)],
                repository: reader.review.repository.name,
                mergeBase: reader.review.diff.mergeBase,
                head: reader.review.diff.head,
            )
            reader.display(patch, prepared: prepared)
            return NavigationStack {
                PullFeed(reader: reader, patch: { _, _ in patch }, image: { _, _ in Data() })
                    .navigationTitle("#24")
                    .navigationBarTitleDisplayMode(.inline)
            }.reviewRoot()
        }
    }

    #Preview("Table excerpts") { PullTableExample.view() }
#endif

#if DEBUG
    import Foundation
    import MrReviewAPI
    import SwiftUI

    /// Illustrative excerpt of #539. The abbreviated hashes make the shared
    /// coordinates legible in both captures.
    @MainActor
    struct PullRuleExample {
        let file = PullFile(
            id: "lock",
            status: "M",
            old: .init(path: "Package.resolved", mode: "100644", oid: "old"),
            new: .init(path: "Package.resolved", mode: "100644", oid: "new"),
            additions: 2,
            deletions: 2,
        )
        var patch: PullPatch {
            PullPatch(file: file, lines: [
                .init(kind: .header, old: nil, new: nil, text: "@@ -9,2 +9,2 @@"),
                .init(kind: .deletion, old: 9, new: nil, text: #""revision" : "c1605f10…","#),
                .init(kind: .deletion, old: 10, new: nil, text: #""version" : "0.12.0""#),
                .init(kind: .addition, old: nil, new: 9, text: #""revision" : "7a1d34ae…","#),
                .init(kind: .addition, old: nil, new: 10, text: #""version" : "0.13.1""#),
            ], issue: nil)
        }

        var review: PullReview {
            let summary = PullSummary(
                id: .init(repository: "sample/Stuff", number: 539),
                title: "Update AccessibilitySnapshot",
                baseRef: "main",
                headRef: "upgrade",
                base: "base",
                head: "head",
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
                    body: "Illustrative excerpt with shortened hashes.",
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
        }

        func result(_ override: PullCriticality? = nil, settings: Bool = false) -> PullRuleResult {
            let path = ".mrreview/review.toml"
            let hash = PullRuleMatch(
                path: path,
                line: 4,
                name: "Lockfile hashes",
                reason: "Generated revision identifiers",
                level: .unimportant,
            )
            let version = PullRuleMatch(
                path: path,
                line: 10,
                name: "Pre-1.0 versions",
                reason: "Check compatibility before accepting the upgrade.",
                level: .critical,
            )
            func decision(_ match: PullRuleMatch) -> PullDecision {
                .init(
                    old: [match],
                    new: [match],
                    oldLevel: match.level,
                    newLevel: match.level,
                    override: override,
                    reveal: nil,
                )
            }
            let ranges = [PullSide.old, .new].flatMap { side in
                [
                    PullRuleRange(side: side, lines: 9 ... 9, decision: decision(hash)),
                    PullRuleRange(side: side, lines: 10 ... 10, decision: decision(version)),
                ]
            }
            let classification = PullClassification(
                level: override ?? .critical,
                file: .init(
                    old: [],
                    new: [],
                    oldLevel: .regular,
                    newLevel: .regular,
                    override: override,
                    reveal: nil,
                ),
                ranges: ranges,
                settings: settings,
                warnings: [],
                criticalCount: 2,
                foldedCount: 2,
                changedCount: 4,
            )
            return PullRuleResult(
                classification: classification,
                tree: "base",
                version: UUID(),
                override: override,
                suspended: nil,
            )
        }

        func reader() -> PullReader {
            let service = PullRuleService(
                read: { _ in result() },
                write: { _, level, _ in result(level) },
                preview: { .init() },
            )
            let reader = PullReader(review, rules: service)
            reader.install(result(), file: file.id)
            reader.display(patch)
            return reader
        }

        func sample(expanded: Bool) -> some View {
            let reader = reader()
            reader.splitPreferred = true
            reader.setSplit(true)
            if expanded,
               let gap = reader.section(file.id)?.projection?.rows.first(where: { $0.omitted > 0 })
            {
                reader.reveal(gap)
            }
            return NavigationStack {
                PullFeed(reader: reader, patch: { _, _ in patch }, image: { _, _ in Data() })
                    .navigationTitle("#539")
                    .navigationBarTitleDisplayMode(.inline)
            }.reviewRoot()
        }
    }
#endif

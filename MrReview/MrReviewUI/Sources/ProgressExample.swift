#if DEBUG
    import MrReviewAPI
    import SwiftUI

    /// Both strips show the same location and sizes. Only the second
    /// and third files changed in the new comparison.
    @MainActor struct ProgressExample: View {
        private let names = [
            "Download.swift",
            "Queue.swift",
            "Queue.png",
            "RetryPolicy.swift",
            "Receipt.swift",
            "Tests.swift",
            "Notes.md",
        ]
        private let sizes = [12, 18, 8, 30, 10, 16, 6]

        var body: some View {
            VStack(alignment: .leading, spacing: 24) {
                Text("Review progress").font(.title.bold())
                Text(
                    "A push changes Queue.swift, which you reviewed, and Queue.png, which you skipped. Both return to Remaining. The blue marker stays in RetryPolicy.swift.",
                )
                example("Before the push", changed: false)
                Divider()
                example("After the push", changed: true)
                Text("Dot above the strip = changed · Green = reviewed · Stripes = skipped")
                    .font(.footnote)
            }.padding(24).frame(maxWidth: .infinity, maxHeight: .infinity).background(.background)
                .reviewRoot()
        }

        private func example(_ title: String, changed: Bool) -> some View {
            let source = ProgressReview.pull(PullReader(PullRuleExample().review).destination())
            let states: [ProgressState] = [
                .reviewed,
                .reviewed,
                .skipped,
                .remaining,
                .skipped,
                .remaining,
                .remaining,
            ]
            let files = names.indices.map { i in
                let returned = changed && (i == 1 || i == 2)
                return ProgressFile(
                    path: names[i],
                    target: .init(
                        review: source,
                        fileID: names[i],
                        fingerprint: names[i],
                        generation: UUID(),
                    ),
                    state: returned ? .remaining : states[i],
                    changed: returned,
                )
            }
            let map = ReviewMap(names.indices.map { i in ReviewMap<Int>.Stop(
                id: i,
                title: names[i],
                group: names[i],
                weight: sizes[i],
            ) })
            return VStack(alignment: .leading) {
                Text(verbatim: title).font(.headline)
                ReviewStrip(map: map, index: 3, fraction: 0.375, detail: { i, fraction in
                    i == 3 ? "Change \(min(4, Int((fraction ?? 0.375) * 4) + 1))/4" : nil
                }, ticks: { $0 == 3 ? [0.25, 0.5, 0.75] : [] }) { _, _ in }
                    .environment(
                        \.localProgress,
                        LocalProgress(snapshot: ProgressSnapshot(
                            review: source,
                            version: UUID(),
                            current: true,
                            files: files,
                        ), pending: [], problems: [:], uncertain: [], accepted: [], paths: [:]),
                    )
            }
        }
    }
#endif

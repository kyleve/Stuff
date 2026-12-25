#if DEBUG
    import BroadwayCore
    import BroadwayUI
    import MrReviewAPI
    import SwiftUI

    /// PR #732 had a mix of one-line edits and rewrites. Keep its line counts
    /// so the phone fixture catches both early grouping and lost size differences.
    @MainActor struct FileMapExample: View {
        private static let map: ReviewMap<Int> = {
            let sizes = [
                4,
                6,
                27,
                47,
                1,
                35,
                27,
                112,
                2,
                13,
                4,
                2,
                109,
                230,
                23,
                45,
                2,
                1,
                1,
                9,
                244,
                17,
                25,
                106,
                20,
                275,
                142,
                71,
                1,
                7,
                7,
                7,
                2,
                12,
                7,
                7,
                186,
                114,
                7,
                15,
                41,
                1,
                1,
            ]
            let files = sizes.enumerated().map { offset, size in
                let i = offset + 1
                return ReviewMap<Int>.Stop(
                    id: i,
                    title: i == 22 ? "JournalRecovery.swift" : "File \(i)",
                    group: String(i),
                    weight: size,
                )
            }
            let description = ReviewMap<Int>.Stop(
                id: 0,
                title: "PR description",
                group: "",
                weight: 91,
            )
            return ReviewMap(files, description: description)
        }()

        var body: some View {
            ReviewStrip(
                map: Self.map,
                index: 22,
                fraction: 0.52,
                markers: [
                    "18": .init(focusCount: 1, critical: true),
                    "19": .init(focusCount: 1, critical: false),
                ],
            ) { _, _ in }
                .fixedSize(horizontal: false, vertical: true)
                .tooltipContainer()
                .reviewRoot()
        }
    }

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
        var dense = false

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
                .bTraitOverrides { traits, overrides in
                    if dense {
                        var accessibility = traits.accessibility
                        accessibility.shouldDifferentiateWithoutColor = true
                        overrides.accessibility = accessibility
                    }
                }
                .tooltipContainer()
                .reviewRoot()
        }

        private func example(_ title: String, changed: Bool) -> some View {
            let source = ProgressReview.pull(PullReader(PullRuleExample().review).destination())
            let states: [ProgressState] = [
                .reviewed,
                .reviewed,
                .skipped,
                dense ? .reviewed : .remaining,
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
                weight: dense && i != 3 ? sizes[i] * 20 : sizes[i],
            ) })
            let progress = dense ? 1.0 : 0.375
            return VStack(alignment: .leading) {
                Text(verbatim: title).font(.headline)
                ReviewStrip(map: map, index: 3, fraction: progress, detail: { i, fraction in
                    i == 3 ? "Change \(min(4, Int((fraction ?? progress) * 4) + 1))/4" : nil
                }, ticks: { $0 == 3 ? [0.25, 0.5, 0.75] : [] }) { _, _ in }
                    .fixedSize(horizontal: false, vertical: true)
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

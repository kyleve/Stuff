#if DEBUG
    import MrReviewAPI
    import SwiftUI

    /// The same illustrative 240-file change in the tree and rail. Mount the
    /// real reader so changes to the space left for the diff show up here too.
    struct FileNavigationExample: View {
        @State private var reader: PullReader
        @State private var columns: ReviewColumns
        private let progress: LocalProgress

        init(rail: Bool) {
            let columns = ReviewColumns()
            columns.fileRail = rail
            _columns = State(initialValue: columns)
            let reader = Self.makeReader()
            _reader = State(initialValue: reader)
            let source = ProgressReview.pull(reader.destination())
            let files = reader.review.diff.files.enumerated().map { index, file in
                ProgressFile(
                    path: file.path,
                    target: .init(
                        review: source,
                        fileID: file.id,
                        fingerprint: file.id,
                        generation: UUID(),
                    ),
                    state: index < 81 || index == 87 || index == 88 ? .reviewed : .remaining,
                    changed: false,
                )
            }
            progress = LocalProgress(snapshot: .init(
                review: source,
                version: UUID(),
                current: true,
                files: files,
            ), pending: [], problems: [:], uncertain: [], accepted: [], paths: [:])
        }

        var body: some View {
            NavigationStack {
                PullFeed(
                    reader: reader,
                    patch: { id, _ in
                        guard let file = reader.section(id)?.file else { throw URLError(.badURL) }
                        return Self.patch(file)
                    },
                    image: { _, _ in Data() },
                )
                .environment(\.localProgress, progress)
                .environment(\.reviewColumns, columns)
                .toolbar(.hidden, for: .navigationBar)
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { columns.resized($0) }
            .reviewRoot()
        }

        private static func files() -> [PullFile] {
            var files: [PullFile] = []
            func add(_ name: String, _ plus: Int, _ minus: Int) {
                let path = "\(name).swift"
                files.append(PullFile(
                    id: String(files.count + 1),
                    status: "M",
                    old: .init(path: path, mode: "100644", oid: "old"),
                    new: .init(path: path, mode: "100644", oid: "new"),
                    additions: plus,
                    deletions: minus,
                ))
            }
            func group(_ name: String, _ count: Int) {
                for i in 1 ... count {
                    add("\(name)/Example\(i)", i % 16 + 2, i % 5)
                }
            }
            group("App", 36)
            group("Engine", 51)
            add("Recording/Audio/AudioInput", 16, 4)
            add("Recording/Audio/Recorder", 43, 12)
            add("Recording/Audio/Waveform", 8, 3)
            add("Recording/Permissions/Access", 9, 1)
            add("Recording/Permissions/Grant", 14, 2)
            add("Recording/Permissions/PermissionGate", 32, 9)
            add("Recording/Permissions/Prompt", 8, 3)
            add("Recording/Permissions/Strings", 6, 1)
            group("Recording/Views", 5)
            group("Snapshots", 116)
            group("Tests", 24)
            return files
        }

        static func makeReader() -> PullReader {
            let seed = PullRuleExample()
            func focus(_ id: String, _ line: Int, _ reason: String) -> PullFocus {
                PullFocus(reason: reason, fileID: id, side: .new, lines: line ... line, issue: nil)
            }
            let review = PullReview(
                repository: seed.review.repository,
                metadata: seed.review.metadata,
                diff: .init(
                    id: "pair",
                    base: "base",
                    mergeBase: "base",
                    head: "head",
                    files: files(),
                ),
                focus: [
                    focus(
                        "93",
                        21,
                        "What happens if a second recording starts before the first permission request returns?",
                    ),
                    focus(
                        "93",
                        51,
                        "Cancelling must invalidate the old request, even when the next attempt uses the same device.",
                    ),
                ] + ["17", "66", "89", "97", "229"].map {
                    focus($0, 21, "Check how cancellation affects this caller.")
                },
                plans: [],
            )
            let reader = PullReader(review, rules: .init(
                read: { _ in seed.result(.regular) },
                write: { _, level, _ in seed.result(level) },
                preview: { .init() },
            ))
            if let first = reader.fileTree.ancestors(of: "1")
                .first
            {
                reader.fileTree.toggle(first)
            }
            reader.fileTree.reveal("88")
            reader.fileTree.reveal("93")
            for id in ["17", "66", "92", "93", "229"] {
                reader.install(seed.result(), file: id, preserveReading: false)
            }
            for id in ["90", "94"] {
                reader.install(seed.result(.skim), file: id, preserveReading: false)
            }
            reader.install(seed.result(.unimportant), file: "95", preserveReading: false)
            if let file = reader.section("93")?.file {
                reader.display(patch(file))
            }
            reader.top = .init(file: "93")
            reader.go(reader.destination("93"), remember: false)
            return reader
        }

        private static func patch(_ file: PullFile) -> PullPatch {
            PullPatch(file: file, lines: [
                .init(kind: .header, old: nil, new: nil, text: "@@ -21,6 +21,9 @@"),
                .init(kind: .context, old: 21, new: 21, text: "func reply(_ answer: Grant,"),
                .init(kind: .context, old: 22, new: 22, text: "           for id: Request.ID) {"),
                .init(
                    kind: .deletion,
                    old: 23,
                    new: nil,
                    text: "    guard isWaiting else { return }",
                ),
                .init(
                    kind: .addition,
                    old: nil,
                    new: 23,
                    text: "    guard pending?.id == id else {",
                ),
                .init(kind: .addition, old: nil, new: 24, text: "        return"),
                .init(kind: .addition, old: nil, new: 25, text: "    }"),
                .init(kind: .addition, old: nil, new: 26, text: "    pending = nil"),
                .init(kind: .context, old: 24, new: 27, text: "    recorder.apply(answer)"),
                .init(kind: .context, old: 25, new: 28, text: "}"),
                .init(kind: .context, old: 26, new: 29, text: ""),
                .init(kind: .header, old: nil, new: nil, text: "@@ -48,3 +51,4 @@"),
                .init(kind: .context, old: 48, new: 51, text: "func cancel() {"),
                .init(kind: .addition, old: nil, new: 52, text: "    pending = nil"),
                .init(kind: .context, old: 49, new: 53, text: "    recorder.stop()"),
                .init(kind: .context, old: 50, new: 54, text: "}"),
            ], issue: nil)
        }
    }

    #Preview("File navigation") { PullSnapshots.snapshotPreviews }
#endif

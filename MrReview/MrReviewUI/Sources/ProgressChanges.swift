import MrReviewAPI
import MrReviewCore
import Observation
import SwiftUI

/// Once the decision reaches the mini the previous comparison is no longer
/// addressable by its generation. Keep this window's reading copy, including
/// loaded pictures, for the return action. It cannot authorize new decisions.
@MainActor @Observable final class ComparisonReading {
    enum Position: Hashable {
        case part(Int)
        case line(Int, Int)
        case actions
    }

    let file: ProgressFile
    var value: ProgressComparison?
    var position: Position?
    var before = [Int: SnapshotImage]()
    var after = [Int: SnapshotImage]()

    init(file: ProgressFile, value: ProgressComparison?) {
        self.file = file
        self.value = value
    }
}

struct ProgressChanges<Actions: View>: View {
    let session: ReviewSession
    @Bindable var reading: ComparisonReading
    private var file: ProgressFile {
        reading.file
    }

    let open: () -> Void
    @ViewBuilder let actions: () -> Actions
    @State private var problem: String?
    @State private var attempt = UUID()
    @Environment(\.reviewStyle) private var style

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: style.reader.spacing) {
                Text(verbatim: file.path).font(ReviewFont.headline)
                if !file.withdrawn {
                    Button("Open full current change", action: open)
                }
                if case .pull = file.target.review, file.canCompare, !file.withdrawn {
                    ProgressViewerControls(session: session, file: file)
                }
                if let comparison = reading.value {
                    Text("Before · \(comparison.before)").textSelection(.enabled)
                    Text("After · \(comparison.after)").textSelection(.enabled)
                    if comparison.parts.isEmpty {
                        Text(
                            "No difference from the last completed version. Check the full current change before deciding again.",
                        )
                    }
                    ForEach(comparison.parts.indices, id: \.self) { index in
                        let part = comparison.parts[index]
                        Text(verbatim: part.title).font(ReviewFont.headline)
                            .id(ComparisonReading.Position.part(index))
                        if let issue = part.issue {
                            Text(verbatim: issue)
                        }
                        if part.oldImage || part.newImage {
                            ProgressPictures(
                                session: session,
                                reading: reading,
                                index: index,
                                part: part,
                            )
                        }
                        ForEach(part.lines.indices, id: \.self) { line in
                            row(part.lines[line]).id(ComparisonReading.Position.line(index, line))
                        }
                    }
                } else if let problem {
                    Text(verbatim: problem)
                    Button("Retry") { attempt = UUID() }
                } else if file.canCompare {
                    ProgressView("Loading comparison")
                } else {
                    Text("No retained comparison is available.")
                }
                actions().id(ComparisonReading.Position.actions)
            }.scrollTargetLayout().padding()
        }
        .scrollPosition(id: $reading.position, anchor: .top)
        .navigationTitle("Since my last decision")
        .task(id: attempt) {
            guard file.canCompare else { return }
            problem = nil
            guard reading.value == nil else { return }
            do {
                let value = try await session.compare(file.target)
                try Task.checkCancellation()
                reading.value = value
            } catch {
                if !Task.isCancelled {
                    problem = explanation(error)
                }
            }
        }
    }

    private func row(_ line: PullLine) -> some View {
        let prefix = line.kind == .deletion ? "− " : line.kind == .addition ? "+ " : "  "
        let number = (line.old ?? line.new).map(String.init) ?? ""
        return Text(verbatim: number + " " + prefix + line.text)
            .textSelection(.enabled)
            .font(style.reader.code)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(line.kind == .deletion ? style.diff.removed : line.kind == .addition ? style
                .diff.added : .clear)
    }
}

private struct ProgressPictures: View {
    let session: ReviewSession
    let reading: ComparisonReading
    let index: Int
    let part: ProgressPart
    private var before: SnapshotImage? {
        reading.before[index]
    }

    private var after: SnapshotImage? {
        reading.after[index]
    }

    @State private var issue: String?
    @State private var attempt = UUID()

    var body: some View {
        Group {
            if before != nil || after != nil {
                SnapshotViewer(before: before, after: after)
            }
            if let issue {
                Text(verbatim: issue)
                Button("Retry images") { attempt = UUID() }
            } else if (part.oldImage && before == nil) || (part.newImage && after == nil) {
                ProgressView("Loading images")
            }
        }
        .task(id: attempt) {
            issue = nil
            do {
                if part.oldImage, before == nil {
                    let image = try await SnapshotImage.decode(session.progressImage(
                        reading.file.target,
                        part: index,
                        side: .old,
                    ))
                    try Task.checkCancellation()
                    reading.before[index] = image
                }
                if part.newImage, after == nil {
                    let image = try await SnapshotImage.decode(session.progressImage(
                        reading.file.target,
                        part: index,
                        side: .new,
                    ))
                    try Task.checkCancellation()
                    reading.after[index] = image
                }
            } catch {
                if !Task.isCancelled {
                    issue = explanation(error)
                }
            }
        }
    }
}

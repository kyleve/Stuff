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
    private(set) var syntax = [Int: SyntaxLines]()

    init(file: ProgressFile, value: ProgressComparison?) {
        self.file = file
        self.value = value
    }

    func loadSyntax(
        _ load: @MainActor (ProgressTarget, Int) async throws -> SyntaxPatch,
    ) async {
        // A rename can give the old side a different language. Only the
        // service has both paths from the retained evidence for this part.
        guard let value else { return }
        for (index, part) in value.parts.enumerated()
            where !part.lines.isEmpty && syntax[index] == nil
        {
            if Task.isCancelled {
                return
            }
            // Color is optional. Keep the comparison readable even if the mini
            // cannot highlight this part or no longer has the old decision.
            guard let patch = try? await load(file.target, index) else { continue }
            let lines = await SyntaxLines.prepare(patch)
            guard !Task.isCancelled else { return }
            syntax[index] = lines
        }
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
                            ProgressChangeLine(
                                line: part.lines[line],
                                syntax: reading.syntax[index],
                            )
                            .id(ComparisonReading.Position.line(index, line))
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
        .task(id: reading.value != nil, priority: .utility) {
            await reading.loadSyntax { target, index in
                try await session.progressSyntax(target, part: index)
            }
        }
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
}

private struct ProgressChangeLine: View {
    let line: PullLine
    let syntax: SyntaxLines?
    @Environment(\.reviewStyle) private var style

    var body: some View {
        let side: PullSide = line.new == nil ? .old : .new
        let number = line.new ?? line.old
        let runs = number.flatMap { syntax?[side, $0] } ?? []
        PullChangeLine(line: line, side: side, prose: nil, runs: runs) {
            if let number {
                Text(verbatim: String(number))
                    .font(style.diff.lineLabel.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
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

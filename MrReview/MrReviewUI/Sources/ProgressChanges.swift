import MrReviewAPI
import MrReviewCore
import SwiftUI

struct ProgressChanges<Actions: View>: View {
    let session: ReviewSession
    let file: ProgressFile
    let open: () -> Void
    @ViewBuilder let actions: () -> Actions
    @State private var comparison: ProgressComparison?
    @State private var problem: String?
    @State private var attempt = UUID()
    @Environment(\.reviewStyle) private var style

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: style.reader.spacing) {
                Text(verbatim: file.path).font(.headline)
                if !file.withdrawn {
                    Button("Open full current change", action: open)
                }
                if let comparison {
                    Text("Before · \(comparison.before)").textSelection(.enabled)
                    Text("After · \(comparison.after)").textSelection(.enabled)
                    if comparison.parts.isEmpty {
                        Text(
                            "No difference from the last completed version. Check the full current change before deciding again.",
                        )
                    }
                    ForEach(comparison.parts.indices, id: \.self) { index in
                        let part = comparison.parts[index]
                        Text(verbatim: part.title).font(.headline)
                        if let issue = part.issue {
                            Text(verbatim: issue)
                        }
                        if part.oldImage || part.newImage {
                            ProgressPictures(
                                session: session,
                                target: file.target,
                                index: index,
                                part: part,
                            )
                        }
                        ForEach(part.lines.indices, id: \.self) { line in
                            row(part.lines[line])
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
                actions()
            }.padding()
        }
        .navigationTitle("Since my last decision")
        .task(id: attempt) {
            guard file.canCompare else { return }
            problem = nil
            do { comparison = try await session.compare(file.target) }
            catch {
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
    let target: ProgressTarget
    let index: Int
    let part: ProgressPart
    @State private var before: SnapshotImage?
    @State private var after: SnapshotImage?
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
                if part.oldImage {
                    before = try await SnapshotImage.decode(session.progressImage(
                        target,
                        part: index,
                        side: .old,
                    ))
                }
                if part.newImage {
                    after = try await SnapshotImage.decode(session.progressImage(
                        target,
                        part: index,
                        side: .new,
                    ))
                }
            } catch {
                if !Task.isCancelled {
                    issue = explanation(error)
                }
            }
        }
    }
}

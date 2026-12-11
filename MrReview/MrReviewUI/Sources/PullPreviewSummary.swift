import MrReviewAPI
import SwiftUI

struct PullPreviewSummary: View {
    @Environment(\.reviewStyle) private var style
    let metadata: PullMetadata
    let mergeBase: String
    let loaded: Int
    let total: Int
    let file: PullFile?
    let excerpt: PullPatch?
    let failure: String?
    let retry: () -> Void

    var body: some View {
        Text(verbatim: metadata.summary.title).font(style.reader.type.heading)
            .frame(maxWidth: style.reader.width, alignment: .leading)
        Text("Preview · \(loaded) of \(total) files loaded")
        if let failure {
            Text(failure)
            Button("Retry", action: retry)
        } else {
            ProgressView("Loading the rest of the comparison")
        }
        if let body = metadata.body {
            ReviewExcerpt(source: body).lineLimit(4)
                .environment(\.reviewMarkdownLinks, .pull(metadata.summary))
        }
        if let file {
            Text(verbatim: file.path).font(ReviewFont.headline)
            if let excerpt {
                PatchExcerpt(patch: excerpt, prose: PullProse(
                    excerpt,
                    repository: metadata.summary.id.repository,
                    mergeBase: mergeBase,
                    head: metadata.summary.head,
                ))
            }
        }
    }
}

private struct PatchExcerpt: View {
    let patch: PullPatch
    let prose: PullProse?
    @Environment(\.reviewStyle) private var style

    @State private var showingSource = false

    var body: some View {
        if let issue = patch.issue {
            Text(verbatim: issue).textSelection(.enabled)
        } else {
            if !showingSource {
                FormattedExcerpt(patch: patch, prose: prose)
                    .font(style.reader.code)
            } else {
                // Keep the whole source excerpt selectable, including diff markers.
                Text(verbatim: patch.lines.map { $0.previewMarker + $0.text }
                    .joined(separator: "\n"))
                    .font(style.reader.code).textSelection(.enabled)
            }
            Button(showingSource ? "Show formatted" : "Show raw patch") { showingSource.toggle() }
                .diffPill()
        }
    }
}

private struct FormattedExcerpt: View {
    let patch: PullPatch
    let prose: PullProse?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(patch.lines.indices, id: \.self) { index in
                let line = patch.lines[index]
                PullChangeLine(line: line, side: line.new == nil ? .old : .new, prose: prose) {
                    EmptyView()
                }
            }
        }
    }
}

extension PullLine {
    fileprivate var previewMarker: String {
        switch kind {
            case .addition: "+"
            case .deletion: "-"
            case .context: " "
            case .header, .note: ""
        }
    }
}

#if DEBUG
    struct PartialComparisonExample: View {
        @Environment(\.reviewStyle) private var style

        var body: some View {
            let example = PullRuleExample()
            let metadata = example.review.metadata
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: style.reader.spacing) {
                        PullPreviewSummary(
                            metadata: metadata,
                            mergeBase: example.review.diff.mergeBase,
                            loaded: 256,
                            total: 312,
                            file: example.file,
                            excerpt: example.patch,
                            failure: "The connection to the mini was interrupted. Retry to load the remaining files.",
                            retry: {},
                        )
                    }
                    .padding(style.diff.margin)
                }
                .navigationTitle("#\(metadata.summary.id.number)")
                .navigationBarTitleDisplayMode(.inline)
            }.reviewRoot()
        }
    }

    #Preview("Partial comparison") { PartialComparisonExample() }
#endif
